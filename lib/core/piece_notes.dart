/// What a harf or a pronoun means: the notes that the breakdown of a word shows
/// when the setting "Meanings of harf and pronouns" is on
/// (`Settings.pieceMeanings`).
///
/// The notes are the table of `assets/data/pieces.json`, made by
/// `tool/build_pieces.py` from `tool/pieces/*.tsv`, with both languages in it.
/// `QuranRepo` reads it beside the lexicon at the start
/// (`QuranRepo.load(pieceNotes: true)`), so that [pieceNote] answers at once.
/// If it cannot be read there are no notes.
///
/// How a piece finds its note:
/// 1. its row: the main piece of a word by its letters, tags and dictionary
///    word, any other piece by its letters, tags and how it is joined;
/// 2. a line of its place, if it has one, which has another wording, another
///    kind, or both; what it leaves out is the row's;
/// 3. for a pronoun, the wording and the kind of its role at the place
///    (subject, standing alone, after إِنَّ, object, after a harf, after a
///    place word, possessive);
/// 4. for the main piece of a whole-word particle or pronoun that has no row,
///    the row of its dictionary word, which lists all its senses.
library;

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import 'grammar.dart';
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
  final found = _notes?._find(word, index);
  return found == null ? null : _note(found);
}

/// The code of the kind of piece [index] of [word] in the table, such as `P`
/// (harf of jarr), `LAM` (لَمْ, which makes the verb lightest) or `PATT` (an
/// attached pronoun); null where [pieceNote] has no note. It is the same in
/// both languages, and [debugPieceNotes] does not change it.
String? pieceKindCode(Word word, int index) => _notes?._find(word, index)?.$1.code;

/// The note of a whole-word particle or pronoun as a dictionary word, with all
/// its senses: for the page of the word. Null for other words.
PieceNote? dictionaryPieceNote(Lemma lemma) {
  final found = _notes?._dictionary[lemma.id];
  return found == null ? null : _note(found);
}

