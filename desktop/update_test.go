package main

import (
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
)

func TestSignedWindowsInstaller(t *testing.T) {
	base := os.Getenv("NEOS_TEST_BUNDLE")
	if base == "" {
		t.Skip("requires signed MSI")
	}
	data, e := os.ReadFile(base + "/windows-34.msi")
	if e != nil {
		t.Fatal(e)
	}
	b, e := os.ReadFile(base + "/windows-release.json")
	if e != nil {
		t.Fatal(e)
	}
	var u updateInfo
	if json.Unmarshal(b, &u) != nil || !u.valid(releaseKey) || u.Build != currentBuild || fmt.Sprintf("%x", sha256.Sum256(data)) != u.Sha256 {
		t.Fatal("unsigned release")
	}
	for _, edit := range []func(*updateInfo){func(x *updateInfo) { x.Build++ }, func(x *updateInfo) { x.En += "." }, func(x *updateInfo) { x.Sha256 = strings.Repeat("1", 64) }, func(x *updateInfo) { x.Path = "test.msi" }} {
		x := u
		edit(&x)
		if x.valid(releaseKey) {
			t.Fatal("tampered manifest accepted")
		}
	}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer test" || r.URL.Path != "/api/v1/phones/windows-update/34" {
			w.WriteHeader(401)
			return
		}
		w.Write(data)
	}))
	defer srv.Close()
	prev := client.Transport
	client.Transport = localTransport(strings.Split(srv.URL, ":")[2])
	defer func() { client.Transport = prev }()
	dir := t.TempDir()
	if _, e := u.download(&vault{Token: "test"}, dir); e != nil {
		t.Fatal(e)
	}
	data[0] ^= 1
	if _, e := u.download(&vault{Token: "test"}, dir); e == nil {
		t.Fatal("bad MSI accepted")
	}
	files, _ := os.ReadDir(dir)
	if len(files) != 1 {
		t.Fatal("temporary file left behind")
	}
}
