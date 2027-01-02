/// Text of the flashcard: its front, its answers and the grading.
///
/// How to add one: docs/design/l10n.md.
library;

abstract interface class CardText {}

final class CardEn implements CardText {
  const CardEn();
}

final class CardBn implements CardText {
  const CardBn();
}
