/// Supported microcontroller boards. The enum name is the key used in JSON.
enum Board {
  esp32('ESP32', 'esp32:esp32:esp32'),
  arduinoUno('Arduino Uno', 'arduino:avr:uno');

  const Board(this.label, this.fqbn);

  final String label;

  /// What arduino-cli calls this board.
  final String fqbn;
}
