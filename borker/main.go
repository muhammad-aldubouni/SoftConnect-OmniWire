package main

import (
	"crypto/tls"
	"flag"
	"fmt"
	"log"
	"os"
	"strings"

	"mqtts-broker/broker"
)

func main() {
	var (
		tcpAddr   = flag.String("tcp", "", "Plain MQTT listen address, e.g. :1883 (off by default: sends passwords unencrypted)")
		tlsAddr   = flag.String("tls", ":8883", "MQTTS listen address (empty to disable)")
		wsAddr    = flag.String("ws", "", "Plain WebSocket listen address for browsers, e.g. :8083 (sends passwords unencrypted)")
		wssAddr   = flag.String("wss", "", "Secure WebSocket listen address for browsers, e.g. :8884")
		certFile  = flag.String("cert", "certs/server.crt", "TLS certificate file")
		keyFile   = flag.String("key", "certs/server.key", "TLS private key file")
		noTLS     = flag.Bool("no-tls", false, "Disable the TLS listeners (MQTTS and -wss)")
		usersFile = flag.String("users", "users.json", "Users file")
		addUser   = flag.String("add-user", "", "Add a user, print its password and exit")
		topics    = flag.String("topics", "", "Comma-separated topic filters for -add-user (default devices/<name>/#)")
	)
	flag.Parse()

	logger := log.New(os.Stdout, "[mqtts-broker] ", log.LstdFlags|log.Lmsgprefix)

	if *addUser != "" {
		if *topics == "" {
			*topics = "devices/" + *addUser + "/#"
		}
		password, err := broker.AddUser(*usersFile, *addUser, strings.Split(*topics, ","))
		if err != nil {
			logger.Fatalf("add user: %v", err)
		}
		fmt.Printf("user:     %s\ntopics:   %s\npassword: %s\n", *addUser, *topics, password)
		fmt.Println("The password is shown only now. Restart the broker to load the user.")
		return
	}

	users, err := broker.LoadUsers(*usersFile)
	if err != nil {
		logger.Fatalf("load users (create one with -add-user NAME): %v", err)
	}
	cfg := broker.Config{TCPAddr: *tcpAddr, WSAddr: *wsAddr, Auth: users.Auth, Topics: users.Topics}

	if !*noTLS && (*tlsAddr != "" || *wssAddr != "") {
		cert, err := tls.LoadX509KeyPair(*certFile, *keyFile)
		if err != nil {
			logger.Fatalf("load TLS cert/key (run go run ./gencerts <host>): %v", err)
		}
		cfg.TLSAddr, cfg.WSSAddr = *tlsAddr, *wssAddr
		cfg.TLSConfig = &tls.Config{
			Certificates: []tls.Certificate{cert},
			MinVersion:   tls.VersionTLS12,
		}
	}
	if cfg.TCPAddr == "" && cfg.TLSAddr == "" && cfg.WSAddr == "" && cfg.WSSAddr == "" {
		logger.Fatal("no listener enabled")
	}

	logger.Printf("Starting MQTT broker with %d user(s)...", len(users))

	b := broker.New(cfg, logger)
	if err := b.ListenAndServe(); err != nil {
		logger.Fatalf("broker error: %v", err)
	}
}
