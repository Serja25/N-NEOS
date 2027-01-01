package main

import (
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"golang.org/x/sys/windows"
	"os"
	"path/filepath"
	"unsafe"
)

func must(e error) {
	if e != nil {
		panic(e)
	}
}
func protect(b []byte, seal bool) []byte {
	in := windows.DataBlob{Size: uint32(len(b)), Data: &b[0]}
	var out windows.DataBlob
	if seal {
		must(windows.CryptProtectData(&in, nil, nil, 0, nil, windows.CRYPTPROTECT_UI_FORBIDDEN, &out))
	} else {
		must(windows.CryptUnprotectData(&in, nil, nil, 0, nil, windows.CRYPTPROTECT_UI_FORBIDDEN, &out))
	}
	defer windows.LocalFree(windows.Handle(unsafe.Pointer(out.Data)))
	return append([]byte{}, unsafe.Slice(out.Data, out.Size)...)
}
func main() {
	home, e := os.UserHomeDir()
	must(e)
	dir := filepath.Join(home, ".neos-release-signing")
	must(os.MkdirAll(dir, 0700))
	keyfile := filepath.Join(dir, "windows-v1.dpapi")
	if len(os.Args) == 2 && os.Args[1] == "init" {
		pub, key, e := ed25519.GenerateKey(rand.Reader)
		must(e)
		f, e := os.OpenFile(keyfile, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
		must(e)
		_, e = f.Write(protect(key, true))
		must(e)
		must(f.Close())
		must(os.WriteFile("update.pub", []byte(base64.StdEncoding.EncodeToString(pub)), 0644))
		return
	}
	if len(os.Args) != 4 {
		panic("signupdate installer.msi notes.json output.json")
	}
	k, e := os.ReadFile(keyfile)
	must(e)
	key := ed25519.PrivateKey(protect(k, false))
	pub, e := os.ReadFile("update.pub")
	must(e)
	if string(pub) != base64.StdEncoding.EncodeToString(key.Public().(ed25519.PublicKey)) {
		panic("wrong key")
	}
	data, e := os.ReadFile(os.Args[1])
	must(e)
	var r struct {
		Version           string
		Build             int
		Ru, En            string
		Size              int
		Sha256, Signature string
	}
	notes, e := os.ReadFile(os.Args[2])
	must(e)
	must(json.Unmarshal(notes, &r))
	r.Size = len(data)
	r.Sha256 = fmt.Sprintf("%x", sha256.Sum256(data))
	msg := fmt.Sprintf("NEOS-msi-v1\n%s\n%d\n%d\n%s\n%s\n%s", r.Version, r.Build, r.Size, r.Sha256, r.Ru, r.En)
	r.Signature = base64.StdEncoding.EncodeToString(ed25519.Sign(key, []byte(msg)))
	out, e := json.Marshal(map[string]any{"version": r.Version, "build": r.Build, "size": r.Size, "sha256": r.Sha256, "ru": r.Ru, "en": r.En, "signature": r.Signature})
	must(e)
	must(os.WriteFile(os.Args[3], out, 0644))
}
