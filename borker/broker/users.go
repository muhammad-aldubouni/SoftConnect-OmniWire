package broker

import (
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
)

// User is one entry of the users file.
type User struct {
	// Passwords are random 256-bit keys made by AddUser, so a fast hash is enough.
	PasswordSHA256 string   `json:"password_sha256"`
	Topics         []string `json:"topics"`
}

// Users maps a username to its entry.
// shortcut: read once at startup, so restart the broker after adding or removing a user.
type Users map[string]User

// LoadUsers reads and validates a users file.
func LoadUsers(path string) (Users, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	users := Users{}
	if err := json.Unmarshal(data, &users); err != nil {
		return nil, fmt.Errorf("%s: %w", path, err)
	}
	for name, u := range users {
		if err := validateUser(name, u.Topics); err != nil {
			return nil, fmt.Errorf("%s: %w", path, err)
		}
	}
	return users, nil
}

func validateUser(name string, topics []string) error {
	if name == "" || strings.ContainsAny(name, "/#+") {
		return fmt.Errorf("username %q must be non-empty without / # +", name)
	}
	for _, t := range topics {
		if !validFilter(t) {
			return fmt.Errorf("user %q has an invalid topic filter %q", name, t)
		}
	}
	return nil
}

// Auth checks a username and password.
func (u Users) Auth(username string, password []byte) bool {
	user, ok := u[username]
	sum := sha256.Sum256(password)
	match := subtle.ConstantTimeCompare([]byte(hex.EncodeToString(sum[:])), []byte(user.PasswordSHA256))
	return ok && match == 1
}

// Topics returns the filters a user may use.
func (u Users) Topics(username string) []string { return u[username].Topics }

// AddUser adds a user to the file and returns its generated password.
// It never overwrites an existing user.
func AddUser(path, name string, topics []string) (string, error) {
	if err := validateUser(name, topics); err != nil {
		return "", err
	}
	users, err := LoadUsers(path)
	if errors.Is(err, fs.ErrNotExist) {
		users = Users{}
	} else if err != nil {
		return "", err
	}
	if _, ok := users[name]; ok {
		return "", fmt.Errorf("user %q already exists", name)
	}

	key := make([]byte, 32)
	rand.Read(key) // never fails
	password := hex.EncodeToString(key)
	sum := sha256.Sum256([]byte(password))
	users[name] = User{PasswordSHA256: hex.EncodeToString(sum[:]), Topics: topics}

	data, err := json.MarshalIndent(users, "", "  ")
	if err != nil {
		return "", err
	}
	// Write then rename, so a failure cannot destroy the existing users.
	tmp, err := os.CreateTemp(filepath.Dir(path), ".users-*") // created 0600
	if err != nil {
		return "", err
	}
	defer os.Remove(tmp.Name())
	_, err = tmp.Write(data)
	if err := errors.Join(err, tmp.Close()); err != nil {
		return "", err
	}
	return password, os.Rename(tmp.Name(), path)
}
