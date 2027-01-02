import 'package:flutter/widgets.dart';

import '../../core/core.dart' show ArabicFont, QuranText;
import '../../l10n/l10n.dart' show AppLanguage, appLanguage;

/// The type scale (design spec, section 3).
///
/// The styles carry no colour. Text is `t1` unless told otherwise:
///
/// ```dart
/// Text('Settings', style: AppType.title)
/// Text('4 of 15 words', style: AppType.meta.on(c.t3))
/// ```
///
/// Read them where the text is drawn and keep none in a `static final`: they
/// are not the same in Bangla. Its signs stand higher above the letters and
/// lower below them, so most lines are a little taller (by 1 to 5); there is no
/// italic, and no negative spacing, which would tear the line that joins the
/// letters. The heights given below are the English ones.
abstract final class AppType {
  static const String sans = 'Mufradat Sans';
  static const String serif = 'Mufradat Serif';

  /// For roots, letters, surah names and what the user types. The words of the
  /// Quran and of the dictionary bring their family with them, see [QuranText].
  static const String arabicFamily = 'Amiri Quran';

  /// Noto Sans Bengali and Noto Serif Bengali, for what [sans] and [serif] do
  /// not have. Their ascent and descent are set to those of the Latin fonts, so
  /// that a line with both is no taller than one of them.
  static const String banglaSans = 'Mufradat Bangla Sans';
  static const String banglaSerif = 'Mufradat Bangla Serif';

  /// For text the user typed in [serif], which may hold all three scripts.
  static const List<String> typedFallback = [banglaSerif, arabicFamily];

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static const TextStyle _sans = TextStyle(
    fontFamily: sans,
    fontFamilyFallback: [banglaSans],
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
    fontFeatures: _tabular,
  );

