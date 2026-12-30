// Just enough of Arduino to run a generated sketch on the computer.
#pragma once
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <string>

typedef unsigned char byte;
#define HEX 16
#define OUTPUT 1
#define INPUT_PULLUP 2
#define constrain(x, low, high) ((x) < (low) ? (low) : (x) > (high) ? (high) : (x))

struct String {
  std::string s;
  String() {}
  String(const char* text) : s(text) {}
  String(uint32_t number, int) : s(std::to_string(number)) {}
  String& operator+=(char c) { s += c; return *this; }
  bool operator==(const char* other) const { return s == other; }
  bool operator==(const String& other) const { return s == other.s; }
  bool operator!=(const String& other) const { return s != other.s; }
  long toInt() const { return atol(s.c_str()); }
  float toFloat() const { return atof(s.c_str()); }
  unsigned int length() const { return s.size(); }
  const char* c_str() const { return s.c_str(); }
};
inline String operator+(const char* a, const String& b) {
  String out(a);
  out.s += b.s;
  return out;
}

inline unsigned long millis() { static unsigned long now = 0; return now += 10000; }
inline void pinMode(int, int) {}
inline void analogWrite(int pin, int value) { printf("pin %d = %d\n", pin, value); }

struct SerialPort {
  void begin(int) {}
  void println(const char*) {}
  void println(int) {}
  void print(const char*) {}
} Serial;
struct Chip { uint64_t getEfuseMac() { return 7; } } ESP;
