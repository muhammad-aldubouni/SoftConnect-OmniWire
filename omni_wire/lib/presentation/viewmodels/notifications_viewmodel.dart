import 'dart:async';

import 'package:flutter/foundation.dart';

enum NoticeType { success, error, info }

class Notice {
  Notice(this.id, this.type, this.message, {this.action, this.onAction});

  final int id;
  final NoticeType type;
  final String message;

  /// The label of the notice's button, if it has one.
  final String? action;
  final VoidCallback? onAction;

  /// Set while the card fades out.
  bool closing = false;
}

/// Messages shown at the top right. Errors stay until closed.
class NotificationsViewmodel extends ChangeNotifier {
  static const lifetime = Duration(seconds: 4);
  static const fade = Duration(milliseconds: 200);

  final List<Notice> notices = [];
  final Map<int, Timer> _timers = {};
  int _nextId = 0;

  void success(String message) => _show(NoticeType.success, message);
  void error(String message) => _show(NoticeType.error, message);
  void info(String message) => _show(NoticeType.info, message);

  /// Stays until closed or its button is pressed.
  void offer(String message, String action, VoidCallback onAction) =>
      _show(NoticeType.info, message, action: action, onAction: onAction);

  void _show(
    NoticeType type,
    String message, {
    String? action,
    VoidCallback? onAction,
  }) {
    // The same message again replaces the old one, and four is enough.
    notices
        .where((n) => n.type == type && n.message == message)
        .toList()
        .forEach(_remove);
    if (notices.length == 4) _remove(notices.first);

    final notice = Notice(
      _nextId++,
      type,
      message,
      action: action,
      onAction: onAction,
    );
    notices.add(notice);
    if (type != NoticeType.error && action == null) {
      _timers[notice.id] = Timer(lifetime, () => dismiss(notice));
    }
    notifyListeners();
  }

  void dismiss(Notice notice) {
    _timers.remove(notice.id)?.cancel();
    notice.closing = true;
    _timers[notice.id] = Timer(fade, () {
      _remove(notice);
      notifyListeners();
    });
    notifyListeners();
  }

  void _remove(Notice notice) {
    _timers.remove(notice.id)?.cancel();
    notices.remove(notice);
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    super.dispose();
  }
}