  static const TextStyle _serif = TextStyle(
    fontFamily: serif,
    fontFamilyFallback: [banglaSerif],
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  // ------------------------------------------------- serif: what the user reads

  /// Page titles, 28 / 36.
  static TextStyle get title => _title.now;
  static final _Both _title = _Both(
    _serif.copyWith(
      fontSize: 28,
      height: 36 / 28,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.28,
    ),
    line: 40,
  );

  /// Page title in the desktop filter pane, 24 / 30.
  static TextStyle get titlePane => _titlePane.now;
  static final _Both _titlePane = _Both(
    _title.latin.copyWith(fontSize: 24, height: 30 / 24, letterSpacing: -0.24),
    line: 34,
  );

  /// "9 words are ready", 27 / 34.
  static TextStyle get headline => _headline.now;
  static final _Both _headline = _Both(
    _serif.copyWith(fontSize: 27, height: 34 / 27, fontWeight: FontWeight.w500),
    line: 38,
  );

  /// Meaning note on the root page, 27 / 35.
  static TextStyle get rootNote => _rootNote.now;
  static final _Both _rootNote = _Both(_serif.copyWith(fontSize: 27, height: 35 / 27), line: 38);

  /// [rootNote] in a narrow column, 20 / 27.
  static TextStyle get rootNoteCompact => _rootNoteCompact.now;
  static final _Both _rootNoteCompact = _Both(
    _serif.copyWith(fontSize: 20, height: 27 / 20),
    line: 28,
  );

  /// Roman numerals on the root page, 32 / 38.
  static TextStyle get numeral => _numeral.now;
  static final _Both _numeral = _Both(_serif.copyWith(fontSize: 32, height: 38 / 32));

  /// [numeral] in a narrow column, 28 / 34.
  static TextStyle get numeralCompact => _numeralCompact.now;
  static final _Both _numeralCompact = _Both(_serif.copyWith(fontSize: 28, height: 34 / 28));

  /// "Other nouns" where a numeral would be. Same line as [numeral].
  static TextStyle get numeralWords => _numeralWords.now;
  static final _Both _numeralWords = _Both(_serif.copyWith(fontSize: 21, height: 38 / 21));

  /// Meaning on the flashcard, 26 / 32.
  static TextStyle get answer => _answer.now;
  static final _Both _answer = _Both(
    _serif.copyWith(fontSize: 26, height: 32 / 26, fontWeight: FontWeight.w500),
    line: 37,
  );

  /// Meaning in the word panel, 21 / 28.
  static TextStyle get meaning => _meaning.now;
  static final _Both _meaning = _Both(
    _serif.copyWith(fontSize: 21, height: 28 / 21, fontWeight: FontWeight.w500),
    line: 30,
  );

  /// Transliteration in the word panel, 19 / 26 italic.
  static final TextStyle translit = _serif.copyWith(
    fontSize: 19,
    height: 26 / 19,
    fontStyle: FontStyle.italic,
  );

  /// Transliteration on the flashcard, 20 / 26 italic.
  static final TextStyle translitCard = translit.copyWith(fontSize: 20, height: 26 / 20);

  /// [translitCard] on a phone, 18 / 24 italic.
  static final TextStyle translitCardCompact = translit.copyWith(fontSize: 18, height: 24 / 18);

  /// Library and root rows, dialog titles, empty states, 17 / 23.
  static TextStyle get rowTitle => _rowTitle.now;
  static final _Both _rowTitle = _Both(_serif.copyWith(fontSize: 17, height: 23 / 17), line: 24);

  /// Verse translation below a window width of 1000, 16 / 25.
  static TextStyle get translation => _translation.now;
  static final _Both _translation = _Both(_serif.copyWith(fontSize: 16, height: 25 / 16), line: 27);

  /// Verse translation from 1000 wide, and on larger flashcards, 17 / 26.
  static TextStyle get translationWide => _translationWide.now;
  static final _Both _translationWide = _Both(
    _serif.copyWith(fontSize: 17, height: 26 / 17),
    line: 29,
  );

  /// Verse translation on a phone flashcard, 15 / 22.
  static TextStyle get translationCardCompact => _translationCardCompact.now;
  static final _Both _translationCardCompact = _Both(
    _serif.copyWith(fontSize: 15, height: 22 / 15),
    line: 24,
  );

  /// Notes, 15 / 20.
  static TextStyle get note => _note.now;
  static final _Both _note = _Both(_serif.copyWith(fontSize: 15, height: 20 / 15), line: 22);

  /// Row labels (`t1`) and section labels (`t3`), 14.5 / 20 italic.
  static TextStyle get label => _label.now;
  static final _Both _label = _Both(
    _serif.copyWith(fontSize: 14.5, height: 20 / 14.5, fontStyle: FontStyle.italic),
    line: 21,
    upright: true,
  );

  // ------------------------------------------------- sans: what the user operates

  /// Surah name in the reader bar, 17 / 17.
  static TextStyle get bar => _bar.now;
  static final _Both _bar = _Both(
    _sans.copyWith(fontSize: 17, height: 1, fontWeight: FontWeight.w600),
    line: 23,
  );

  /// Quiet actions in bars ("End session", "Roots") and the undo bar, 14.5 / 20.
  static TextStyle get barAction => _barAction.now;
  static final _Both _barAction = _Both(
    _sans.copyWith(fontSize: 14.5, height: 20 / 14.5, fontWeight: FontWeight.w500),
  );

  /// Buttons, 15 / 15.
  static TextStyle get button => _button.now;
  static final _Both _button = _Both(
    _sans.copyWith(fontSize: 15, height: 1, fontWeight: FontWeight.w600),
  );

  /// Settings rows, grammar values, surah names, 15 / 20.
  static TextStyle get body => _body.now;
  static final _Both _body = _Both(
    _sans.copyWith(fontSize: 15, height: 20 / 15, fontWeight: FontWeight.w500),
    line: 21,
  );

  /// Text links, reader toggles, chips, flag toggles, 14 / 20.
  static TextStyle get action => _action.now;
  static final _Both _action = _Both(
    _sans.copyWith(fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w500),
  );

  /// Family explanation, empty notes, 14 / 19.
  static TextStyle get sys => _sys.now;
  static final _Both _sys = _Both(_sans.copyWith(fontSize: 14, height: 19 / 14), line: 20);

  /// Secondary lines and counts, 13.5 / 18.
  static TextStyle get meta => _meta.now;
  static final _Both _meta = _Both(_sans.copyWith(fontSize: 13.5, height: 18 / 13.5), line: 19);

  /// Word-by-word gloss and the smallest labels, 13 / 16.
  static TextStyle get gloss => _gloss.now;
  static final _Both _gloss = _Both(_sans.copyWith(fontSize: 13, height: 16 / 13), line: 18);

  /// Navigation labels, 13 / 16.
  static TextStyle get nav => _nav.now;
  static final _Both _nav = _Both(
    _sans.copyWith(fontSize: 13, height: 16 / 13, fontWeight: FontWeight.w500),
    line: 18,
  );

  // ---------------------------------------------------------------------- Arabic

  /// Height of an interface Arabic box, in em.
  static const double arabicHeight = 2.0;

  /// Distance from the top of an interface Arabic box to its baseline, in em.
  static const double arabicBaseline = 1.482;

  /// How much larger a font is set than the size that is asked for. The Madinah
  /// font is small for its size: at 1.12 its letters and words come out as
  /// large as those of Amiri Quran.
  static double arabicFactor(ArabicFont font) => font == ArabicFont.madinah ? 1.12 : 1;

  /// Interface Arabic (spec 3.2) in Amiri: roots, letters, surah names. For a
  /// [QuranText] use its `style`. Prefer the `ArabicText` widget, which also
  /// sets the direction and exempts the text from system scaling. Never clip
  /// the box: ink may pass its bottom by 0.15em.
  static TextStyle arabic(double size, [Color? color]) => TextStyle(
    fontFamily: arabicFamily,
    fontSize: size,
    height: arabicHeight,
    color: color,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.normal,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.proportional,
    fontFeatures: const [],
  );
}

/// A style in both languages.
class _Both {
  /// [line] is the height of a line in Bangla, in logical pixels; left out, it
  /// is that of [latin].
  _Both(this.latin, {double? line, bool upright = false})
    : bangla = latin.copyWith(
        height: line == null ? null : line / latin.fontSize!,
        letterSpacing: 0,
        fontStyle: upright ? FontStyle.normal : null,
      );

