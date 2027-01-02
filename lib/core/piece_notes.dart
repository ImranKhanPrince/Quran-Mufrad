/// What a harf or a pronoun means: the notes that the breakdown of a word shows
/// when the setting "Meanings of harf and pronouns" is on
/// (`Settings.pieceMeanings`).
library;

import 'package:flutter/foundation.dart';

import 'models.dart';

/// What the app says about one piece of a word that is a harf or a pronoun,
/// in the language that is on.
@immutable
class PieceNote {
  const PieceNote({
    required this.label,
    required this.kind,
    this.term = '',
    this.meaning = '',
    this.remark = '',
  });

  /// The short name of the piece, shown in place of the plain label:
  /// "harf of jarr", "pronoun · object".
  final String label;

  /// One sentence about what this kind of piece does: "A harf of jarr puts
  /// the noun after it in jarr."
  final String kind;

  /// The Arabic term, or empty: "حرف جر".
  final String term;

  /// What the piece means at this place, shown in brackets: "with", "them".
  /// Empty if it has no meaning of its own; then [remark] says why.
  final String meaning;

  /// Shown in place of a meaning, without brackets: "only for stress".
  final String remark;

  @override
  bool operator ==(Object other) =>
      other is PieceNote &&
      other.label == label &&
      other.kind == kind &&
      other.term == term &&
      other.meaning == meaning &&
      other.remark == remark;

  @override
  int get hashCode => Object.hash(label, kind, term, meaning, remark);

  @override
  String toString() => 'PieceNote($label, $meaning$remark)';
}

/// The note for piece [index] of [word] (an index into `word.segments`), or
/// null if that piece is neither a harf nor a pronoun, or the notes are not
/// there.
PieceNote? pieceNote(Word word, int index) {
  final fake = debugPieceNotes;
  if (fake != null) return fake(word, index);
  return null;
}

/// A test puts its own notes here, and null again when it is done:
///
/// ```dart
/// debugPieceNotes = (word, index) => index == 0
///     ? const PieceNote(label: 'harf of jarr', kind: '…', meaning: 'with')
///     : null;
/// addTearDown(() => debugPieceNotes = null);
/// ```
@visibleForTesting
PieceNote? Function(Word word, int index)? debugPieceNotes;
