/// Supported microcontroller boards. The enum name is the key used in JSON.
enum Board {
  esp32('ESP32'),
  arduinoUno('Arduino Uno');

  const Board(this.label);

  final String label;
}