  final TextStyle latin;
  final TextStyle bangla;

  TextStyle get now => appLanguage.value == AppLanguage.bn ? bangla : latin;
}

/// How a [QuranText] is drawn as interface Arabic. The font comes from the text
/// itself.
///
/// ```dart
/// ArabicText.quran(text, size: 26)                      // by itself
/// Text.rich(                                            // several in a line
///   TextSpan(children: [for (final t in texts) t.span(26, c.t1), …]),
///   strutStyle: texts.first.strut(26),
///   textScaler: TextScaler.noScaling,
/// )
/// ```
extension QuranTextStyle on QuranText {
  /// [size] is the size on the Arabic scale (spec 3.2), the same for every
  /// font.
  TextStyle style(double size, [Color? color]) => AppType.arabic(
    size,
    color,
  ).copyWith(fontFamily: font.family, fontSize: size * AppType.arabicFactor(font));

  /// The text in its [style], for a rich text or a `TextPainter`. Screen
  /// readers get [spoken].
  TextSpan span(double size, [Color? color]) =>
      TextSpan(text: text, style: style(size, color), semanticsLabel: spoken);

  /// Gives a line of this font the box and the baseline of [AppType.arabic] at
  /// [size]. A line of Amiri has them by itself.
  StrutStyle? strut(double size) => font == ArabicFont.amiri
      ? null
      : StrutStyle(
          fontFamily: AppType.arabicFamily,
          fontSize: size,
          height: AppType.arabicHeight,
          leadingDistribution: TextLeadingDistribution.proportional,
          forceStrutHeight: true,
        );

  /// How wide the text is at [size].
  double width(double size) {
    final painter = TextPainter(
      text: span(size),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

/// Shorthands for the two things feature code changes about a text style.
extension AppTextStyle on TextStyle {
  /// This style in [color].
  TextStyle on(Color color) => copyWith(color: color);

  /// This style in another weight, e.g. `AppType.action.weight(600)`. The
  /// bundled fonts have 400, 500 and (sans only) 600.
  TextStyle weight(int value) => copyWith(fontWeight: FontWeight.values[value ~/ 100 - 1]);
}

/// Latin text follows the system text size up to this factor (spec 11).
const double maxTextScale = 1.3;

/// [value] grown by the user's text size. Use it for fixed heights that hold
/// Latin text, such as list rows and buttons.
double scaled(BuildContext context, double value) => MediaQuery.textScalerOf(context).scale(value);