/// The note in the language that is on.
PieceNote _note((_Kind, _Wording) found) {
  final (kind, wording) = found;
  final bn = appLanguage.value == AppLanguage.bn ? 1 : 0;
  return PieceNote(
    label: kind.label[bn],
    kind: kind.sentence[bn],
    term: kind.term,
    meaning: wording.isRemark ? '' : wording.text[bn],
    remark: wording.isRemark ? wording.text[bn] : '',
  );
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

/// The role by which a pronoun piece was worded, as the table names it
/// ("subject", "after-harf", …); null for a piece that is no pronoun of the
/// table.
@visibleForTesting
String? debugPieceRole(Word word, int index) {
  final notes = _notes;
  final row = notes?._rowOf(word, index);
  if (notes == null || row == null || row.roles.isEmpty) return null;
  final role = notes._roleOf(word, index, notes._kinds[row.kind].code);
  return _roleNames.entries.firstWhere((e) => e.value == role).key;
}

/// Whether the table of notes is in memory.
bool get hasPieceNotes => _notes != null;

/// Puts [table] in use, or takes the notes away where it is null. Only
/// `QuranRepo` calls this, once it has the dictionary words that [lemmaId]
/// finds by their key.
void installPieceTable(PieceTable? table, int? Function(String key) lemmaId) {
  _notes = table == null ? null : _Notes(table, lemmaId);
}

_Notes? _notes;

// ------------------------------------------------------------------ the table

/// pieces.json as it is read, before it is joined to the dictionary words.
/// Its shape is described in tool/build_pieces.py.
///
/// It holds plain lists only, so that it can be made on another isolate.
final class PieceTable {
  PieceTable._(
    this._kinds,
    this._wordings,
    this._rows,
    this._dictionary,
    this._placeHosts,
    this._places,
  );

  factory PieceTable.fromJson(Object? json) {
    final data = json as Map<String, dynamic>;
    final texts = (data['texts'] as List).cast<String>();
    final tags = (data['tags'] as List).cast<String>();
    final roles = (data['roles'] as List).cast<String>();
    final flat = (data['places'] as List).cast<int>();
    final places = List.filled(flat.length ~/ 4 * 3, 0);
    var packed = 0;
    for (var i = 0, o = 0; i < flat.length; i += 4, o += 3) {
      packed += flat[i];
      places[o] = _placeKey(packed, flat[i + 1]);
      places[o + 1] = flat[i + 2];
      places[o + 2] = flat[i + 3];
    }
    return PieceTable._(
      [
        for (final k in data['kinds'] as List)
          _Kind(
            (k as List)[0] as String,
            [texts[k[1] as int], texts[k[2] as int]],
            [texts[k[3] as int], texts[k[4] as int]],
            texts[k[5] as int],
          ),
      ],
      [
        for (final w in data['wordings'] as List)
          _Wording((w as List)[0] == 1, [texts[w[1] as int], texts[w[2] as int]]),
      ],
      [
        for (final r in data['rows'] as List)
          _Row(
            (r as List)[0] as String,
            tags[r[1] as int],
            r[2] as String,
            r[3] as int,
            r[4] as int,
            r[5] as int,
            r.length > 6
                ? [
                    for (var i = 0; i < (r[6] as List).length; i += 3)
                      (_roleNames[roles[r[6][i] as int]]!, r[6][i + 1] as int, r[6][i + 2] as int),
                  ]
                : const [],
          ),
      ],
      [
        for (final d in data['dictionary'] as List)
          ((d as List)[0] as String, d[1] as int, d[2] as int),
      ],
      (data['placeHosts'] as List).cast<String>(),
      places,
    );
  }

  final List<_Kind> _kinds;
  final List<_Wording> _wordings;
  final List<_Row> _rows;
  final List<(String lemmaKey, int kind, int wording)> _dictionary;
  final List<String> _placeHosts;

  /// Three numbers a place: its key ([_placeKey]), its wording and its kind,
  /// each -1 for the row's.
  final List<int> _places;

  /// How many rows, dictionary rows and place lines it has.
  ({int rows, int dictionary, int places}) get size =>
      (rows: _rows.length, dictionary: _dictionary.length, places: _places.length ~/ 3);
}

int _placeKey(int packed, int piece) => packed * 64 + piece;

/// The role of a pronoun at its place, which chooses its wording: "they" as
/// the subject, "them" as the object, "their" after a noun, and in Bangla
/// "তাদের" after a harf of jarr.
enum _Role { subject, alone, afterInna, object, afterHarf, placeNoun, possessive }

/// The names the table uses.
const _roleNames = {
  'subject': _Role.subject,
  'alone': _Role.alone,
  'after-inna': _Role.afterInna,
  'object': _Role.object,
  'after-harf': _Role.afterHarf,
  'place-noun': _Role.placeNoun,
  'possessive': _Role.possessive,
};

/// The texts of one kind, English first.
final class _Kind {
  const _Kind(this.code, this.label, this.sentence, this.term);

  final String code;
  final List<String> label;
  final List<String> sentence;
  final String term;
}

/// A meaning or a remark, English first.
final class _Wording {
  const _Wording(this.isRemark, this.text);

  final bool isRemark;
  final List<String> text;
}

final class _Row {
  const _Row(
    this.form,
    this.tags,
    this.lemmaKey,
    this.attachment,
    this.kind,
    this.wording,
    this.roles,
  );

  final String form;
  final String tags;

  /// The dictionary word of a main piece, or empty.
  final String lemmaKey;

  /// 0 joined before, 1 joined after, 2 the whole word, 3 the stem of a word
  /// with pieces joined to it.
  final int attachment;
  final int kind;
  final int wording;

  /// For a pronoun: the wording and the kind of each role it has.
  final List<(_Role, int wording, int kind)> roles;
}

/// The table joined to the dictionary words, ready to be asked.
final class _Notes {
  _Notes(PieceTable table, int? Function(String key) lemmaId)
    : _kinds = table._kinds,
      _wordings = table._wordings {
    for (final row in table._rows) {
      final lemma = row.lemmaKey.isEmpty ? -1 : lemmaId(row.lemmaKey);
      if (lemma == null) continue; // a dictionary word the data has no more
      _rows[_rowKey(row.form, row.tags, lemma, row.attachment)] = row;
    }
    for (final (key, kind, wording) in table._dictionary) {
      final lemma = lemmaId(key);
      if (lemma != null) _dictionary[lemma] = (_kinds[kind], _wordings[wording]);
    }
    for (final key in table._placeHosts) {
      if (lemmaId(key) case final id?) _placeHosts.add(id);
    }
    final places = table._places;
    for (var i = 0; i < places.length; i += 3) {
      _places[places[i]] = (places[i + 1], places[i + 2]);
    }
  }

  final List<_Kind> _kinds;
  final List<_Wording> _wordings;
  final Map<String, _Row> _rows = {};
  final Map<int, (_Kind, _Wording)> _dictionary = {};
  final Set<int> _placeHosts = {};
  final Map<int, (int wording, int kind)> _places = {};

  static String _rowKey(String form, String tags, int lemma, int attachment) =>
      '$attachment $lemma $tags $form';

  /// The row of piece [index] of [word]: the main piece is found by its
  /// dictionary word as well.
  _Row? _rowOf(Word word, int index) {
    if (index < 0 || index >= word.segments.length) return null;
    final segment = word.segments[index];
    final tags = segment.tags;
    final attachment = tags.isPrefix
        ? 0
        : tags.isSuffix
        ? 1
        : word.segments.length == 1
        ? 2
        : 3;
    final lemma = index == word.mainSegment ? word.lemmaId : -1;
    return _rows[_rowKey(segment.form, tags.toString(), lemma, attachment)];
  }

  (_Kind, _Wording)? _find(Word word, int index) {
    final row = _rowOf(word, index);
    if (row == null) {
      return index == word.mainSegment ? _dictionary[word.lemmaId] : null;
    }

    var kind = _kinds[row.kind];
    var wording = _wordings[row.wording];
    if (row.roles.isNotEmpty) {
      final role = _roleOf(word, index, kind.code);
      final (_, w, k) = row.roles.firstWhere(
        (r) => r.$1 == role,
        orElse: () => row.roles.length == 1 ? row.roles.single : (role, row.wording, row.kind),
      );
      wording = _wordings[w];
      kind = _kinds[k];
    }
    if (_places[_placeKey(word.loc.packed, index)] case (final w, final k)) {
      if (w >= 0) wording = _wordings[w];
      if (k >= 0) kind = _kinds[k];
    }
    return (kind, wording);
  }

  /// The role of the pronoun piece [index] of [word], as pieces-meanings.md,
  /// section 5, tells it.
  _Role _roleOf(Word word, int index, String code) {
    if (code.startsWith('PIYYA')) return _Role.object; // إِيَّا is always done to
    final segments = word.segments;
    final tags = segments[index].tags;
    if (!tags.isSuffix) {
      final before = index > 0 ? segments[index - 1].tags : null;
      return before != null && _isJarr(before) ? _Role.afterHarf : _Role.alone;
    }
    // What it hangs on: the nearest earlier piece that is not a suffix, as in
    // segmentLabelParts.
    var host = index - 1;
    while (host > 0 && segments[host].tags.isSuffix) {
      host--;
    }
    if (host < 0) return _Role.alone;
    final hostTags = segments[host].tags;
    if (hostTags.pos == 'V') {
      // segmentLabelParts alone knows the subject endings; it says so in the
      // language that is on, as l10n does at the same moment.
      return segmentLabelParts(word, index).first == l10n.grammar.subjectPronoun
          ? _Role.subject
          : _Role.object;
    }
    if (hostTags.pos == 'P') return _isJarr(hostTags) ? _Role.afterHarf : _Role.afterInna;
    if (host == word.mainSegment && _placeHosts.contains(word.lemmaId) ||
        hostTags.has('LOC') ||
        hostTags.has('NV')) {
      return _Role.placeNoun;
    }
    return _Role.possessive;
  }

  static bool _isJarr(TagSet tags) =>
      tags.pos == 'P' && tags.tags.length > 1 && tags.tags[1] == 'P';
}
