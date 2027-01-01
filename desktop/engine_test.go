package main

import (
	"crypto/rand"
	"encoding/base64"
	"github.com/amnezia-vpn/amneziawg-windows/v3/conf"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func key() string { var b [32]byte; rand.Read(b[:]); return base64.StdEncoding.EncodeToString(b[:]) }
func TestProfile(t *testing.T) {
	basic := "[Interface]\nAddress = 10.77.0.2/32\nDNS = 1.1.1.1\nPrivateKey = " + key() + "\n[Peer]\nPublicKey = " + key() + "\nEndpoint = 192.0.2.1:51820\nAllowedIPs = 0.0.0.0/0, ::/0\nPersistentKeepalive = 25\n"
	awg := strings.Replace(basic, "[Peer]", "Jc = 4\nJmin = 40\nJmax = 80\nS1 = 32\nS2 = 26\nS3 = 12\nS4 = 8\nH1 = 100-120\nH2 = 220-250\nH3 = 350-400\nH4 = 510-625\nHeaderProtectionKey = "+key()+"\nRekeyAfterTime = 120\nRekeyTimeout = 5\nRejectAfterTime = 180\nKeepaliveTimeout = 10\nMaxHandshakeAttempts = 20\n[Peer]\nPresharedKey = "+key(), 1)
	awg = strings.Replace(awg, "Keepalive = 25", "Keepalive = 25-35", 1)
	for _, raw := range []string{basic, awg} {
		_, ok := valid(raw)
		if !ok {
			t.Fatal("valid profile rejected")
		}
		enc, e := crypt([]byte(raw), true)
		if e != nil {
			t.Fatal(e)
		}
		f := filepath.Join(t.TempDir(), name+".conf.dpapi")
		if err := os.WriteFile(f, enc, 0600); err != nil {
			t.Fatal(err)
		}
		c, err := conf.LoadFromPath(f)
		if err != nil {
			t.Fatal("service cannot load profile")
		}
		text, err := c.ToUAPI()
		if err != nil || !strings.Contains(text, "allowed_ip=::/0") {
			t.Fatal("VPN conversion failed")
		}
		if raw == awg && !strings.Contains(text, "header_protection_key=") {
			t.Fatal("AWG settings missing")
		}
	}
	for _, raw := range []string{"", strings.Replace(basic, ", ::/0", "", 1), basic + basic, strings.Replace(basic, "DNS =", "PostUp = bad\nDNS =", 1), strings.Replace(basic, "DNS =", "Table = off\nDNS =", 1)} {
		if _, ok := valid(raw); ok {
			t.Fatal("unsafe or partial profile accepted")
		}
	}
}
