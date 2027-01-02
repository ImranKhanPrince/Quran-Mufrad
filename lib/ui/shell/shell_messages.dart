import 'package:flutter/foundation.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import 'undo_bar.dart';

/// What the app has to say about the user's words wherever he is, in the
/// place of the undo bar (design spec 7.5): that something was wrong with them
/// at the start, that words he had twice are one now, or that the last changes
/// could not be saved. The whole message is in Settings.
class ShellMessages extends ChangeNotifier {
  ShellMessages({required this.notice, required this.saveFailed, required this.onDetails}) {
    notice.addListener(_onNotice);
    saveFailed.addListener(_onSaveFailed);
    _onNotice();
    _onSaveFailed();
  }

  final ValueListenable<RecoveryNotice?> notice;
  final ValueListenable<bool> saveFailed;

  /// Opens Settings.
  final VoidCallback onDetails;

  StandingMessage? _recovery;
  StandingMessage? _failure;

  /// The notice [_recovery] is about, and the last one the user has read.
  /// Another window can hand over a notice again that was read here.
  String? _noticeId;
  String? _readId;

  /// The one to show now, or null. Changes at risk come first.
  StandingMessage? get current => _failure ?? _recovery;

  void _onNotice() {
    final now = notice.value;
    if (now == null) {
      if (_recovery == null) return;
      _readId = _noticeId;
      _recovery = null;
    } else {
      // Where a file was moved to comes a little later and is no news here.
      final id = '${(now.from, now.keptAt, now.backupUnread, now.records, now.merged)}';
      if (id == _readId || (_recovery != null && id == _noticeId)) return;
      _noticeId = id;
      _recovery = _message(() => recoveryLine(now));
    }
    notifyListeners();
  }

  void _onSaveFailed() {
    if (saveFailed.value == (_failure != null)) return;
    _failure = saveFailed.value ? _message(() => l10n.settings.changesNotSaved) : null;
    notifyListeners();
  }

  StandingMessage _message(String Function() text) =>
      StandingMessage.live(text, action: () => l10n.common.details, onAction: onDetails);

  @override
  void dispose() {
    notice.removeListener(_onNotice);
    saveFailed.removeListener(_onSaveFailed);
    super.dispose();
  }
}

/// [notice] in one line. It only speaks of restored words if there are any.
String recoveryLine(RecoveryNotice notice) => switch (notice.from) {
  _ when notice.merged > 0 => l10n.settings.wordsMerged(notice.merged),
  DataCopy.previous || DataCopy.backup => l10n.settings.wordsRestored,
  DataCopy.primary || null when notice.backupUnread => l10n.settings.backupNotRead,
  DataCopy.primary when notice.records == 0 => l10n.settings.backupHasMore,
  DataCopy.primary => l10n.settings.someDamaged,
  null => l10n.settings.wordsNotRead,
};
