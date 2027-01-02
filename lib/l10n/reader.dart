/// Text of the reader, its bar and the list of surahs.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class ReaderText {}

final class ReaderEn implements ReaderText {
  const ReaderEn();
}

final class ReaderBn implements ReaderText {
  const ReaderBn();
}
