#pragma once
#include "Arduino.h"
#define WL_CONNECTED 3
struct WiFiClass {
  void begin(const char* name, const char* password) { printf("wifi %s %s\n", name, password); }
  int status() { return WL_CONNECTED; }
} WiFi;
struct WiFiClient {};
