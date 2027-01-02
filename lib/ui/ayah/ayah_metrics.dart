import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart' show ArabicFont, Settings;
import '../../l10n/l10n.dart' show AppLanguage;
import '../shell/app_scope.dart';
import '../shell/breakpoints.dart';
import '../theme/theme.dart';
import '../widgets/mark_painter.dart';

/// What the lines are for.
enum AyahMode {
  /// Words in `t1` with their marks, and glosses when asked for.
  reader,

  /// The word being revised in `t1` on `sunken2`, all others in `t2`. No
  /// marks and no glosses.
  flashcard,
}

/// Every measure of a line of Quran text (design spec 4.3, 7.1, 7.6).
///
/// They are the same for every font: fonts are set so that their letters come
/// out equally large ([AppType.arabicFactor]), and the additions for high and
/// deep signs come from the script (`QuranScript.isHigh`, `isDeep`), which has
/// none for Madinah.
///
/// Compares by value, so it can be a cache key: a layout stays valid as long
/// as its metrics, its width and its script are equal.
@immutable
class AyahMetrics {
  /// Reader lines at Arabic size [q].
  ///
  /// [gap] is the space between two word cells without glosses: 4 phone, 5
  /// medium, 6 expanded. [glossScale] is how much the system text size
  /// enlarges the glosses, [language] the one they are in. Screens use
  /// [AyahMetrics.readerOf].
  const AyahMetrics.reader({
    required this.q,
    required this.gap,
    this.showGloss = false,
    this.glossScale = 1,
    this.language = AppLanguage.en,
  }) : mode = AyahMode.reader,
       centred = false;

  /// Flashcard lines at Arabic size [q]. [centred] centres each line instead
  /// of starting at the right edge. Screens use [AyahMetrics.flashcardOf].
  const AyahMetrics.flashcard({required this.q, required this.gap, this.centred = false})
    : mode = AyahMode.flashcard,
      showGloss = false,
      glossScale = 1,
      language = AppLanguage.en;

  /// The reader's measures for this window, the user's Arabic size and the
  /// system text size. The glosses are measured in the language the Quran data
  /// is in, which follows a change of the setting a moment later.
  factory AyahMetrics.readerOf(BuildContext context, Settings settings) {
    final window = WindowClass.of(context);
    final (size, gap) = switch (window) {
      WindowClass.compact => (30.0, 4.0),
      WindowClass.expanded => (34.0, 6.0),
      _ => (32.0, 5.0),
    };
    return AyahMetrics.reader(
      q: size * settings.arabicScale,
      gap: gap,
      showGloss: settings.showGloss,
      glossScale: MediaQuery.textScalerOf(context).scale(_glossSize) / _glossSize,
      language: AppScope.of(context).repo.language.value,
    );
  }

  /// The flashcard's measures: 28 at the right edge on a phone, 36 centred on
  /// anything larger, times the user's Arabic size and never above 40.
  factory AyahMetrics.flashcardOf(BuildContext context, Settings settings) {
    final phone = WindowClass.of(context).isCompact;
    return AyahMetrics.flashcard(
      q: math.min(40, (phone ? 28 : 36) * settings.arabicScale),
      gap: phone ? 3 : 6,
      centred: !phone,
    );
  }

  static const double _glossSize = 13;

  /// Space inside a cell on each side of the word.
  static const double cellPadding = 4;

  /// How far cells reach past the text column on each side, so that the ink
  /// of the first word, and not its padding, ends on the gutter.
  static const double hang = cellPadding;

  final AyahMode mode;

  /// The Arabic size, as the size of Amiri Quran.
  final double q;

  /// Space between the last word and the ayah mark, and between words
  /// without glosses.
  final double gap;
  final bool showGloss;
  final double glossScale;

  /// The language of the glosses. Always English on a flashcard, which has none.
  final AppLanguage language;
  final bool centred;

  bool get isFlashcard => mode == AyahMode.flashcard;

  /// Space between two word cells.
  double get wordGap => showGloss ? gap + 4 : gap;

