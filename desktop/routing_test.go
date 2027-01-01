package main

import (
	"github.com/amnezia-vpn/amneziawg-windows/v3/conf"
	"net"
	"testing"
)

func TestDirectRussia(t *testing.T) {
	raw := []byte("[Interface]\nPrivateKey = " + key() + "\nAddress = 10.77.0.2/32\nDNS = 1.1.1.1\n[Peer]\nPublicKey = " + key() + "\nEndpoint = 192.0.2.1:51820\nAllowedIPs = 0.0.0.0/0\nAllowedIPs = ::/0\n")
	split, ok := splitProfile(raw)
	if !ok {
		t.Fatal("split failed")
	}
	c, e := conf.FromWgQuick(string(split), name)
	if e != nil {
		t.Fatal(e)
	}
	if _, ok := valid(string(raw)); !ok {
		t.Fatal("mutated profile")
	}
	for s, want := range map[string]bool{"77.88.8.8": false, "2.56.24.12": false, "1.1.1.1": true, "8.8.8.8": true, "2606:4700:4700::1111": true, "2001:4860:4860::8888": true, "2a02:6b8::1": false} {
		found := false
		for _, a := range c.Peers[0].AllowedIPs {
			n := net.IPNet{IP: a.IP, Mask: net.CIDRMask(int(a.Cidr), len(a.IP)*8)}
			if n.Contains(net.ParseIP(s)) {
				found = true
				break
			}
		}
		if found != want {
			t.Errorf("%s via VPN = %v", s, found)
		}
	}
}
