package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"github.com/amnezia-vpn/amneziawg-go/v3/conn"
	"github.com/amnezia-vpn/amneziawg-go/v3/device"
	"github.com/amnezia-vpn/amneziawg-go/v3/tun"
	"golang.org/x/sys/unix"
	"net/netip"
	"strconv"
	"strings"
)

// Calls are serialized by the Android VPN service.
var active *device.Device
var bind conn.Bind

//export neosOpen
func neosOpen(fd C.int, config *C.char) C.int {
	if active != nil {
		return -1
	}
	dup, err := unix.Dup(int(fd))
	if err != nil {
		return -1
	}
	if err = unix.SetNonblock(dup, true); err != nil {
		unix.Close(dup)
		return -1
	}
	t, _, err := tun.CreateUnmonitoredTUNFromFD(dup)
	if err != nil {
		return -1
	}
	b := conn.NewStdNetBind()
	d := device.NewDevice(t, b, device.NewLogger(device.LogLevelSilent, ""))
	if d.IpcSet(C.GoString(config)) != nil || d.Up() != nil {
		d.Close()
		return -1
	}
	active = d
	bind = b
	return 0
}

//export neosSocket
func neosSocket(ipv6 C.int) C.int {
	b, ok := bind.(conn.PeekLookAtSocketFd)
	if !ok {
		return -1
	}
	var fd int
	var err error
	if ipv6 == 0 {
		fd, err = b.PeekLookAtSocketFd4()
	} else {
		fd, err = b.PeekLookAtSocketFd6()
	}
	if err != nil {
		return -1
	}
	return C.int(fd)
}

//export neosEndpoint
func neosEndpoint(endpoint *C.char, keep C.int) C.int {
	if active == nil {
		return -1
	}
	addr, err := netip.ParseAddrPort(C.GoString(endpoint))
	if err != nil {
		return -1
	}
	s, err := active.IpcGet()
	if err != nil {
		return -1
	}
	for _, line := range strings.Split(s, "\n") {
		if strings.HasPrefix(line, "public_key=") {
			if active.IpcSet(line+"\nendpoint="+addr.String()+"\npersistent_keepalive_interval="+strconv.Itoa(int(keep))+"\n") == nil {
				return 0
			}
		}
	}
	return -1
}

//export neosReply
func neosReply() C.longlong {
	if active == nil {
		return -1
	}
	s, err := active.IpcGet()
	if err != nil {
		return -1
	}
	for _, line := range strings.Split(s, "\n") {
		if strings.HasPrefix(line, "last_handshake_time_sec=") {
			v, _ := strconv.ParseInt(strings.TrimPrefix(line, "last_handshake_time_sec="), 10, 64)
			return C.longlong(v)
		}
	}
	return 0
}

//export neosClose
func neosClose() {
	if active != nil {
		active.Close()
		active = nil
		bind = nil
	}
}
func main() {}
