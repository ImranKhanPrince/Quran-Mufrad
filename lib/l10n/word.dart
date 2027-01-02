/// Text of the word panel (`lib/features/word`).
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class WordText {}

final class WordEn implements WordText {
  const WordEn();
}

final class WordBn implements WordText {
  const WordBn();
}
