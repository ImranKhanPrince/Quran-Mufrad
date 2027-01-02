/// Text of the Dictionary and the list of all places of a word.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class DictionaryText {}

final class DictionaryEn implements DictionaryText {
  const DictionaryEn();
}

final class DictionaryBn implements DictionaryText {
  const DictionaryBn();
}
