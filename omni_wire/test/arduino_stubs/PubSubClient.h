// loop() hands over one waiting message per call, like the real library.
#pragma once
#include "WiFi.h"
std::deque<std::pair<std::string, std::string>> inbox;
struct PubSubClient {
  void (*receive)(char*, byte*, unsigned int) = nullptr;
  bool online = false;
  PubSubClient(WiFiClient&) {}
  void setServer(const char* host, int port) { printf("server %s %d\n", host, port); }
  void setCallback(void (*callback)(char*, byte*, unsigned int)) { receive = callback; }
  void setKeepAlive(int) {}
  void setSocketTimeout(int) {}
  bool connected() { return online; }
  bool connect(const char*, const char* user, const char* password) {
    printf("login %s %s\n", user, password);
    return online = true;
  }
  bool subscribe(const char* topic, int) { printf("subscribe %s\n", topic); return true; }
  int state() { return 0; }
  void loop() {
    if (inbox.empty()) return;
    std::string topic = inbox.front().first, payload = inbox.front().second;
    inbox.pop_front();
    printf("message %s\n", payload.c_str());
    receive(&topic[0], (byte*)payload.data(), payload.size());
  }
};
