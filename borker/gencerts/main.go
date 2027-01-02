// Makes the broker's TLS certificates: an authority that devices are given,
// made once, and a server certificate signed by it.
//
//	go run ./gencerts <server IP or domain> [days] [folder]
package main

import (
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/pem"
	"errors"
	"fmt"
	"io/fs"
	"net"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

const authorityDays = 3650

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "usage: gencerts <server IP or domain> [days] [folder]")
		os.Exit(2)
	}
	days, folder := authorityDays, "certs"
	var err error
	if len(os.Args) > 2 {
		days, err = strconv.Atoi(os.Args[2])
	}
	if len(os.Args) > 3 {
		folder = os.Args[3]
	}
	if err == nil {
		err = generate(os.Args[1], days, folder)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	fmt.Println("Certificates are in", folder, "- give clients ca.crt.")
}

// generate writes server.crt and server.key for host into folder, and ca.crt
// and ca.key when there are none yet.
func generate(host string, days int, folder string) error {
	if host == "" || days < 1 {
		return errors.New("give a server name or IP, and at least one day")
	}
	ip := net.ParseIP(host)
	// A mistyped IP must not become a certificate for a name.
	if ip == nil && (strings.Contains(host, ":") || strings.Trim(host, "0123456789.") == "") {
		return fmt.Errorf("%q is not an IP address", host)
	}
	if err := os.MkdirAll(folder, 0o755); err != nil {
		return err
	}
	ca, caKey, err := authority(folder)
	if err != nil {
		return err
	}

	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		return err
	}
	server := template("localhost", days)
	server.BasicConstraintsValid = true
	server.KeyUsage = x509.KeyUsageDigitalSignature | x509.KeyUsageKeyEncipherment
	server.ExtKeyUsage = []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth}
	server.DNSNames = []string{"localhost", "*.local", host}
	server.IPAddresses = []net.IP{net.IPv4(127, 0, 0, 1), net.IPv6loopback}
	// An IP stays listed as a name too: some boards read only the names.
	if ip != nil {
		server.IPAddresses = append(server.IPAddresses, ip)
	}
	der, err := x509.CreateCertificate(rand.Reader, server, ca, &key.PublicKey, caKey)
	if err != nil {
		return fmt.Errorf("sign the server certificate: %w", err)
	}
	if err := writeKey(filepath.Join(folder, "server.key"), key); err != nil {
		return err
	}
	return writePEM(filepath.Join(folder, "server.crt"), "CERTIFICATE", der, 0o644)
}

// authority reads the one in folder, which devices already trust, or makes it.
func authority(folder string) (*x509.Certificate, crypto.Signer, error) {
	crtPath, keyPath := filepath.Join(folder, "ca.crt"), filepath.Join(folder, "ca.key")
	crt, crtErr := os.ReadFile(crtPath)
	key, keyErr := os.ReadFile(keyPath)
	noCrt, noKey := errors.Is(crtErr, fs.ErrNotExist), errors.Is(keyErr, fs.ErrNotExist)
	switch {
	case noCrt && noKey:
		return newAuthority(crtPath, keyPath)
	case noCrt || noKey:
		return nil, nil, fmt.Errorf("only one of ca.key and ca.crt is in %s: restore the other first", folder)
	case crtErr != nil:
		return nil, nil, crtErr
	case keyErr != nil:
		return nil, nil, keyErr
	}

	block, _ := pem.Decode(crt)
	if block == nil {
		return nil, nil, fmt.Errorf("%s is not a certificate", crtPath)
	}
	ca, err := x509.ParseCertificate(block.Bytes)
	if err != nil {
		return nil, nil, fmt.Errorf("read %s: %w", crtPath, err)
	}
	signer, err := parseKey(key)
	if err != nil {
		return nil, nil, fmt.Errorf("read %s: %w", keyPath, err)
	}
	return ca, signer, nil
}

// parseKey reads the key forms OpenSSL has written over the years.
func parseKey(data []byte) (crypto.Signer, error) {
	for block, rest := pem.Decode(data); block != nil; block, rest = pem.Decode(rest) {
		switch block.Type {
		case "PRIVATE KEY":
			parsed, err := x509.ParsePKCS8PrivateKey(block.Bytes)
			if signer, ok := parsed.(crypto.Signer); ok {
				return signer, nil
			}
			return nil, fmt.Errorf("unusable key: %v", err)
		case "RSA PRIVATE KEY":
			return x509.ParsePKCS1PrivateKey(block.Bytes)
		case "EC PRIVATE KEY":
			return x509.ParseECPrivateKey(block.Bytes)
		}
	}
	return nil, errors.New("no private key without a password in it")
}

func newAuthority(crtPath, keyPath string) (*x509.Certificate, crypto.Signer, error) {
	key, err := rsa.GenerateKey(rand.Reader, 4096)
	if err != nil {
		return nil, nil, err
	}
	ca := template("MQTTS-CA", authorityDays)
	ca.IsCA, ca.BasicConstraintsValid = true, true
	ca.KeyUsage = x509.KeyUsageCertSign | x509.KeyUsageCRLSign
	der, err := x509.CreateCertificate(rand.Reader, ca, ca, &key.PublicKey, key)
	if err != nil {
		return nil, nil, err
	}
	if err := writeKey(keyPath, key); err != nil {
		return nil, nil, err
	}
	if err := writePEM(crtPath, "CERTIFICATE", der, 0o644); err != nil {
		return nil, nil, err
	}
	parsed, err := x509.ParseCertificate(der)
	return parsed, key, err
}

func template(name string, days int) *x509.Certificate {
	now := time.Now()
	return &x509.Certificate{
		Subject: pkix.Name{
			Country: []string{"US"}, Province: []string{"Dev"}, Locality: []string{"Dev"},
			Organization: []string{"MQTTS-Broker"}, CommonName: name,
		},
		// A little early, for a device whose clock is behind.
		NotBefore: now.Add(-5 * time.Minute),
		NotAfter:  now.AddDate(0, 0, days),
	}
}

func writeKey(path string, key *rsa.PrivateKey) error {
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		return err
	}
	return writePEM(path, "PRIVATE KEY", der, 0o600)
}

func writePEM(path, kind string, der []byte, mode os.FileMode) error {
	if err := os.WriteFile(path, pem.EncodeToMemory(&pem.Block{Type: kind, Bytes: der}), mode); err != nil {
		return err
	}
	// A file that was already there keeps its old mode otherwise.
	return os.Chmod(path, mode)
}
