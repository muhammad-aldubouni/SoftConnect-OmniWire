package broker

import (
	"strings"
	"sync"
)

// TopicTree manages subscriptions and retained messages using a trie structure.
type TopicTree struct {
	mu       sync.RWMutex
	root     *topicNode
	retained map[string]*RetainedMessage // exact topic -> retained msg
}

// RetainedMessage holds a retained message for a topic.
type RetainedMessage struct {
	Topic   string
	Payload []byte
	QoS     byte
}

type topicNode struct {
	children    map[string]*topicNode
	subscribers map[*Client]*subscriberEntry
}

type subscriberEntry struct {
	client *Client
	qos    byte
}

// NewTopicTree creates a new topic subscription tree.
func NewTopicTree() *TopicTree {
	return &TopicTree{
		root: &topicNode{
			children:    make(map[string]*topicNode),
			subscribers: make(map[*Client]*subscriberEntry),
		},
		retained: make(map[string]*RetainedMessage),
	}
}

// Subscribe adds a client subscription for a topic filter.
func (t *TopicTree) Subscribe(client *Client, topicFilter string, qos byte) {
	t.mu.Lock()
	defer t.mu.Unlock()

	levels := strings.Split(topicFilter, "/")
	node := t.root

	for _, level := range levels {
		child, ok := node.children[level]
		if !ok {
			child = &topicNode{
				children:    make(map[string]*topicNode),
				subscribers: make(map[*Client]*subscriberEntry),
			}
			node.children[level] = child
		}
		node = child
	}

	node.subscribers[client] = &subscriberEntry{client: client, qos: qos}
}

// Unsubscribe removes a client subscription for a topic filter.
func (t *TopicTree) Unsubscribe(client *Client, topicFilter string) {
	t.mu.Lock()
	defer t.mu.Unlock()

	levels := strings.Split(topicFilter, "/")
	node := t.root

	for _, level := range levels {
		child, ok := node.children[level]
		if !ok {
			return
		}
		node = child
	}

	delete(node.subscribers, client)
}

// UnsubscribeAll removes all subscriptions for a given client ID.
func (t *TopicTree) UnsubscribeAll(client *Client) {
	t.mu.Lock()
	defer t.mu.Unlock()

	t.unsubAll(t.root, client)
}

func (t *TopicTree) unsubAll(node *topicNode, client *Client) {
	delete(node.subscribers, client)
	for _, child := range node.children {
		t.unsubAll(child, client)
	}
}

// Subscribers returns all matching subscribers for a published topic.
// It respects '+' (single-level) and '#' (multi-level) wildcard semantics.
func (t *TopicTree) Subscribers(topic string) []*subscriberEntry {
	t.mu.RLock()
	defer t.mu.RUnlock()

	levels := strings.Split(topic, "/")
	var results []*subscriberEntry
	t.match(t.root, levels, 0, &results)
	return results
}

func (t *TopicTree) match(node *topicNode, levels []string, idx int, results *[]*subscriberEntry) {
	// '#' wildcard matches everything from this level onwards.
	if child, ok := node.children["#"]; ok {
		for _, sub := range child.subscribers {
			*results = append(*results, sub)
		}
	}

	if idx >= len(levels) {
		// We've consumed all levels — collect direct subscribers.
		for _, sub := range node.subscribers {
			*results = append(*results, sub)
		}
		return
	}

	currentLevel := levels[idx]

	// Exact match
	if child, ok := node.children[currentLevel]; ok {
		t.match(child, levels, idx+1, results)
	}

	// '+' single-level wildcard
	if child, ok := node.children["+"]; ok {
		t.match(child, levels, idx+1, results)
	}
}

// SetRetained stores or removes a retained message for a topic.
func (t *TopicTree) SetRetained(topic string, payload []byte, qos byte) {
	t.mu.Lock()
	defer t.mu.Unlock()

	if len(payload) == 0 {
		delete(t.retained, topic)
	} else {
		t.retained[topic] = &RetainedMessage{
			Topic:   topic,
			Payload: payload,
			QoS:     qos,
		}
	}
}

// GetRetained returns retained messages matching a topic filter.
func (t *TopicTree) GetRetained(topicFilter string) []*RetainedMessage {
	t.mu.RLock()
	defer t.mu.RUnlock()

	var results []*RetainedMessage
	for topic, msg := range t.retained {
		if matchTopicFilter(topicFilter, topic) {
			results = append(results, msg)
		}
	}
	return results
}

// matchTopicFilter checks if a concrete topic matches a subscription filter.
func matchTopicFilter(filter, topic string) bool {
	filterLevels := strings.Split(filter, "/")
	topicLevels := strings.Split(topic, "/")

	for i, f := range filterLevels {
		if f == "#" {
			return true
		}
		if i >= len(topicLevels) {
			return false
		}
		if f != "+" && f != topicLevels[i] {
			return false
		}
	}
	return len(filterLevels) == len(topicLevels)
}

// validFilter reports whether wildcards are used only where MQTT allows them.
func validFilter(filter string) bool {
	levels := strings.Split(filter, "/")
	for i, l := range levels {
		if l == "#" && i != len(levels)-1 {
			return false
		}
		if l != "#" && l != "+" && strings.ContainsAny(l, "#+") {
			return false
		}
	}
	return filter != ""
}

// covers reports whether every topic matched by requested is also matched by allowed.
// requested may be a filter or a concrete topic.
func covers(allowed, requested string) bool {
	a := strings.Split(allowed, "/")
	r := strings.Split(requested, "/")
	for i, level := range a {
		if level == "#" {
			return true
		}
		if i >= len(r) || r[i] == "#" || (level != "+" && level != r[i]) {
			return false
		}
	}
	return len(a) == len(r)
}
