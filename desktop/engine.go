package main

import (
	"bufio"
	_ "embed"
	"fmt"
	"github.com/amnezia-vpn/amneziawg-go/v3/ipc/namedpipe"
	"github.com/amnezia-vpn/amneziawg-windows/v3/conf"
	"github.com/amnezia-vpn/amneziawg-windows/v3/services"
	"github.com/amnezia-vpn/amneziawg-windows/v3/tunnel"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
	"unsafe"
)

//go:embed vendor-driver/wintun/bin/amd64/wintun.dll
var driver []byte

const name = "NEOS"

var id = regexp.MustCompile("^[0-9a-f]{32}$")

func valid(raw string) (*conf.Config, bool) {
	if len(raw) > 65536 || strings.Contains(raw, "\x00") {
		return nil, false
	}
	c, e := conf.FromWgQuick(raw, name)
	if e != nil || len(c.Peers) != 1 {
		return nil, false
	}
	i, p := c.Interface, c.Peers[0]
	if i.PreUp != "" || i.PostUp != "" || i.PreDown != "" || i.PostDown != "" || i.TableOff || len(i.Addresses) == 0 || i.PrivateKey.IsZero() || p.PublicKey.IsZero() || p.Endpoint.Host == "" || p.Endpoint.Port == 0 {
		return nil, false
	}
	v4, v6 := false, false
	for _, a := range p.AllowedIPs {
		switch a.String() {
		case "0.0.0.0/0":
			v4 = true
		case "::/0":
			v6 = true
		}
	}
	return c, v4 && v6
}
func crypt(data []byte, protect bool) ([]byte, error) {
	if len(data) == 0 || len(data) > 5<<20 {
		return nil, windows.ERROR_INVALID_DATA
	}
	in := windows.DataBlob{Size: uint32(len(data)), Data: &data[0]}
	var out windows.DataBlob
	var err error
	if protect {
		err = windows.CryptProtectData(&in, windows.StringToUTF16Ptr(name), nil, 0, nil, windows.CRYPTPROTECT_LOCAL_MACHINE|windows.CRYPTPROTECT_UI_FORBIDDEN, &out)
	} else {
		err = windows.CryptUnprotectData(&in, nil, nil, 0, nil, windows.CRYPTPROTECT_UI_FORBIDDEN, &out)
	}
	if err != nil {
		return nil, err
	}
	defer windows.LocalFree(windows.Handle(unsafe.Pointer(out.Data)))
	return append([]byte(nil), unsafe.Slice(out.Data, out.Size)...), nil
}
func live() bool {
	path, _ := services.PipePathOfTunnel(name)
	p, e := namedpipe.DialTimeout(path, time.Second)
	if e != nil {
		return false
	}
	defer p.Close()
	p.SetDeadline(time.Now().Add(time.Second))
	if _, e = io.WriteString(p, "get=1\n\n"); e != nil {
		return false
	}
	sc := bufio.NewScanner(p)
	for sc.Scan() {
		s := sc.Text()
		if s == "" {
			break
		}
		if n, ok := strings.CutPrefix(s, "last_handshake_time_sec="); ok {
			t, err := strconv.ParseInt(n, 10, 64)
			age := time.Now().Unix() - t
			return err == nil && age >= 0 && age < 185
		}
	}
	return false
}

//go:embed tunnel-routes.txt
var outsideRU string

var allowedLine = regexp.MustCompile(`(?im)^[ \t]*AllowedIPs[ \t]*=[^\n]*`)

// A temporary service profile only. Keep the original encrypted profile intact.
func splitProfile(raw []byte) ([]byte, bool) {
	if _, ok := valid(string(raw)); !ok {
		return nil, false
	}
	rows := allowedLine.FindAllIndex(raw, -1)
	if len(rows) == 0 {
		return nil, false
	}
	var out strings.Builder
	pos := 0
	for i, row := range rows {
		out.Write(raw[pos:row[0]])
		if i == 0 {
			out.WriteString("AllowedIPs = ")
			out.WriteString(outsideRU)
		}
		pos = row[1]
	}
	out.Write(raw[pos:])
	c, err := conf.FromWgQuick(out.String(), name)
	if err != nil || len(c.Peers) != 1 || len(c.Peers[0].AllowedIPs) != strings.Count(outsideRU, ",")+1 {
		return nil, false
	}
	return []byte(out.String()), true
}
func connected(pid uint32, profile, session string, direct bool) int {
	parent, e := windows.OpenProcess(windows.SYNCHRONIZE, false, pid)
	if e != nil {
		return 2
	}
	defer windows.CloseHandle(parent)
	event := func(s string) (windows.Handle, error) {
		return windows.OpenEvent(windows.EVENT_MODIFY_STATE|windows.SYNCHRONIZE, false, windows.StringToUTF16Ptr("Local\\Neos"+session+s))
	}
	stop, e := event("Stop")
	if e != nil {
		return 2
	}
	defer windows.CloseHandle(stop)
	ready, e := event("Ready")
	if e != nil {
		return 2
	}
	defer windows.CloseHandle(ready)
	var raw []byte
	if uuid.MatchString(profile) {
		path, err := homeFile()
		if err != nil {
			return 3
		}
		v, err := loadVault(path)
		if err != nil {
			return 3
		}
		for _, it := range v.Items {
			if it.ID == profile {
				raw = []byte(it.Config)
				break
			}
		}
	} else {
		home, e := windows.KnownFolderPath(windows.FOLDERID_LocalAppData, 0)
		if e != nil {
			return 3
		}
		file, e := os.Open(filepath.Join(home, "NEOS", "Profiles", profile+".bin"))
		if e != nil {
			return 3
		}
		data, e := io.ReadAll(io.LimitReader(file, 131073))
		file.Close()
		if e != nil {
			return 3
		}
		raw, e = crypt(data, false)
		if e != nil {
			return 3
		}
	}
	if _, ok := valid(string(raw)); !ok {
		return 4
	}
	return requestTunnel(raw, direct, parent, stop, ready)
}

