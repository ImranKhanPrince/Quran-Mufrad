/// Text of backup, export and import, and what is told after a damaged save.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class BackupText {}

final class BackupEn implements BackupText {
  const BackupEn();
}

final class BackupBn implements BackupText {
  const BackupBn();
}
