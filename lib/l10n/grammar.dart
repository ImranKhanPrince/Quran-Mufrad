/// Text of the kinds of words and pieces, the ten families, the facts of the
/// Grammar section (`lib/core/grammar.dart`).
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class GrammarText {}

final class GrammarEn implements GrammarText {
  const GrammarEn();
}

final class GrammarBn implements GrammarText {
  const GrammarBn();
}
