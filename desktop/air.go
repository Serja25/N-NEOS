package main

import (
	"bytes"
	"crypto/aes"
	"crypto/cipher"
	"crypto/ecdh"
	"crypto/hkdf"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"golang.org/x/sys/windows"
	"io"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"time"
	"unsafe"
)

const panel = "https://150.251.143.107/api/v1/phones/"

var client = &http.Client{Timeout: 18 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
var b64 = base64.StdEncoding
var bad = errors.New("invalid data")

type peer struct {
	ID, Pub, Endpoint, Address, Server string
	ServerKey                          string `json:"server_key"`
	Box                                string `json:"awg_box"`
}
type entry struct{ ID, Label, Address, Pub, Config string }
type vault struct {
	Token, Email, Device string
	Keys                 map[string]string
	Items                []entry
	Spare                []string
}
type request struct{ Action, Email, ID string }
type result struct {
	Device, Code string
	Profiles     []entry
}
type status int

func (s status) Error() string { return fmt.Sprint(int(s)) }
func homeFile() (string, error) {
	dir, e := windows.KnownFolderPath(windows.FOLDERID_LocalAppData, 0)
	return filepath.Join(dir, "NEOS", "air.bin"), e
}
func loadVault(path string) (vault, error) {
	var v vault
	b, e := os.ReadFile(path)
	if os.IsNotExist(e) {
		return v, nil
	}
	if e != nil {
		return v, e
	}
	raw, e := crypt(b, false)
	if e != nil {
		return v, e
	}
	if json.Unmarshal(raw, &v) != nil || len(v.Token) != 43 || v.Keys == nil {
		return vault{}, bad
	}
	return v, nil
}
func (v *vault) save(path string) error {
	raw, e := json.Marshal(v)
	if e != nil || len(raw) > 4<<20 {
		return bad
	}
	in := windows.DataBlob{Size: uint32(len(raw)), Data: &raw[0]}
	var out windows.DataBlob
	if e = windows.CryptProtectData(&in, nil, nil, 0, nil, windows.CRYPTPROTECT_UI_FORBIDDEN, &out); e != nil {
		return e
	}
	defer windows.LocalFree(windows.Handle(unsafe.Pointer(out.Data)))
	if e = os.MkdirAll(filepath.Dir(path), 0700); e != nil {
		return e
	}
	f, e := os.CreateTemp(filepath.Dir(path), "air-*.tmp")
	if e != nil {
		return e
	}
	defer os.Remove(f.Name())
	_, e = f.Write(unsafe.Slice(out.Data, out.Size))
	if e == nil {
		e = f.Sync()
	}
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	return os.Rename(f.Name(), path)
}
func (v *vault) addKeys(n int) error {
	for i := 0; i < n; i++ {
		k, e := ecdh.X25519().GenerateKey(rand.Reader)
		if e != nil {
			return e
		}
		pub := b64.EncodeToString(k.PublicKey().Bytes())
		v.Keys[pub] = b64.EncodeToString(k.Bytes())
		v.Spare = append(v.Spare, pub)
	}
	return nil
}
func (v *vault) call(method, route string, body, into any) error {
	var r io.Reader
	if body != nil {
		b, e := json.Marshal(body)
		if e != nil {
			return e
		}
		r = bytes.NewReader(b)
	}
	req, e := http.NewRequest(method, panel+route, r)
	if e != nil {
		return e
	}
	req.Header.Set("Authorization", "Bearer "+v.Token)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-Neos-Awg", "1")
	res, e := client.Do(req)
	if e != nil {
		return e
	}
	defer res.Body.Close()
	if res.StatusCode != 200 && res.StatusCode != 202 {
		return status(res.StatusCode)
	}
	var wrap struct{ Data json.RawMessage }
	if e = json.NewDecoder(io.LimitReader(res.Body, 4<<20)).Decode(&wrap); e != nil || len(wrap.Data) == 0 || string(wrap.Data) == "null" {
		return bad
	}
	return json.Unmarshal(wrap.Data, into)
}
func keyOK(s string) bool {
	b, e := b64.DecodeString(s)
	return e == nil && len(b) == 32 && b64.EncodeToString(b) == s
}

var uuid = regexp.MustCompile("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
var endpoint = regexp.MustCompile("^[a-zA-Z0-9.-]+:[0-9]{1,5}$")

func (p peer) config(secret string) (entry, error) {
	var item entry
	if !uuid.MatchString(p.ID) || !keyOK(secret) || !keyOK(p.ServerKey) || !endpoint.MatchString(p.Endpoint) || net.ParseIP(p.Address).To4() == nil {
		return item, bad
	}
	priv, _ := b64.DecodeString(secret)
	k, e := ecdh.X25519().NewPrivateKey(priv)
	if e != nil || b64.EncodeToString(k.PublicKey().Bytes()) != p.Pub {
		return item, bad
	}
	mode, params, psk, keep := "WG", "", "", "25"
	if p.Box != "" {
		box, e := b64.DecodeString(p.Box)
		if e != nil || len(box) <= 60 || len(box) > 65536 {
			return item, bad
		}
		pub, e := ecdh.X25519().NewPublicKey(box[:32])
		if e != nil {
			return item, e
		}
		shared, e := k.ECDH(pub)
		if e != nil {
			return item, e
		}
		key, e := hkdf.Key(sha256.New, shared, []byte(p.ID), "neos/awg-air/v1", 32)
		if e != nil {
			return item, e
		}
		block, e := aes.NewCipher(key)
		if e != nil {
			return item, e
		}
		g, e := cipher.NewGCM(block)
		if e != nil {
			return item, e
		}
		clear, e := g.Open(nil, box[32:44], box[44:], nil)
		if e != nil {
			return item, bad
		}
		var data map[string]any
		if json.Unmarshal(clear, &data) != nil || fmt.Sprint(data["hostName"], ":", data["port"]) != p.Endpoint || data["client_ip"] != p.Address || data["server_pub_key"] != p.ServerKey {
			return item, bad
		}
		pre, _ := data["psk_key"].(string)
		header, _ := data["HeaderProtectionKey"].(string)
		if !keyOK(pre) || !keyOK(header) {
			return item, bad
		}
		for _, field := range strings.Fields("Jc Jmin Jmax S1 S2 S3 S4 H1 H2 H3 H4 HeaderProtectionKey RekeyAfterTime RekeyTimeout RejectAfterTime KeepaliveTimeout MaxHandshakeAttempts DisableCookies RandomTrailers ContentPaddingAddition I1 I2 I3 I4 I5") {
			val, exists := data[field]
			if !exists && (field[0] == 'I' || field == "ContentPaddingAddition") {
				continue
			}
			s, ok := val.(string)
			if !ok || len(s) > 2048 || strings.ContainsAny(s, "\r\n\x00") {
				return item, bad
			}
			params += field + " = " + s + "\n"
		}
		mode = "AWG"
		psk = "PresharedKey = " + pre + "\n"
		keep = "25-35"
	}
	raw := "[Interface]\nPrivateKey = " + secret + "\nAddress = " + p.Address + "/32\nDNS = 1.1.1.1\n" + params + "[Peer]\nPublicKey = " + p.ServerKey + "\n" + psk + "Endpoint = " + p.Endpoint + "\nAllowedIPs = 0.0.0.0/0, ::/0\nPersistentKeepalive = " + keep + "\n"
	if _, ok := valid(raw); !ok {
		return item, bad
	}
	return entry{p.ID, mode + "   ·   " + p.Server, p.Endpoint, p.Pub, raw}, nil
}
func (v *vault) sync(path string, q request) (string, error) {
	if q.Action == "list" {
		return "", nil
	}
	if q.Action == "enroll" && v.Device == "" {
		email := strings.ToLower(strings.TrimSpace(q.Email))
		if !strings.Contains(email, "@") || len(email) > 254 {
			return "", status(400)
		}
		if v.Token == "" || v.Email != email {
			b := make([]byte, 32)
			if _, e := rand.Read(b); e != nil {
				return "", e
			}
			*v = vault{Token: base64.RawURLEncoding.EncodeToString(b), Email: email, Keys: map[string]string{}}
			if e := v.addKeys(8); e != nil {
				return "", e
			}
			if e := v.save(path); e != nil {
				return "", e
			}
		}
		var ans struct{ Device string }
		if e := v.call("POST", "enroll", map[string]any{"email": email, "origin": "email", "platform": "windows", "publicKeys": v.Spare}, &ans); e != nil {
			return "", e
		}
		if len(ans.Device) != 8 {
			return "", bad
		}
		v.Device = ans.Device
		v.Spare = nil
		if e := v.save(path); e != nil {
			return "", e
		}
	}
	if v.Device == "" {
		return "", nil
	}
	if q.Action == "revoke" {
		for i, item := range v.Items {
			if item.ID == q.ID && uuid.MatchString(q.ID) {
				var ans struct{ Revoked, Queued bool }
				if e := v.call("DELETE", "profiles/"+q.ID, nil, &ans); e != nil {
					return "", e
				}
				if !ans.Revoked && !ans.Queued {
					return "", bad
				}
				v.Items = append(v.Items[:i], v.Items[i+1:]...)
				delete(v.Keys, item.Pub)
				code := "revoked"
				if ans.Queued {
					code = "queued"
				}
				return code, v.save(path)
			}
		}
		return "", bad
	}
	var data struct {
		Device    string
		Available int
		Profiles  []peer
	}
	if e := v.call("GET", "profiles", nil, &data); e != nil {
		return "", e
	}
	if data.Device != v.Device || data.Profiles == nil || data.Available < 0 || data.Available > 8 {
		return "", bad
	}
	items := []entry{}
	ids := []string{}
	active := map[string]bool{}
	skipped := 0
	for _, p := range data.Profiles {
		active[p.Pub] = true
		item, e := p.config(v.Keys[p.Pub])
		if e != nil {
			skipped++
			continue
		}
		items = append(items, item)
		ids = append(ids, item.ID)
	}
	changed := !slices.Equal(v.Items, items)
	for _, old := range v.Items {
		if !active[old.Pub] {
			delete(v.Keys, old.Pub)
		}
	}
	v.Items = items
	if data.Available < 4 && len(v.Spare) == 0 {
		changed = true
		if e := v.addKeys(8 - data.Available); e != nil {
			return "", e
		}
	}
	if changed {
		if e := v.save(path); e != nil {
			return "", e
		}
	}
	if len(ids) > 0 || len(v.Spare) > 0 {
		var confirmed bool
		if e := v.call("POST", "received", map[string]any{"ids": ids, "publicKeys": v.Spare}, &confirmed); e != nil || !confirmed {
			return "pending", nil
		}
		if len(v.Spare) > 0 {
			v.Spare = nil
			if err := v.save(path); err != nil {
				return "", err
			}
		}
	}
	if skipped > 0 {
		return fmt.Sprintf("partial:%d", skipped), nil
	}
	return "", nil
}
func air() int {
	var q request
	if json.NewDecoder(io.LimitReader(os.Stdin, 2048)).Decode(&q) != nil {
		return 1
	}
	path, e := homeFile()
	if e != nil {
		return 1
	}
	v, e := loadVault(path)
	if e != nil {
		return 2
	}
	code, e := v.sync(path, q)
	if e != nil {
		code = "failed"
		var s status
		if errors.As(e, &s) {
			code = s.Error()
		}
		if s == 401 {
			if os.Remove(path) != nil {
				return 2
			}
			v = vault{}
		} else {
			v, e = loadVault(path)
			if e != nil {
				return 2
			}
		}
	}
	out := result{v.Device, code, []entry{}}
	for _, it := range v.Items {
		it.Config = ""
		it.Pub = ""
		out.Profiles = append(out.Profiles, it)
	}
	if json.NewEncoder(os.Stdout).Encode(out) != nil {
		return 2
	}
	return 0
}