// The service receives only a bounded profile. It chooses all paths itself.
func serveTunnel(raw []byte, session string, done <-chan struct{}, notify func(bool) error) int {
	// Only SYSTEM and administrators may access the temporary service files.
	root, e := windows.KnownFolderPath(windows.FOLDERID_ProgramFiles, 0)
	if e != nil {
		return 5
	}
	dir := filepath.Join(root, "NEOS-"+session)
	sd, e := windows.SecurityDescriptorFromString("D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)")
	if e != nil {
		return 5
	}
	sa := windows.SecurityAttributes{SecurityDescriptor: sd}
	sa.Length = uint32(unsafe.Sizeof(sa))
	if windows.CreateDirectory(windows.StringToUTF16Ptr(dir), &sa) != nil {
		return 5
	}
	defer os.RemoveAll(dir)
	self, e := os.Executable()
	if e != nil {
		return 5
	}
	bin, e := os.ReadFile(self)
	if e != nil {
		return 5
	}
	exe := filepath.Join(dir, "tunnel.exe")
	enc, e := crypt(raw, true)
	if e != nil {
		return 5
	}
	cfg := filepath.Join(dir, name+".conf.dpapi")
	if os.WriteFile(exe, bin, 0600) != nil || os.WriteFile(filepath.Join(dir, "wintun.dll"), driver, 0600) != nil || os.WriteFile(cfg, enc, 0600) != nil {
		return 5
	}
	lock, err := windows.CreateMutex(nil, false, windows.StringToUTF16Ptr(`Global\NEOS.Tunnel.Worker`))
	if lock != 0 {
		defer windows.CloseHandle(lock)
	}
	if err == windows.ERROR_ALREADY_EXISTS {
		return 9
	}
	if err != nil {
		return 10
	}
	m, e := mgr.Connect()
	if e != nil {
		return 10
	}
	defer m.Disconnect()
	serviceName, err := services.ServiceNameOfTunnel(name)
	if err != nil {
		return 6
	}
	s, code := createTunnel(m, root, serviceName, exe)
	if code != 0 {
		return code
	}
	defer func() {
		s.Control(svc.Stop)
		for i := 0; i < 100; i++ {
			v, err := s.Query()
			if err != nil || v.State == svc.Stopped {
				break
			}
			time.Sleep(150 * time.Millisecond)
		}
		s.Delete()
		s.Close()
		time.Sleep(250 * time.Millisecond)
	}()
	if e = s.Start(); e != nil {
		return 7
	}
	deadline := time.Now().Add(45 * time.Second)
	seen := false
	for {
		select {
		case <-done:
			return 0
		case <-time.After(800 * time.Millisecond):
		}
		st, err := s.Query()
		if err != nil || st.State == svc.Stopped {
			return 7
		}
		if st.State == svc.Running && live() {
			if !seen {
				os.Remove(cfg)
				seen = true
			}
			if notify(true) != nil {
				return 0
			}
			deadline = time.Now().Add(25 * time.Second)
		} else {
			if notify(false) != nil {
				return 0
			}
			if time.Now().After(deadline) {
				return 8
			}
		}
	}
}
func run() int {
	a := os.Args
	if len(a) == 2 && a[1] == "updates" {
		return updates("")
	}
	if len(a) == 3 && a[1] == "download" && len(a[2]) == 64 {
		return updates(a[2])
	}
	if len(a) == 3 && a[1] == "broker" {
		ok, e := svc.IsWindowsService()
		if e != nil || !ok {
			return 1
		}
		if svc.Run(brokerName, broker{a[2]}) != nil {
			return 1
		}
		return 0
	}
	if len(a) == 2 && a[1] == "air" {
		return air()
	}
	if len(a) == 2 && a[1] == "service" {
		ok, e := svc.IsWindowsService()
		if e != nil || !ok {
			return 1
		}
		exe, e := os.Executable()
		if e != nil {
			return 1
		}
		dir := filepath.Dir(exe)
		conf.PresetRootDirectory(dir)
		if tunnel.Run(filepath.Join(dir, name+".conf.dpapi")) != nil {
			return 7
		}
		return 0
	}
	if len(a) == 2 && a[1] == "check" {
		raw, e := io.ReadAll(io.LimitReader(os.Stdin, 65537))
		if e != nil {
			return 4
		}
		c, ok := valid(string(raw))
		if !ok {
			return 4
		}
		mode := "WG"
		if c.Interface.InitPacketMagicHeader != "" || c.Interface.JunkPacketCount > 0 || !c.Interface.HeaderProtectionKey.IsZero() {
			mode = "AWG"
		}
		fmt.Println(mode, c.Peers[0].Endpoint.String())
		return 0
	}
	if (len(a) != 5 && !(len(a) == 6 && a[5] == "direct-ru")) || a[1] != "connect" || (!id.MatchString(a[2]) && !uuid.MatchString(a[2])) || !id.MatchString(a[3]) {
		return 1
	}
	pid, e := strconv.ParseUint(a[4], 10, 32)
	if e != nil {
		return 1
	}
	return connected(uint32(pid), a[2], a[3], len(a) == 6)
}
func main() { os.Exit(run()) }