  /// The narrowest a word counts as: the width of a mark. Flashcard lines
  /// have no marks, so there it is less.
  double get minWordWidth => isFlashcard ? 36 : MarkSize.sm.width;

  bool get _isBangla => language == AppLanguage.bn;

  /// The widest a gloss may be, the height of one of its lines, and how many it
  /// may have; what is longer is cut.
  ///
  /// Bangla glosses are longer: at the English measures 1,225 of the 77,429 words
  /// would be cut (in English it is 404), and a line needs 18 for the signs
  /// above and below the letters. With a little more width and up to four lines
  /// (three or four at 0.8% of the words) two are cut. A word of a gloss that is
  /// wider than this is not broken: its gloss is as wide as that word.
  double get glossMaxWidth => (_isBangla ? 100 : 92) * glossScale;
  double get glossLineHeight => _glossLine * glossScale;
  int get glossMaxLines => _isBangla ? 4 : 2;
  bool get breaksGlossWords => !_isBangla;
  double get _glossLine => _isBangla ? 18 : 16;

  /// Takes its height from [language], not from the one the app is in, so that
  /// what is measured with it can be kept.
  TextStyle get glossStyle => AppType.gloss.copyWith(height: _glossLine / _glossSize);

  /// From the top of a line to its baseline. [pause] is for a line with a word
  /// for which `QuranScript.isHigh` is true: a pause sign in Amiri Quran.
  double baseline({required bool pause}) => (pause ? 1.80 : 1.55) * q;

  /// From the baseline to the top edge of the mark. [deep] is for the words
  /// for which `QuranScript.isDeep` is true.
  double markTop({required bool deep}) => (deep ? 1.12 : 0.80) * q;

  /// From the baseline to the top of the gloss.
  double glossTop({required bool deep}) => markTop(deep: deep) + MarkSize.sm.height + 3;

  /// The height of a line, in whole pixels: 84, 89 and 95 for a plain reader
  /// line at 30, 32 and 34.
  ///
  /// [pause] and [deep] say whether any word of the line has a high pause sign
  /// or is a deep word, [glossLines] how many lines its longest gloss takes.
  double lineHeight({required bool pause, required bool deep, int glossLines = 1}) {
    final double below;
    if (isFlashcard) {
      below = (deep ? 1.15 : 0.91) * q;
    } else if (showGloss) {
      below = glossTop(deep: deep) + glossLineHeight * glossLines + 8;
    } else {
      below = markTop(deep: deep) + MarkSize.sm.height + 0.32 * q;
    }
    return (baseline(pause: pause) + below).roundToDouble();
  }

  /// From the baseline up to the top of a word's highlight.
  double highlightAbove({required bool pause}) => (pause ? 1.90 : 1.45) * q;

  /// From the baseline down to the bottom of a word's highlight.
  double highlightBelow({required bool deep, int glossLines = 1}) {
    if (isFlashcard) return (deep ? 1.00 : 0.76) * q;
    if (showGloss) return glossTop(deep: deep) + glossLineHeight * glossLines + 4;
    return markTop(deep: deep) + MarkSize.sm.height + 6;
  }

  /// Quran text without a line height: it is placed by its baseline.
  TextStyle arabicStyle(ArabicFont font) => TextStyle(
    fontFamily: font.family,
    fontSize: q * AppType.arabicFactor(font),
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  @override
  bool operator ==(Object other) =>
      other is AyahMetrics &&
      other.mode == mode &&
      other.q == q &&
      other.gap == gap &&
      other.showGloss == showGloss &&
      other.glossScale == glossScale &&
      other.language == language &&
      other.centred == centred;

  @override
  int get hashCode => Object.hash(mode, q, gap, showGloss, glossScale, language, centred);

  @override
  String toString() =>
      'AyahMetrics(${mode.name}, q $q, gap $gap'
      '${showGloss ? ', ${language.name} gloss ×$glossScale' : ''}${centred ? ', centred' : ''})';
}
