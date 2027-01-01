package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"
)

func TestMixedDelivery(t *testing.T) {
	v := vault{Token: strings.Repeat("x", 43), Device: "1234ABCD", Keys: map[string]string{}}
	if e := v.addKeys(3); e != nil {
		t.Fatal(e)
	}
	good := peer{ID: "a2535574-e55b-49e1-9d6d-0366f3183307", ServerKey: key(), Server: "Test", Pub: v.Spare[0], Endpoint: "192.0.2.1:51820", Address: "10.77.0.2"}
	missing := good
	missing.ID = "a2535574-e55b-49e1-9d6d-0366f3183308"
	missing.Pub = key()
	missing.Box = "invalid"
	invalid := good
	invalid.ID = "a2535574-e55b-49e1-9d6d-0366f3183309"
	invalid.Pub = v.Spare[1]
	invalid.Box = "invalid"
	v.Spare = nil
	v.Items = []entry{{ID: invalid.ID, Pub: invalid.Pub}}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == "GET" {
			json.NewEncoder(w).Encode(map[string]any{"data": map[string]any{"device": v.Device, "profiles": []peer{missing, good, invalid}, "available": 3}})
			return
		}
		var b struct {
			IDs        []string
			PublicKeys []string
		}
		if json.NewDecoder(r.Body).Decode(&b) != nil || len(b.IDs) != 1 || b.IDs[0] != good.ID || len(b.PublicKeys) != 5 {
			t.Error("wrong receipt")
		}
		w.Write([]byte(`{"data":true}`))
	}))
	defer srv.Close()
	client.Transport = localTransport(strings.TrimPrefix(srv.URL, "http://127.0.0.1:"))
	defer func() { client.Transport = nil }()
	path := filepath.Join(t.TempDir(), "air.bin")
	code, e := v.sync(path, request{Action: "sync"})
	if code != "partial:2" || e != nil {
		t.Fatal(code, e)
	}
	saved, e := loadVault(path)
	if e != nil || len(saved.Items) != 1 || saved.Items[0].ID != good.ID || saved.Keys[invalid.Pub] == "" || len(saved.Spare) != 0 {
		t.Fatal("mixed delivery")
	}
}
