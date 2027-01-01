package main

import (
	"crypto/ed25519"
	"crypto/sha256"
	_ "embed"
	"encoding/json"
	"fmt"
	"golang.org/x/sys/windows"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

//go:embed update.pub
var releaseKey string

const currentBuild = 34

type updateInfo struct {
	Version                         string
	Build                           int
	Size                            int64
	Sha256, Signature, Ru, En, Path string
}

var versionPattern = regexp.MustCompile(`^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,5}$`)

func (u updateInfo) valid(public string) bool {
	if !versionPattern.MatchString(u.Version) || u.Build < 1 || u.Size < 1 || u.Size > 250<<20 || len(u.Sha256) != 64 || len(u.Ru)+len(u.En) > 4096 || strings.ContainsAny(u.Ru+u.En, "\r\n\x00") || u.Path != "" {
		return false
	}
	key, e := b64.DecodeString(public)
	if e != nil || len(key) != ed25519.PublicKeySize {
		return false
	}
	sig, e := b64.DecodeString(u.Signature)
	msg := fmt.Sprintf("NEOS-msi-v1\n%s\n%d\n%d\n%s\n%s\n%s", u.Version, u.Build, u.Size, u.Sha256, u.Ru, u.En)
	return e == nil && ed25519.Verify(key, []byte(msg), sig)
}
func (u updateInfo) download(v *vault, dir string) (string, error) {
	req, e := http.NewRequest("GET", panel+"windows-update/"+strconv.Itoa(u.Build), nil)
	if e != nil {
		return "", e
	}
	req.Header.Set("Authorization", "Bearer "+v.Token)
	dl := *client
	dl.Timeout = 3 * time.Minute
	res, e := dl.Do(req)
	if e != nil {
		return "", e
	}
	defer res.Body.Close()
	if res.StatusCode != 200 || res.ContentLength != -1 && res.ContentLength != u.Size {
		return "", bad
	}
	if e = os.MkdirAll(dir, 0700); e != nil {
		return "", e
	}
	f, e := os.CreateTemp(dir, "NEOS-"+u.Version+"-*.msi")
	if e != nil {
		return "", e
	}
	hash := sha256.New()
	n, err := io.Copy(io.MultiWriter(f, hash), io.LimitReader(res.Body, u.Size+1))
	closeErr := f.Close()
	if err != nil || closeErr != nil || n != u.Size || fmt.Sprintf("%x", hash.Sum(nil)) != u.Sha256 {
		os.Remove(f.Name())
		return "", bad
	}
	return f.Name(), nil
}
func updates(expected string) int {
	file, e := homeFile()
	if e != nil {
		return 1
	}
	v, e := loadVault(file)
	if e != nil || v.Device == "" || v.Token == "" {
		return 2
	}
	var u updateInfo
	if v.call("GET", "windows-update", nil, &u) != nil {
		return 3
	}
	if u.Build != 0 && !u.valid(releaseKey) {
		return 4
	}
	if expected != "" {
		if u.Build <= currentBuild || expected != u.Sha256 {
			return 5
		}
		root, e := windows.KnownFolderPath(windows.FOLDERID_LocalAppData, 0)
		if e != nil {
			return 6
		}
		u.Path, e = u.download(&v, filepath.Join(root, "NEOS", "Updates"))
		if e != nil {
			return 7
		}
	} else if u.Build <= currentBuild {
		u = updateInfo{}
	}
	if json.NewEncoder(os.Stdout).Encode(u) != nil {
		return 8
	}
	return 0
}
