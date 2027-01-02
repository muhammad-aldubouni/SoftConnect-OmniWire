package main

import (
	"bytes"
	"crypto/tls"
	"crypto/x509"
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

// checks that the certificate in folder is trusted through its ca.crt for each
// name a client may use.
func check(t *testing.T, folder string, names ...string) {
	t.Helper()
	pair, err := tls.LoadX509KeyPair(filepath.Join(folder, "server.crt"), filepath.Join(folder, "server.key"))
	if err != nil {
		t.Fatal(err)
	}
	ca, _ := os.ReadFile(filepath.Join(folder, "ca.crt"))
	roots := x509.NewCertPool()
	roots.AppendCertsFromPEM(ca)
	for _, name := range names {
		if _, err := pair.Leaf.Verify(x509.VerifyOptions{Roots: roots, DNSName: name}); err != nil {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestNewAuthorityIsKept(t *testing.T) {
	folder := t.TempDir()
	if err := generate("192.168.1.10", 30, folder); err != nil {
		t.Fatal(err)
	}
	check(t, folder, "192.168.1.10", "localhost", "127.0.0.1", "::1", "pi.local")
	first, _ := os.ReadFile(filepath.Join(folder, "ca.crt"))

	if err := generate("mqtt.example.com", 30, folder); err != nil {
		t.Fatal(err)
	}
	check(t, folder, "mqtt.example.com")
	second, _ := os.ReadFile(filepath.Join(folder, "ca.crt"))
	if !bytes.Equal(first, second) {
		t.Error("the authority changed: devices would stop trusting the broker")
	}
	for _, name := range []string{"ca.key", "server.key"} {
		info, _ := os.Stat(filepath.Join(folder, name))
		if mode := info.Mode().Perm(); mode != 0o600 && os.PathSeparator == '/' {
			t.Errorf("%s is readable by others: %o", name, mode)
		}
	}
}

// Projects made before this program have authorities from OpenSSL.
func TestOpenSSLAuthority(t *testing.T) {
	if _, err := exec.LookPath("openssl"); err != nil {
		t.Skip("no openssl to make one with")
	}
	for name, form := range map[string][]string{"PKCS8": {}, "PKCS1": {"-traditional"}} {
		t.Run(name, func(t *testing.T) {
			folder := t.TempDir()
			key, crt := filepath.Join(folder, "ca.key"), filepath.Join(folder, "ca.crt")
			for _, args := range [][]string{
				append(append([]string{"genrsa"}, form...), "-out", key, "2048"),
				{"req", "-new", "-x509", "-days", "99", "-key", key, "-out", crt, "-subj", "/CN=Old"},
			} {
				if out, err := exec.Command("openssl", args...).CombinedOutput(); err != nil {
					t.Fatalf("%s", out)
				}
			}
			if err := generate("10.0.0.5", 30, folder); err != nil {
				t.Fatal(err)
			}
			check(t, folder, "10.0.0.5")
		})
	}
}

func TestRefusals(t *testing.T) {
	folder := t.TempDir()
	for _, host := range []string{"", "192.168.1", "a:b"} {
		if generate(host, 30, folder) == nil {
			t.Errorf("%q was accepted", host)
		}
	}
	if err := os.WriteFile(filepath.Join(folder, "ca.crt"), []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	if generate("localhost", 30, folder) == nil {
		t.Error("half an authority was accepted")
	}
}
