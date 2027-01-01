package main

import (
	"bufio"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

type localTransport string

func (t localTransport) RoundTrip(r *http.Request) (*http.Response, error) {
	r.URL.Scheme = "http"
	r.URL.Host = "127.0.0.1:" + string(t)
	return http.DefaultTransport.RoundTrip(r)
}
func TestPCPanel(t *testing.T) {
	f := os.Getenv("NEOS_PANEL_TEST")
	if f == "" {
		t.Skip("requires fixture alongside test backend")
	}
	p := exec.Command("node", f)
	out, _ := p.StdoutPipe()
	p.Stderr = os.Stderr
	if e := p.Start(); e != nil {
		t.Fatal(e)
	}
	defer func() { p.Process.Kill(); p.Wait() }()
	scan := bufio.NewScanner(out)
	if !scan.Scan() {
		t.Fatal("no server")
	}
	port := scan.Text()
	client.Transport = localTransport(port)
	defer func() { client.Transport = nil }()
	path := filepath.Join(t.TempDir(), "air.bin")
	var v vault
	if _, e := v.sync(path, request{Action: "enroll", Email: "pc@example.org"}); e != nil || len(v.Device) != 8 {
		t.Fatal(e)
	}
	r, e := http.Post("http://127.0.0.1:"+port+"/issue", "application/json", nil)
	if e != nil || r.StatusCode != 200 {
		t.Fatal("issue")
	}
	r.Body.Close()
	if code, e := v.sync(path, request{Action: "sync"}); e != nil || code != "" {
		t.Fatal("sync", e, code)
	}
	saved, e := loadVault(path)
	if e != nil || len(saved.Items) != 2 {
		t.Fatal("saved")
	}
	if !strings.Contains(saved.Items[0].Label+saved.Items[1].Label, "AWG") {
		t.Fatal("AWG missing")
	}
	before, err := os.Stat(path)
	if err != nil {
		t.Fatal(err)
	}
	if code, err := saved.sync(path, request{Action: "sync"}); err != nil || code != "" {
		t.Fatal("repeat sync", code, err)
	}
	after, err := os.Stat(path)
	if err != nil || !os.SameFile(before, after) {
		t.Fatal("unchanged profiles rewrote the vault", err)
	}
	r, e = http.Get("http://127.0.0.1:" + port + "/check")
	if e != nil || r.StatusCode != 200 {
		t.Fatal("receipt")
	}
	r.Body.Close()
	if code, e := saved.sync(path, request{Action: "revoke", ID: saved.Items[0].ID}); e != nil || code != "queued" || len(saved.Items) != 1 {
		t.Fatal("queue", code, e)
	}
	if _, e := saved.sync(path, request{Action: "sync"}); e != nil || len(saved.Items) != 1 {
		t.Fatal("reappeared", e)
	}
	p.Process.Kill()
	if _, e := saved.sync(path, request{Action: "sync"}); e == nil {
		t.Fatal("offline")
	}
	keep, e := loadVault(path)
	if e != nil || len(keep.Items) != 1 {
		t.Fatal("lost cache")
	}
}
