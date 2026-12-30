package broker_test

import (
	"context"
	"io"
	"log"
	"net"
	"testing"
	"time"

	"github.com/coder/websocket"

	"mqtts-broker/broker"
)

func TestWebSocket(t *testing.T) {
	b := broker.New(broker.Config{}, log.New(io.Discard, "", 0))
	tcp, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	web, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { tcp.Close(); web.Close() })
	go b.Serve(tcp)
	go b.ServeWebSocket(web)

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	ws, _, err := websocket.Dial(ctx, "ws://"+web.Addr().String()+"/mqtt",
		&websocket.DialOptions{Subprotocols: []string{"mqtt"}})
	if err != nil {
		t.Fatal(err)
	}
	defer ws.CloseNow()
	if ws.Subprotocol() != "mqtt" { // browsers reject the connection otherwise
		t.Fatalf("subprotocol %q", ws.Subprotocol())
	}
	app := websocket.NetConn(ctx, ws, websocket.MessageBinary)
	expect := func(conn net.Conn, want byte) {
		t.Helper()
		if kind, _, err := readPacket(conn, 2*time.Second); err != nil || kind != want {
			t.Fatalf("want packet %d, got %d: %v", want, kind, err)
		}
	}

	// One packet split over two messages still reads as one.
	connect := buildConnect("app")
	app.Write(connect[:3])
	app.Write(connect[3:])
	expect(app, 2)
	app.Write(buildSubscribe(1, "board/state", 0))
	expect(app, 9)

	board, err := net.Dial("tcp", tcp.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	defer board.Close()
	board.Write(buildConnect("board"))
	expect(board, 2)
	board.Write(buildSubscribe(1, "app/fan", 0))
	expect(board, 9)

	app.Write(buildPublish("app/fan", []byte("90"), 0, 0))
	if got := message(board, 2*time.Second); got != "90" {
		t.Fatalf("app to board: %q", got)
	}
	board.Write(buildPublish("board/state", []byte("on"), 0, 0))
	if got := message(app, 2*time.Second); got != "on" {
		t.Fatalf("board to app: %q", got)
	}
}
