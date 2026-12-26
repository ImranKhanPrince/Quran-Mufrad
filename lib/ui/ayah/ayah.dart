/// The Arabic line engine: lays out and paints Quran text for the reader and
/// the flashcard (design spec 4.3, 7.1 and 7.6).
///
/// The three steps:
///
/// 1. [AyahMetrics] says how large everything is: `AyahMetrics.readerOf` or
///    `AyahMetrics.flashcardOf`.
/// 2. [AyahLayout] breaks one ayah into [AyahLine]s for a width. Heights and
///    word positions are known at once, before anything is built.
///    [AyahLayouts] keeps the layouts of many ayahs and makes them on demand.
/// 3. [AyahLineView] shows one line. [AyahBlock] shows a whole ayah.
///
/// The reader flattens a surah into rows and gives each line its own row:
///
/// ```dart
/// // When the width, the settings, the text size or the Arabic font change:
/// final layouts = AyahLayouts(
///   metrics: AyahMetrics.readerOf(context, settings),
///   width: columnWidth - 2 * gutter,       // the text column, gutter to gutter
///   script: AppScope.of(context).script,
/// );
///
/// // Row heights for itemExtentBuilder:
/// layouts.of(ayah).lines[i].height
///
/// // The row:
/// Padding(
///   padding: EdgeInsets.symmetric(horizontal: gutter),
///   child: AyahLineView(
///     layouts.of(ayah).lines[i],
///     selected: controller.word?.loc,
///     focused: keyboardWord,
///     hidesGloss: controller.hidesGlossOf,
///     onTap: openWord,
///     onLongPress: collectWord,
///   ),
/// )
/// ```
///
/// The flashcard:
///
/// ```dart
/// AyahBlock(
///   ayah: ayah,
///   metrics: AyahMetrics.flashcardOf(context, settings),
///   selected: loc,                           // the word being revised
///   maxLines: showWhole ? null : 3,
/// )
/// ```
library;

export 'ayah_block.dart';
export 'ayah_layout.dart';
export 'ayah_line_view.dart';
export 'ayah_metrics.dart';
