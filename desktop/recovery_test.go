package main

import (
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"
	"testing"
)

func TestRecoverOnlyOwnStoppedTunnel(t *testing.T) {
	root := "C:\\Program Files"
	cfg := mgr.Config{DisplayName: "NEOS VPN", ServiceType: windows.SERVICE_WIN32_OWN_PROCESS, StartType: mgr.StartManual, BinaryPathName: `"C:\Program Files\NEOS-2e747b5a9c474edb9499ee6e3fa25fca\tunnel.exe" service`}
	st := svc.Status{State: svc.Stopped}
	if !abandoned(root, cfg, st) {
		t.Fatal("orphan not recognized")
	}
	for _, state := range []svc.State{svc.StartPending, svc.StopPending, svc.Running, svc.Paused, 0} {
		if abandoned(root, cfg, svc.Status{State: state}) {
			t.Fatal(state)
		}
	}
	if abandoned(root, cfg, svc.Status{State: svc.Stopped, ProcessId: 1}) {
		t.Fatal("live PID")
	}
	for _, change := range []func(*mgr.Config){
		func(c *mgr.Config) { c.DisplayName = "Other" },
		func(c *mgr.Config) { c.BinaryPathName += " extra" },
		func(c *mgr.Config) { c.BinaryPathName = `"C:\Program Files\NEOS-bad\tunnel.exe" service` },
		func(c *mgr.Config) { c.StartType = mgr.StartAutomatic },
		func(c *mgr.Config) { c.ServiceType = windows.SERVICE_WIN32_SHARE_PROCESS },
	} {
		other := cfg
		change(&other)
		if abandoned(root, other, st) {
			t.Fatal(other)
		}
	}
}
