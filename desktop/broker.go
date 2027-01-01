package main

import (
	"context"
	"crypto/rand"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"io"
	"net"
	"regexp"
	"time"
	"unicode/utf8"

	"github.com/amnezia-vpn/amneziawg-go/v3/ipc/namedpipe"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"
)

const brokerName = "NEOSConnection"
const controlPipe = `\\.\pipe\NEOS.Connection.v1`

type broker struct{ user string }

var userSID = regexp.MustCompile(`^S-1-(5-21-[0-9]+-[0-9]+-[0-9]+-[0-9]+|12-1-[0-9]+-[0-9]+-[0-9]+-[0-9]+)$`)

func listener(path, user, owner string) (net.Listener, error) {
	if !userSID.MatchString(user) {
		return nil, windows.ERROR_INVALID_SID
	}
	sd, e := windows.SecurityDescriptorFromString("O:" + owner + "D:P(A;;GA;;;SY)(A;;GRGW;;;" + user + ")")
	if e != nil {
		return nil, e
	}
	return (&namedpipe.ListenConfig{SecurityDescriptor: sd}).Listen(path)
}

// One client per tunnel. Closing its local pipe releases the tunnel even on a GUI crash.
func (b broker) Execute(_ []string, controls <-chan svc.ChangeRequest, status chan<- svc.Status) (bool, uint32) {
	status <- svc.Status{State: svc.StartPending}
	l, err := listener(controlPipe, b.user, "SY")
	if err != nil {
		return true, 12
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	defer l.Close()
	finished := make(chan struct{})
	go func() {
		defer close(finished)
		for {
			conn, e := l.Accept()
			if e != nil {
				return
			}
			handleConnection(ctx, conn, serveTunnel)
		}
	}()
	running := svc.Status{State: svc.Running, Accepts: svc.AcceptStop | svc.AcceptShutdown}
	status <- running
	for {
		select {
		case <-finished:
			return true, 12
		case req := <-controls:
			switch req.Cmd {
			case svc.Interrogate:
				status <- running
			case svc.Stop, svc.Shutdown:
				status <- svc.Status{State: svc.StopPending, WaitHint: 25000}
				cancel()
				l.Close()
				<-finished
				return false, 0
			}
		}
	}
}

func readProfile(r io.Reader) ([]byte, bool) {
	var header [5]byte
	if _, e := io.ReadFull(r, header[:]); e != nil || header[0] > 1 {
		return nil, false
	}
	size := binary.LittleEndian.Uint32(header[1:])
	if size == 0 || size > 65536 {
		return nil, false
	}
	raw := make([]byte, size)
	if _, e := io.ReadFull(r, raw); e != nil || !utf8.Valid(raw) {
		return nil, false
	}
	if _, ok := valid(string(raw)); !ok {
		return nil, false
	}
	if header[0] == 1 {
		return splitProfile(raw)
	}
	return raw, true
}

type runner func([]byte, string, <-chan struct{}, func(bool) error) int

func handleConnection(ctx context.Context, c net.Conn, run runner) {
	defer c.Close()
	stop := context.AfterFunc(ctx, func() { c.Close() })
	defer stop()
	send := func(code byte) error {
		c.SetWriteDeadline(time.Now().Add(3 * time.Second))
		_, e := c.Write([]byte{code})
		return e
	}
	c.SetReadDeadline(time.Now().Add(5 * time.Second))
	raw, ok := readProfile(c)
	if !ok {
		send(4)
		return
	}
	c.SetReadDeadline(time.Time{})
	var nonce [16]byte
	rand.Read(nonce[:])
	done := make(chan struct{})
	go func() { var one [1]byte; c.Read(one[:]); close(done) }()
	if ctx.Err() != nil {
		return
	}
	result := run(raw, hex.EncodeToString(nonce[:]), done, func(up bool) error {
		if up {
			return send(101)
		}
		return send(100)
	})
	send(byte(result))
}

func requestTunnel(raw []byte, direct bool, parent, stop, ready windows.Handle) int {
	system, e := windows.CreateWellKnownSid(windows.WinLocalSystemSid)
	if e != nil {
		return 12
	}
	c, e := (&namedpipe.DialConfig{ExpectedOwner: system}).DialTimeout(controlPipe, 3*time.Second)
	if errors.Is(e, windows.ERROR_ACCESS_DENIED) {
		return 13
	}
	if errors.Is(e, context.DeadlineExceeded) {
		return 9
	}
	if e != nil {
		return 12
	}
	defer c.Close()
	if !verifiedServer(c) {
		return 13
	}
	return exchange(c, raw, direct, parent, stop, ready)
}

func exchange(c net.Conn, raw []byte, direct bool, parent, stop, ready windows.Handle) int {
	buf := make([]byte, 5+len(raw))
	if direct {
		buf[0] = 1
	}
	binary.LittleEndian.PutUint32(buf[1:5], uint32(len(raw)))
	copy(buf[5:], raw)
	c.SetWriteDeadline(time.Now().Add(5 * time.Second))
	if _, e := c.Write(buf); e != nil {
		return 12
	}
	var reply [1]byte
	for {
		r, e := windows.WaitForMultipleObjects([]windows.Handle{parent, stop}, false, 0)
		if e != nil || r != uint32(windows.WAIT_TIMEOUT) {
			return 0
		}
		c.SetReadDeadline(time.Now().Add(300 * time.Millisecond))
		if _, e = io.ReadFull(c, reply[:]); e != nil {
			if ne, ok := e.(net.Error); ok && ne.Timeout() {
				continue
			}
			return 12
		}
		switch reply[0] {
		case 100:
			windows.ResetEvent(ready)
		case 101:
			windows.SetEvent(ready)
		default:
			return int(reply[0])
		}
	}
}

// Check the specific serving process as well as the pipe object owner.
func verifiedServer(c net.Conn) bool {
	h, ok := c.(interface{ Handle() windows.Handle })
	var pid uint32
	if !ok || windows.GetNamedPipeServerProcessId(h.Handle(), &pid) != nil || pid == 0 {
		return false
	}
	manager, e := windows.OpenSCManager(nil, nil, windows.SC_MANAGER_CONNECT)
	if e != nil {
		return false
	}
	defer windows.CloseServiceHandle(manager)
	service, e := windows.OpenService(manager, windows.StringToUTF16Ptr(brokerName), windows.SERVICE_QUERY_STATUS)
	if e != nil {
		return false
	}
	defer windows.CloseServiceHandle(service)
	s := mgr.Service{Handle: service, Name: brokerName}
	st, e := s.Query()
	return e == nil && st.State == svc.Running && st.ProcessId == pid
}
