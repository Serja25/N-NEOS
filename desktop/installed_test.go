package main

import (
	"github.com/amnezia-vpn/amneziawg-go/v3/ipc/namedpipe"
	"golang.org/x/sys/windows"
	"io"
	"os"
	"testing"
	"time"
)

// Explicit local smoke test. An empty profile must fail before any tunnel starts.
func TestInstalledNEOS(t *testing.T) {
	if os.Getenv("NEOS_CHECK_INSTALLED") != "1" {
		t.Skip("requires installed MSI")
	}
	system, e := windows.CreateWellKnownSid(windows.WinLocalSystemSid)
	if e != nil {
		t.Fatal(e)
	}
	c, e := (&namedpipe.DialConfig{ExpectedOwner: system}).DialTimeout(controlPipe, 2*time.Second)
	if e != nil {
		t.Fatal(e)
	}
	defer c.Close()
	if !verifiedServer(c) {
		t.Fatal("unexpected service")
	}
	c.SetDeadline(time.Now().Add(3 * time.Second))
	if _, e = c.Write([]byte{0, 0, 0, 0, 0}); e != nil {
		t.Fatal(e)
	}
	var code [1]byte
	if _, e = io.ReadFull(c, code[:]); e != nil || code[0] != 4 {
		t.Fatalf("expected refusal, code %d, error %v", code[0], e)
	}
}
