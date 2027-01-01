package main

import (
	"path/filepath"
	"strings"
	"syscall"
	"time"

	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"
)

// Only our transient per-session service can be reclaimed after an interrupted shutdown.
func abandoned(root string, c mgr.Config, st svc.Status) bool {
	if st.State != svc.Stopped || st.ProcessId != 0 || c.ServiceType != windows.SERVICE_WIN32_OWN_PROCESS || c.StartType != mgr.StartManual || c.DisplayName != "NEOS VPN" {
		return false
	}
	prefix := filepath.Join(root, "NEOS-")
	cmd := strings.TrimPrefix(c.BinaryPathName, `"`)
	if !strings.HasPrefix(cmd, prefix) || len(cmd) < len(prefix)+32 {
		return false
	}
	session := cmd[len(prefix) : len(prefix)+32]
	return id.MatchString(session) && c.BinaryPathName == syscall.EscapeArg(filepath.Join(prefix+session, "tunnel.exe"))+" service"
}

func createTunnel(m *mgr.Mgr, root, serviceName, exe string) (*mgr.Service, int) {
	recovered := false
	for i := 0; i < 30; i++ {
		s, err := m.CreateService(serviceName, exe, mgr.Config{DisplayName: "NEOS VPN", StartType: mgr.StartManual, SidType: windows.SERVICE_SID_TYPE_UNRESTRICTED, Dependencies: []string{"Nsi", "TcpIp"}}, "service")
		switch err {
		case nil:
			return s, 0
		case windows.ERROR_SERVICE_MARKED_FOR_DELETE:
			time.Sleep(100 * time.Millisecond)
		case windows.ERROR_SERVICE_EXISTS:
			if recovered {
				return nil, 9
			}
			old, e := m.OpenService(serviceName)
			if e == windows.ERROR_SERVICE_DOES_NOT_EXIST {
				continue
			}
			if e != nil {
				return nil, 10
			}
			cfg, ec := old.Config()
			st, es := old.Query()
			if ec != nil || es != nil || !abandoned(root, cfg, st) {
				old.Close()
				return nil, 9
			}
			e = old.Delete()
			old.Close()
			if e != nil && e != windows.ERROR_SERVICE_MARKED_FOR_DELETE {
				return nil, 10
			}
			recovered = true
		case windows.ERROR_ACCESS_DENIED:
			return nil, 10
		default:
			return nil, 6
		}
	}
	return nil, 11
}
