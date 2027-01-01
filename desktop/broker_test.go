package main

import (
	"bytes"
	"context"
	"encoding/binary"
	"fmt"
	"github.com/amnezia-vpn/amneziawg-go/v3/ipc/namedpipe"
	"golang.org/x/sys/windows"
	"net"
	"strings"
	"testing"
	"time"
)

func demoProfile() string {
	return "[Interface]\nAddress = 10.77.0.2/32\nDNS = 1.1.1.1\nPrivateKey = " + key() + "\n[Peer]\nPublicKey = " + key() + "\nEndpoint = 192.0.2.1:51820\nAllowedIPs = 0.0.0.0/0, ::/0\nPersistentKeepalive = 25\n"
}
func TestBrokerRejectsInvalid(t *testing.T) {
	for _, s := range []string{"", "S-1-1-0", "S-1-5-18", "S-1-5-21-1-2-3-4)(A;;GA;;;WD"} {
		if userSID.MatchString(s) {
			t.Fatal("invalid SID")
		}
	}
	for _, raw := range []string{"", strings.Repeat("X", 65537), strings.Replace(demoProfile(), "DNS =", "PostUp = bad\nDNS =", 1)} {
		var buf bytes.Buffer
		buf.WriteByte(0)
		binary.Write(&buf, binary.LittleEndian, uint32(len(raw)))
		buf.WriteString(raw)
		if _, ok := readProfile(&buf); ok {
			t.Fatal("bad profile")
		}
	}
}
func TestBrokerPipe(t *testing.T) {
	user, e := windows.GetCurrentProcessToken().GetTokenUser()
	if e != nil {
		t.Fatal(e)
	}
	sid := user.User.Sid
	path := fmt.Sprintf(`\\.\pipe\neos.test.%d`, time.Now().UnixNano())
	l, e := listener(path, sid.String(), sid.String())
	if e != nil {
		t.Fatal(e)
	}
	defer l.Close()
	runBrokerTest(t, l, func() (net.Conn, error) {
		return (&namedpipe.DialConfig{ExpectedOwner: sid}).DialTimeout(path, time.Second)
	})
}
func runBrokerTest(t *testing.T, l net.Listener, dial func() (net.Conn, error)) {
	var h [3]windows.Handle
	for i := range h {
		var e error
		h[i], e = windows.CreateEvent(nil, 1, 0, nil)
		if e != nil {
			t.Fatal(e)
		}
		defer windows.CloseHandle(h[i])
	}
	done := make(chan bool, 1)
	go func() {
		c, e := l.Accept()
		if e != nil {
			done <- false
			return
		}
		handleConnection(context.Background(), c, func(raw []byte, session string, stop <-chan struct{}, notify func(bool) error) int {
			if !id.MatchString(session) || !strings.Contains(string(raw), outsideRU) {
				done <- false
				return 4
			}
			time.Sleep(650 * time.Millisecond)
			if notify(true) != nil {
				done <- false
				return 12
			}
			select {
			case <-stop:
				done <- true
			case <-time.After(5 * time.Second):
				done <- false
			}
			return 0
		})
	}()
	c, e := dial()
	if e != nil {
		t.Fatal(e)
	}
	defer c.Close()
	result := make(chan int, 1)
	go func() { result <- exchange(c, []byte(demoProfile()), true, h[0], h[1], h[2]); c.Close() }()
	if r, _ := windows.WaitForSingleObject(h[2], 3500); r != 0 {
		select {
		case x := <-result:
			t.Fatal("early exit", x)
		default:
			t.Fatal("not ready")
		}
	}
	windows.SetEvent(h[1])
	select {
	case code := <-result:
		if code != 0 {
			t.Fatal(code)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("stop timeout")
	}
	select {
	case ok := <-done:
		if !ok {
			t.Fatal("connection not closed")
		}
	case <-time.After(3 * time.Second):
		t.Fatal("cleanup timeout")
	}
}
