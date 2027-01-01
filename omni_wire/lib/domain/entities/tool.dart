enum Tool {
  flutter('Flutter', 'flutter'),
  go('Go', 'go'),
  arduinoCli('arduino-cli', 'arduino-cli');

  const Tool(this.label, this.folder);

  final String label;
  final String folder;
}

/// One download of a tool.
class ToolRelease {
  const ToolRelease(this.tool, this.version, this.url, this.sha256);

  final Tool tool;
  final String version;
  final Uri url;
  final String sha256;
}
