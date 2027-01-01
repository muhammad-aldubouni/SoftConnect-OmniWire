import 'package:omni_wire/domain/entities/wifi_family.dart';

class WifiFamilyModel {
  static WifiFamily fromJson(String name, Map<String, dynamic> json) {
    List<String> lines(String key) =>
        List<String>.from(json[key] as List? ?? const []);
    return WifiFamily(
      name: name,
      label: json['label'] as String,
      includes: lines('includes'),
      secureClient: lines('secure_client'),
      plainClient: lines('plain_client'),
      start: lines('start'),
      secureSetup: lines('secure_setup'),
      boardId: json['board_id'] as String,
      beforeConnect: lines('before_connect'),
    );
  }

  static Map<String, dynamic> toJson(WifiFamily family) => {
    'label': family.label,
    'includes': family.includes,
    'secure_client': family.secureClient,
    'plain_client': family.plainClient,
    'start': family.start,
    'secure_setup': family.secureSetup,
    'board_id': family.boardId,
    'before_connect': family.beforeConnect,
  };
}
