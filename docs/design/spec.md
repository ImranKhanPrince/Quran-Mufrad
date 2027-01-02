# Quiet Focus: final design spec

For the Flutter engineers. Sizes are logical px (dp). Where a mockup and this file disagree, this file wins. Mockups: `*.png` here (13 main screens) and `extras/*.png` (29 more states and dark screens). CSS source of every number: `style.css`.

`q` means the reader's Arabic font size. `em` values are multiples of the font size of the text concerned.

## 1. Principles

1. **Arabic first.** The Quran text is the largest and darkest thing on screen.
2. **Three hues, one job each.** Orange is root, violet is family, green is meaning. Nothing else is coloured, except `danger` in destructive confirmations. Buttons are the logo's green (its cream in the dark) and the thin lines that say where you are its gold (section 2); neither ever says anything about a word. Text is ink on paper.
3. **Lines, not boxes.** Hairlines and space separate things. No cards. A filled shape means "selected", "hidden answer", "field" or "button".
4. **One order everywhere: root, family, meaning, left to right.** Under words, in the panel, in grading, in filters. It is never mirrored, even inside RTL text.
5. **Guess first.** Nothing on screen may give away an answer that is still hidden (section 8).
6. **No pressure.** No streaks, no daily goal, no overdue wording, no counts in the navigation. The number of words ready appears only on the Revise start screen; Statistics shows no waiting words and no streak, only what the user has done and knows.

## 2. Colour tokens

Put these in one `ThemeExtension<AppColors>`; do not use `ColorScheme.fromSeed`.

| Token | Light | Dark | Use |
|---|---|---|---|
| `bg` | `#FAF7F0` | `#0B1912` | app background, navigation, reader |
| `surface` | `#FFFEFB` | `#112119` | word panel, sheet, selected segment (light) |
| `sunken` | `#F2EDE3` | `#1B2D23` | fields, veils, "Collected" button, selected list row, current form |
| `sunken2` | `#E8E1D3` | `#283D31` | selected word, flashcard target, selected segment (dark) |
| `divider` | `#E6E0D4` | `#1E3027` | 1px lines between items and panes |
| `border` | `#CCC5B6` | `#3A5246` | outlined buttons, chips, sheet top line, grabber, line between family groups, the parts of the step line still ahead, the base line of the Statistics bars |
| `outline` | `#8C8677` | `#718A7B` | "Not yet" toggles and grade buttons, switch off, link underline |
| `t1` | `#1F1B15` | `#F0EADD` | Quran text, primary text |
| `t2` | `#544E43` | `#BDB5A5` | translation, notes, glosses, uncollected lemmas; the bars, known squares and stage lines of Statistics |
| `t3` | `#6B6558` | `#9F9788` | labels, counts, ayah marks, inactive navigation |
| `mark` | `#7A7365` | `#969080` | not-yet dashes and the remembered line only |
| `accent` | `#0C3B26` | `#F8E8C3` | primary button, selected chip, switch on, slider, undo bar |
| `onAccent` | `#F8E8C3` | `#0A2A1B` | text on `accent` |
| `gold` | `#92741F` | `#EBC97C` | mark of the chosen tab, toggle and letter, progress line, the steps reached on the step line (7.7), today's line under the Statistics bars, focus ring. Lines and rings only |
| `root` | `#BF5B0B` | `#E59A5B` | root bars |
| `family` | `#5D58C9` | `#A7A3F2` | family bars |
| `meaning` | `#0E8468` | `#4CC2A0` | meaning bars |
| `rootText` | `#8F4106` | `#EDAA72` | text and check on `rootTint` |
| `familyText` | `#4A45B5` | `#B9B6F5` | text and check on `familyTint` |
| `meaningText` | `#0A6450` | `#62CDAE` | text and check on `meaningTint` |
| `rootTint` | `#F8E8D8` | `#3A2919` | root toggle or grade button, on |
| `familyTint` | `#E9E8F8` | `#2B2948` | family toggle or grade button, on |
| `meaningTint` | `#D9EEE6` | `#12443C` | meaning toggle or grade button, on |
| `danger` | `#A8362A` | `#E5786B` | text of a destructive confirm button only |

The colours of the logo (`logo-source.png`), and why each is where it is:

- **Light paper and ink** stay: the logo's cream sits with them, and reading is what the app is for.
- **`accent`, light:** the deep green of the logo's tile, so the app and its icon belong together. It is darker and less blue than `meaning` (2.7 to 1 between them), so a button is not read as a mark.
- **`accent`, dark:** the logo's cream, as its word and book stand on the tile. Gold there would sit too near the orange of `root`.
- **`onAccent`:** the logo's cream on its green, and in the dark a green of the tile on cream.
- **`gold`:** the logo's arch and star, for small things that are not text. It is too light for text on paper, so the light theme takes a deeper one that still shows at 3 to 1. It is near `root` for someone who does not tell red from green, so it is only ever a thin line or a ring, never a short bar under a word.
- **Dark grounds:** a very dark green that echoes the tile, in place of the near black. Text stays cream.
- **`meaningTint`, dark:** bluer and lighter than before, because the old one was the colour of the new ground.
- **The three marks** and the tints of root and family are as they were.

Measured contrast, lowest case of both themes: `t1` 12.1, `t2` 7.0, `t3` 4.9 on `bg`, `surface` and `sunken`; `onAccent` on `accent` 10.4; flag text on its tint 5.6; flag bars 3.4, `mark` 3.6 and `gold` 3.4 (all on `sunken2`); `outline` 3.1 on `bg`, `surface` and `sunken`. `border` and `divider` are lines and stay below 3 (`border` 1.6 on the light `bg`): what has such an edge is known by its label. Never set text in `t3` on `sunken2`, and never set words in `root`, `family`, `meaning` or `gold`.

The mockups and `style.css` show the colours and the name from before the logo. Where they differ, this table wins.

System bars: transparent, icon brightness by theme.

## 3. Fonts

All files are in `fonts/` with their licences. Copy them to the app's `assets/fonts/`.

| File | Family, weight | Use |
|---|---|---|
| `UthmanicHafs_V22.ttf` | `KFGQPC Hafs` 400 | "Madinah", the default: words of the Quran and of the dictionary (3.2) |
| `AmiriQuran-Regular.ttf` | `Amiri Quran` 400 | roots, letters, surah names, search and notes always; all Arabic when "Amiri" is chosen |
| `MufradatSans-Regular.ttf`, `-Medium`, `-SemiBold` | `Mufradat Sans` 400, 500, 600 | everything the user operates: buttons, labels, counts, glosses |
| `MufradatSerif-Regular.ttf`, `-Medium` | `Mufradat Serif` 400, 500 | everything the user reads: translation, meanings, notes, titles |
| `MufradatSerif-Italic.ttf` | `Mufradat Serif` 400 italic | row and section labels, transliteration |
| `KFGQPC-Hafs.txt`, `OFL-AmiriQuran.txt`, `OFL-SourceSans3.txt`, `OFL-SourceSerif4.txt` | | show under Settings, "Text, fonts and licences" |

- Mufradat Sans and Mufradat Serif are Source Sans 3 and Source Serif 4, cut to static weights and to the characters the app needs (about 680 KB in all). They are renamed because the Source Sans licence reserves the name "Source". Every Latin character in the app's data was checked and is present, including ā ī ū ḍ ḥ ṣ ṭ ẓ ʿ. `fonts/source/` holds the originals; do not bundle it.
- Static files, so `FontWeight.w500` works directly. No `FontVariation` needed.
- **The Madinah font** is the KFGQPC Uthmanic Script HAFS font of the King Fahd Complex, version 22. Its licence allows use and passing on, but no change: the file goes into the app byte for byte, never cut down or renamed. It is a plain asset, not listed under `fonts:`, because everything listed there loads at every start, also for a user of Amiri. `QuranRepo.script` loads it with `FontLoader`.
- Turn on tabular figures for interface numbers: `fontFeatures: [FontFeature.tabularFigures()]`. Not in translations.

```yaml
fonts:
  - family: Amiri Quran
    fonts: [{asset: assets/fonts/AmiriQuran-Regular.ttf}]
  - family: Mufradat Sans
    fonts:
      - {asset: assets/fonts/MufradatSans-Regular.ttf, weight: 400}
      - {asset: assets/fonts/MufradatSans-Medium.ttf, weight: 500}
      - {asset: assets/fonts/MufradatSans-SemiBold.ttf, weight: 600}
  - family: Mufradat Serif
    fonts:
      - {asset: assets/fonts/MufradatSerif-Regular.ttf, weight: 400}
      - {asset: assets/fonts/MufradatSerif-Medium.ttf, weight: 500}
      - {asset: assets/fonts/MufradatSerif-Italic.ttf, weight: 400, style: italic}
```

### 3.1 Latin type scale

Nothing is smaller than 13. No upper-case labels. Letter spacing 0 except `title`.

| Token | Font | Size / line | Weight | Use |
|---|---|---|---|---|
| `title` | Serif | 28 / 36, -0.28 | 500 | page titles (24 / 30 in the desktop filter pane) |
| `headline` | Serif | 27 / 34 | 500 | "9 words are ready", "9 words revised" |
| `rootNote` | Serif | 27 / 35; phone 20 / 27 | 400 | meaning note on the root page |
| `numeral` | Serif | 32 / 38; phone 28 / 34 | 400 | I, IV, VIII on the root page ("Other nouns" and "Outside the ten families" at 21) |
| `answer` | Serif | 26 / 32 | 500 | meaning on the flashcard |
| `meaning` | Serif | 21 / 28 | 500 | meaning in the word panel |
| `translit` | Serif italic | 19 / 26 (flashcard: 18 / 24 phone, 20 / 26 larger) | 400 | transliteration |
| `rowTitle` | Serif | 17 / 23 | 400 | library and root rows |
| `translation` | Serif | 16 / 25; 17 / 26 from 1000 wide. Flashcard phone 15 / 22 | 400 | verse translation |
| `note` | Serif | 15 / 20 | 400 | notes |
| `label` | Serif italic | 14.5 / 20 | 400 | Root, Family, Meaning (`t1`); section labels (`t3`) |
| `bar` | Sans | 17 / 17 | 600 | surah name |
| `button` | Sans | 15 / 15 | 600 | buttons |
| `body` | Sans | 15 / 20 | 500 | settings rows, grammar values, surah names |
| `action` | Sans | 14 / 20 | 500 | text links, reader toggles, chips, flag toggles (600 when on) |
| `sys` | Sans | 14 / 19 | 400 | family explanation, empty notes |
| `meta` | Sans | 13.5 / 18 | 400 | secondary lines, counts |
| `gloss` | Sans | 13 / 16 | 400 | word-by-word gloss |
| `nav` | Sans | 13 / 16 | 500, active 600 | navigation |

### 3.2 Arabic type scale

Never add letter spacing, bold or a colour other than `t1`, `t2`, `t3`.

| Use | Size |
|---|---|
| Reader `q` at 100% | 30 phone, 32 medium, 34 expanded, times `Settings.arabicScale` (0.8 to 1.6) |
| Flashcard ayah | 28 phone, 36 larger, times `arabicScale`, capped at 40 |
| Root page letters | 60 phone, 92 larger |
| Word panel heading | 36 phone, 44 larger |
| Flashcard word | 32 phone, 48 larger |
| Lemma in panel 32, waiting words on Revise start 29, lemma in library and root list rows 26, lemma on root page 24 | |
| Root letters in panel and segments 25, forms and patterns 22 to 23, surah names 21 | |
| Root letters in a library meta line | 17, the smallest allowed; unvowelled letters only |
| Line of Arabic around a place (16.3) 26, matched word beside its root in dictionary results 22 (`t2`) | |
| Arabic in the undo bar | 17 |

Root letters are shown with a space between them ("أ م ن"). Store them joined.

**Two fonts, two texts.** `Settings.arabicFont` is "Madinah" (the default, also when nothing or something unknown is saved) or "Amiri". The two fonts write the same words with different code points, and each draws the text of the other wrongly: U+0652 is the sukun in Amiri Quran and the circle over a silent letter in Madinah. So a word and its font always come together, as a `QuranText` from the `QuranScript` in `AppScope`.

| Follows the chosen font | How |
|---|---|
| Ayahs, basmala, ayah number | the font's own text: `Word.text` for Amiri, `madinah.json` for Madinah |
| A word of the Quran quoted alone | the same without the signs of the ayah around it (7.4) |
| Dictionary words, word pieces, forms, family patterns | `Lemma.text` and the like; for Madinah respelled by rule when drawn |

Madinah draws a ya at the end of a word without dots, as the printed mushaf does. In the Quran the kasra before it says that it is a long i. Some dictionary words of the corpus lack that sign (مُتَّقي, كَي) and would look in Madinah as if they ended in a long a. When such a word is spelled for Madinah it gets the sign: the kasra before the ya, or the sukun on a ya after a fatha. The saved spelling is unchanged, and so is Amiri, which shows the dots.

A dagger alif gets the fatha it stands on when a dictionary word or a piece of the Breakdown is spelled for Madinah (رَحْمٰن), but never on a ya or a waw that is only its seat: ٱلصَّلَوٰةَ is read ṣalāta, and a fatha on the waw would make it the plural. In the plural (صَلَوَٰت) the waw is spoken and the corpus gives it its fatha.

**Open tanween in Amiri.** The Uthmani text writes open tanween (هُدًۭى) as tanween and a small meem, U+064B U+06ED, U+064C U+06ED and U+064D U+06E2, and Amiri Quran draws the meem. In a printed mushaf a small meem there means that the tanween is read as m before a ba, so the text drawn has U+08F0, U+08F1 and U+08F2 instead, at 6,643 places, the same ones as in Madinah. The other three pairs (سَمِيعٌۢ بَصِيرٌ, 339 places) are the real sign and keep their meem. `Word.text`, what a screen reader says (`QuranText.spoken`) and everything saved stay as they are.

Roots, single letters, the letter strip, surah names, the search field and what the user types are always Amiri. Search uses `Word.text` and `Lemma.text`, and everything saved `Lemma.key`, whatever the font.

The sizes above hold for both fonts. Madinah is small for its size, so it is set **1.12 times** as large; then its letters and words are as large as those of Amiri.

**Interface Arabic** (everything except reader and flashcard lines): `TextStyle(height: 2.0)`. In Flutter this gives a box of 2.0em with the baseline 1.482em from the top. Lemma ink reaches 1.33em above and 0.67em below the baseline, so up to 0.15em can fall below the box. Never clip these boxes, and leave the gap to the next element that the component specs give. In Madinah the ink of a word quoted alone, a piece or a form goes at most 0.17em below the box, so it stays clear of the marks under the word in the panel. Madinah gets the same box and baseline from a forced strut of Amiri Quran at the size of the table.

## 4. The marks

### 4.1 Geometry

One mark per word, centred under it. Three fixed slots, 12 x 4 with 3 between: **42 x 4** in total. Wrap it in `Directionality(textDirection: TextDirection.ltr)` or paint with fixed offsets 0, 15, 30.

| State | What is drawn |
|---|---|
| Flag known | 12 x 4 bar, radius 2, in the flag's hue |
| Flag not yet known | 6 x 2 dash, square ends, centred in the slot (offset +3, +1), colour `mark` |
| Flag not applicable | nothing; the other slots stay where they are |
| Word not collected | nothing; the space stays reserved |
| Word not collected, root already met | one hollow pill in slot 1: 12 x 4, radius 2, 1px stroke in `root`, drawn inside the bounds. Slots 2 and 3 empty |
| Remembered | one unbroken line, 42 x 1, colour `mark`, vertically centred. On list rows (Library, root page) it is 1.5 thick, rounded up to whole physical pixels, so it cannot be mistaken for the 1px divider. Paint it as a single rect, snapped to physical pixels |

Order of precedence: remembered, learning, root already met, nothing. Exactly one drawing per word.

Without colour it still reads: position says which flag, thickness says known or not, a broken or unbroken line separates learning from remembered, and a hollow shape means "not collected". A single solid bar in slot 3 is always Meaning, on a word with no root. Checked in greyscale and in two colour-blindness simulations: `scratch/colour-blind.png`.

### 4.2 Sizes

| Variant | Slot | Gap | Dash | Total | Where |
|---|---|---|---|---|---|
| `sm` | 12 x 4 | 3 | 6 x 2 | 42 x 4 | reader, lists, key, flashcard "last time", rail |
| `lg` | 16 x 5 | 4 | 8 x 2 | 56 x 5 | under the word in the word panel |
| `single` | 12 x 4 | - | 6 x 2 | 12 x 4 | beside the labels Root, Family, Meaning |
| `foot` | full inner width x 4 | - | 14 x 2, left aligned | - | grade buttons |

`single` shows the flag's **current** state: bar, dash, hollow pill (root row of an uncollected word whose root was met), or nothing when not applicable. It is never a fixed colour sample.

### 4.3 Reader line box

**Amiri.** Measured over all 21,295 distinct word forms of the text. Pause signs reach 1.81em above the baseline, nearly everything else stays within 1.40em. Below the baseline nearly everything stays within 0.76em; `deep-words.json` lists the forms that go lower, as far as 0.95em. It was measured on the text as it is drawn, with the open forms of tanween (3.2), so عَظِيمٌۭ in 2:7 is not in it. The list is `tool/deep_words.py`; a test in `arabic_font_test.dart` draws every form of the text and fails if the list and the ink differ. The ink and baseline measurements were confirmed in Flutter's own text engine (`scratch/flutter-probe.png`); the deep-word offset (1.12q) and the pause-sign height (0.25q) were set later and checked in the mockups only.

**Madinah.** Measured in Flutter over all 21,211 forms of its text, at 1.12q: ink reaches 1.38q above and 0.71q below the baseline, pause signs and low meems included. So a line of Madinah is always a plain line, and the additions below for pause signs and deep words are **for Amiri only**. `QuranScript.isHigh` and `isDeep` say so.

From the baseline of a line:

| Part | Position |
|---|---|
| Top of line | 1.55q above; **1.80q** if any word in the line carries a pause sign (U+06D6 to U+06DC) |
| Mark, normal | top edge 0.80q below |
| Mark, word listed in `deep-words.json` (68 forms) | top edge 1.12q below |
| Bottom of line, no gloss | 0.32q below the bottom edge of the mark |
| Gloss | first line starts 3 below the mark; 16 per line; then 8 |

- Line height without gloss = **2.67q + 4**: 84 at q 30, 89 at 32, 95 at 34. If the line contains a deep word, add 0.32q. If it contains a pause sign, add 0.25q (at the top).
- With gloss = 2.35q + 4 + 3 + 16 x (most gloss lines in that row, 1 or 2) + 8, with the same two additions.
- The extra height for a pause sign belongs to the line itself. It never depends on what is selected, so selecting a word moves nothing. It keeps the sign clear of the marks and of a highlight in the line above. Still do not clip lines: signs may pass the line top by a pixel.
- **Lists** use the same rule: the top edge of the mark is 0.80em below the lemma's baseline (21 at size 26, 19 at size 24), never measured from the text box.
- Bundle `deep-words.json` as an asset and test with a `Set<String>` lookup on the word's exact text.

In Flutter, use a `TextPainter` with **no** `height`. The baseline is `computeDistanceToActualBaseline(TextBaseline.alphabetic)` (1.815em for Amiri; it differs by font, so always ask the painter). Paint at `lineTop + 1.55q - baseline` (1.80q in a line with a pause sign).

## 5. Space, shape, elevation

- **Space steps:** 2, 4, 6, 8, 10, 12, 16, 20, 24, 28, 40, 48.
- **Radius:** 2 bars; 9 selected segment; 10 selected word, selected row, current form; 12 buttons, fields, veils, toggles, grade buttons; 18 chips; 20 sheet top corners.
- **Lines:** 1px.
- **Elevation:** none, except the phone sheet in light theme: `BoxShadow(offset: Offset(0, -8), blurRadius: 24, color: 0x1A1F1B15)`. In dark theme the sheet has only its 1px `border` top line. No blur, no gradients, no Material elevation tint (`surfaceTintColor: Colors.transparent`).
- **Pressed:** `sunken` behind list rows and words; `accent` buttons drop to 88% opacity. `splashFactory: NoSplash.splashFactory`. **Hover** (mouse): `sunken`. **Keyboard focus:** 2px `gold` outline, offset 2 (on the undo bar `onAccent`, where gold would not show).
- **Touch targets:** 44 x 44 or more everywhere. Where the drawing is smaller (chips 36, text links 20, switch 28, slider knob 22) extend the hit area.

## 6. Motion

| What | Time, curve | Detail |
|---|---|---|
| Sheet opens / closes | 220 / 180 ms, easeOutCubic / easeInCubic | slides only |
| Word selected | 120 ms, easeOut | background fades in; the old one disappears at once |
| Another word in an open panel | 120 ms, easeOut | cross-fade; the panel does not move |
| Reveal an answer | 160 ms, easeOutCubic | veil fades out, answer fades in, row height animates; a gloss that is hidden or shown again cross-fades with its dots |
| Flag set or cleared | 160 ms, easeOutCubic | button tint fades; dash grows into bar from its centre |
| Collect | 180 ms, easeOut | mark fades in, on every visible occurrence |
| Mark remembered | 220 ms, easeInOutCubic | cross-fade from bars to line |
| Flashcard reveal | 200 ms, easeOutCubic | answer fades in and rises 8; the ayah does not move, unless the card has to scroll to the meaning, in the same time (7.6) |
| Answers settle in | 300 ms, easeOut | inside the reveal, root, family and meaning fade in, in that order (intervals 0 to 0.6, 0.2 to 0.8, 0.4 to 1); opacity only |
| Next card | 200 ms, easeOutCubic | the new card fades in and comes 24 from the right, the old one fades out and goes 24 to the left, both at once; undo runs the other way |
| Progress line | 240 ms, easeOutCubic | glides to its new width, also back on undo |
| Step fills | 240 ms, easeOutCubic | the next part of the step line fills from the left, or empties (7.7) |
| Grade button pressed | 100 ms, easeOut | scales to 0.97 under the finger and back |
| Grade button on | 160 ms, easeOutBack | the check grows from 0.6 |
| "Comes back ..." changes | 200 ms, easeOutCubic | the new text comes from 40% to full opacity |
| Lines and squares grow | 450 ms, easeOutCubic | from 0, once, on the summary and on Statistics; each later line of a list starts 60 later, at most five: 690 in all |
| Fade at the edge of a card that scrolls | 120 ms, easeOut | appears and goes (7.6) |
| Undo bar | 160 ms in and out, easeOut | fades; stays 6 s. A standing message (7.5) fades too and stays |
| Change of tab | 0 | immediate |

If `MediaQuery.disableAnimations` is true, every duration is 0. Nothing loops, and nothing animates because of scrolling. No chain is longer than 690 ms. The tokens are in `AppMotion`, read through `AppMotion.of(context)`.

**Haptics** (`Haptics`, over `HapticFeedback`): `tick` is a selection click, `touch` a light impact, `done` a medium impact. They follow the phone's own touch-feedback setting, so there is no setting for them, and they stay under reduced motion. On the web the browser's vibrate call takes them, or nothing does. They are called in the tap callbacks of widgets, never in the model, so keys and tests of the model stay silent.

| Moment | Haptic |
|---|---|
| Reveal (button or a tap on the ayah) | `touch` |
| a grade button switched on or off; "All three", "Both" or "Clear" when no step fills | `tick` |
| the tap that makes the step line fill (the last button, or "All three") | `done` in place of `tick` |
| "Mark remembered" on the card | `done` |
| the summary opens, whatever the result | `touch` |
| holding a word, or a meaning, for pictures | `touch` |
| Start, Next word, Finish, Skip, End session, Undo, every key | none |

## 7. Components

### 7.1 Ayah

From top to bottom: ayah number (13 / 16, weight 500, `t3`), Arabic lines, translation, 1px `divider`.

- **Padding:** phone 16 above, 22 below; medium 18, 26; expanded 20, 28. The number sits 2 above the first line. The translation starts 6 below the last line.
- **Hanging number:** when the window is 1000 wide or more, the number moves to a 48 wide column on the left, aligned with the first baseline (also when that line is taller because of a pause sign). It leaves the same 2 above the first line. Translation is then at most 560 wide.
- **Opening at an ayah:** from 600 wide the ayah starts 4 under the bar (6 on expanded), as the first ayah of a surah does. The divider of the ayah before, which would fall in that space, is not drawn.
- **Word cell:** width = max(word width, 42) + 8. Gap between cells: 4 phone, 5 medium, 6 expanded; add 4 when glosses are on. So every word gets at least a 54 wide target. The Arabic and the mark are centred in the cell.
- **Gloss:** centred, at most 92 wide, two lines, then ellipsis. Its width also counts for the cell. Trim the source text (some glosses end in a space).
- **Ayah mark:** in Amiri `۝` followed by the number in Arabic digits, in Madinah the digits alone, which draw the ring themselves (`QuranScript.ayahMark`); `t3`, not tappable, never separated from the last word.
- **Line breaking:** fill lines from the right. Then, while the last line is narrower than 40% of the width, the line before it has more than two words, and moving its last word down leaves the last line shorter than the line before it was, move that word down. Lines align right and are never justified. `Wrap` cannot do this; write `layoutAyah(words, width, metrics, script)` as a pure function that caches word widths by (font, text, q). The fonts break lines at different words, so a change of font lays the ayahs out again.
- **Selected word:** `sunken2`, radius 10, 1 wider than the cell on each side, from 1.45q above the baseline to 6 below the mark (4 below the gloss when glosses are on). If the word itself carries a pause sign, it starts 1.9q above the baseline, so the sign is inside (Amiri only; in Madinah the sign is inside anyway). Text colour does not change. See `extras/reader-phone-pause.png`.
- **Line of a sajdah:** Madinah draws the line over the words of a sajdah (22:18, 13:15), as the printed mushaf does. It belongs to the ink of each word, so there may be a hairline gap between two words, and it may reach past the cell into the gutter. Do not clip it.
- **Tap:** opens the word in the panel. With "Collect on tap" on (Settings; **on by default**), tapping an uncollected word in the reader also collects it and shows the undo bar. This is how capturing stays one tap. Undo makes it uncollected again and leaves the panel open. Taps elsewhere (root page, forms, library) only open the word. Use one gesture detector per line and choose the cell nearest to the tap, so gaps and the full line height count.
- **Long press** (450 ms, light haptic): collects the word without opening the panel, and shows the undo bar, whatever the setting. On a word already collected it opens the panel. The marks key says so: "Hold a word to collect it".
- **Words with no dictionary form** (disconnected letters): the panel shows heading, gloss and breakdown only. Nothing can be collected.

**Keyboard.** The reader is one tab stop. Focus lands on the selected word, or on the first visible word. Left and Right move to the neighbouring word (Left is the next word in reading order), Up and Down move by line to the nearest word; the view scrolls to keep it visible. Moving shows the focus outline only. Enter opens the word (and follows "Collect on tap"), C collects it, T opens the tafsir of its ayah in the browser (with no word focused, or selected and in view, that of the first ayah in view), Esc clears the selection, also right after a visit to another tab (the reader takes the keyboard back while a word is open, without an outline and without scrolling), Tab goes on to the word pane.

**Speed.** 2:282 has 128 words, so do not make one list item per ayah. Flatten the surah into rows (number, each Arabic line, translation) in a `ListView.builder` with `itemExtentBuilder`; all heights are known from the layout step. Lay out off screen ayahs lazily. One `CustomPainter` per line paints text, selection and marks inside a `RepaintBoundary`. Each line listens only to `UserStore.watch(lemma)` of its own words, so one toggle repaints only the lines that show that lemma.

**Screen reader.** One node per word: "yu'minūna, believe. Learning. Root known, family known, meaning not yet." Uncollected: "Not collected. You have met its root." Leave out the gloss while Meaning is hidden. Custom action: "Collect".

### 7.2 Reader bar

52 high on phone, 56 elsewhere with a `divider` under it. On phone the divider appears once content has scrolled.
Left: surah number (`t3`, 400), name (`bar`), chevron. The whole group opens the surah list. On expanded there is no chevron, and "The Cow · 286 ayahs" follows in `meta`. Where the list of surahs is not a pane (9.1), the chevron stays on expanded too. On a visit (16.3) the bar starts with the back link "Back"; the name gives way with an ellipsis.
Right: two text toggles, "Translation" and "Gloss", 44 high, 10 padding each side. The last label ends exactly on the content gutter, so the bar's right padding is gutter minus 10: 10 phone, 14 medium, 26 from 1000, 30 expanded. On: `t1` with a 2px `gold` line under the word. Off: `t3`, no line. They write `showTranslation` and `showGloss`.

### 7.3 Navigation

Read, Revise, Library, Dictionary (16.1), Settings. An icon above a word. Never a badge.

- **Bottom bar** (below 600): 60 high plus the system inset, `divider` on top. Active: `t1`, weight 600, and a 28 x 2 `gold` line on the top edge. Others `t3`. Hidden during a revision session; covered by the word sheet.
- **Rail** (600 and up): 72 wide, `divider` on the right. The three-bar mark (all on) in the top 56 opens "The marks". Items 64 high, starting 8 below; Settings at the bottom, 10 from the edge. Active line 2 x 28 in `gold` on the left edge. Always visible.
- **Icons:** 22 x 22 from a 24 grid, stroke 1.6, round caps and joins, `currentColor`:
  - Read: `M12 6.8C10 5.3 7 4.8 3.5 5.2v12.6c3.5-.4 6.5.1 8.5 1.6 2-1.5 5-2 8.5-1.6V5.2C17 4.8 14 5.3 12 6.8zM12 6.8v12.6`
  - Revise: rect x4 y7.5 w13 h12 r2, plus `M8 4.5h10a2 2 0 0 1 2 2v9M8 15.5h5`
  - Library: `M5 4.5v15M9.5 4.5v15M14 5l4.5 14.2`
  - Settings: `M4 8h8.5M17.5 8H20M4 16h2.5M11.5 16H20`, plus circles (15, 8) and (9, 16), r 2.5
- **Small icons:** 16 grid, stroke 1.5: chevrons, check `M3.5 8.5 6.5 11.5 12.5 4.5` (15px, stroke 1.8), plus `M8 3.5v9M3.5 8h9`, search, pencil (14px, stroke 1.3). Path data is at the top of `build.py`. Draw all of them with `CustomPainter`; do not use Material icons.

### 7.4 Word panel

One widget, `WordPanel`, used in the phone sheet and in the side pane. Side padding: 20 phone, 24 medium, 28 expanded.

Scrolling part, in this order:

1. **Heading.** Left, bottom aligned: transliteration, then "Verb · 2:3, word 2" (`meta`). Right: the word as met, with the `lg` mark centred 8 under it. The signs of the ayah around it (pause signs, ۩, ۞) are left out; a sign inside the word is part of its spelling and stays. A long word gets smaller: it takes at most 0.66 of the width, and gives way, down to 0.7 of its size, where the transliteration would otherwise break inside a word. Outside the reader (Library, root page, or reached through a form) the place after "Verb · " is a link (`action`, `t1`, underlined) that opens the ayah in the reader; both lines are one target. The gloss is not shown here, because it would give the answer away.
2. **Know rows.** A 32 to 38 high header: "Guess, then reveal" with the link "Reveal all" on the right; once nothing is hidden, "What you know" and, for a learning word, "Ready to revise" or "Comes back in 5 days" on the right (`meta`, `t3`), left out where the two do not fit on one line. Nothing there for a remembered word. Then three rows separated by `divider`:
   - Columns: 76 (`single` mark, 7, label) | 8 | answer, flexible | 8 | toggle 80. Minimum height 60 (64 medium), padding 6 (8 medium), centred vertically. The Root row is at least 100 once revealed.
   - **Hidden:** a veil, full width, 44 high, `sunken`, "Tap to reveal" (`action`, `t2`). If the root was met before, the root veil adds "Met before" (13, `t3`).
   - **Root:** letters at 25, and on the right "879×" with a chevron (screen reader: "Open root page, 879 uses"). This whole line is one target, 44 high, and opens the root page. Under it the root note, a second target at least 44 high, its text centred in it. The two never overlap.
   - **Family:** "Family IV" (600) and its pattern at 22. Under it the short explanation (`sys`). Tapping the row's answer expands it to the full `FamilyInfo.meaning` and the user's own family note. The family is that of the word at this place (`Lemma.formAt`, section 10), also where the rest of its entry has another: لَـٰمَسْتُمُ in 4:43 is family III, though its entry لَمَسَ is I. If the word is a noun there, the answer is "No verb family" in `t3`; mark and toggle stay, because they are about the dictionary word. A name too long for the row wraps, with the pattern on a line of its own ("Outside the ten families" at 360).
   - **Meaning:** the gloss (`meaning`), under it the morph note.
   - **Not applicable:** no mark, no toggle; answer "No root" or "No verb family" in `t3`. The row stays, so positions never shift.
   - **Notes** end in a pencil (14, `t3`) that stays on the same line as the last word. The whole note is the target. Under the meaning the drawing stays compact, and the target is grown to 44 upwards over the meaning, which is not tappable. The note becomes a multi-line field in place; it saves when focus leaves.
   - **Editing with an on-screen keyboard:** the sheet animates to 92%, the action bar hides while the keyboard is up, and the field scrolls to 16 above the keyboard. Back first ends editing and saves; a second back closes the sheet. Selecting another word saves before the content changes. When editing ends the sheet returns to its earlier height.
   - **Toggle:** 80 x 44, radius 12. Off: 1px `outline`, "Not yet" (`t2`). On: flag tint, check and "Known" in the flag's text colour. Setting a flag on an uncollected word collects it. Revealing never sets a flag. Clearing a flag on a remembered word makes it a learning word again, due now, and shows the undo bar "Back to learning".
3. **Breakdown.** Label on the left, segments on the right in RTL: Arabic at 25, its label beside it (13.5, a second line in 13 `t3` for the part after " · "), and a plus sign before each later segment. If that row does not fit beside the label, it goes under it. If it does not fit the full width either (common with three segments), use a **stacked list** beside the label instead: one segment per 40 high row, all Arabic right aligned to the pane edge, labels right aligned in a column 10 to its left, no plus signs. See `reader-tablet-landscape.png`. The labels come from `segmentLabel`. An attached particle also says what it means, in round brackets on a line of its own under its label, in the style of the second line: "preposition" over "(with, by, in)", "conjunction" over "(and)". The line counts in the widths that choose the arrangement, and a screen reader hears it with the label. `segmentMeaning` decides by the tag and the letters without vowels. The main piece never has a meaning here, so that the Breakdown does not give away what the Meaning row hides. Neither has a piece for which no short English word is certain: the hamza of a question, the address suffix, the lām of distance, ha of attention, the nūn of emphasis, preventive mā (also where 38:70 tags it as a negative), supplemental particles, ما of a verbal noun, وَيْكَأَنَّ, the circumstantial wāw before a condition or a command, the comitative wāw before a verb, and the لا that only adds stress in 7:12 and 20:93. The extra بِ (الباء الزائدة), which stands before what is said of the subject after مَا and لَيْسَ and before the one meant after كَفَىٰ (2:8 وَمَا هُم بِمُؤْمِنِينَ, 4:6 وَكَفَىٰ بِٱللَّهِ حَسِيبًا), has none of the meanings of بِ and says "(only for stress)". These are 133 places, each read in its ayah (`_extraBa` in `lib/core/grammar.dart`); a rule would also catch the بِ that keeps its meaning after the same words (11:88 وَمَا تَوْفِيقِىٓ إِلَّا بِٱللَّهِ). Where readers differ (2:195 بِأَيْدِيكُمْ, 22:25 بِإِلْحَادٍ, 4:123 بِأَمَانِيِّكُمْ) it says what any بِ says. The meanings are the particle's usual ones, not a translation of the place. Two pieces with one tag have two names: the لَ in front is "emphatic lām", the نَّ at the end "nūn of emphasis". The hamza in front of a question is "question particle"; مَن and ما in a question are nouns.
4. **Grammar.** Two columns of label (13, `t3`) over value (`body`); a transliterated term follows in 13.5 `t3`. Split `GrammarFact.value` at " · ". For Person use the short form "3rd masc. plural". A verb with the nūn of emphasis (لَيَقُولَنَّ) has the Mood "With the nūn of emphasis", نُون التَّوْكِيد: the nūn takes the place of the ending that would show one.
5. **Dictionary word.** Label and "537× in the Quran" on the left, lemma at 32 on the right. For the few verbs without a certain dictionary form (`Lemma.isCitation` is false) the label names the form shown instead: "Imperfect", "Command", "Passive perfect", "Passive imperfect". If such a verb occurs in other tenses too, the count reads "45× in all its forms". The count is a link, see 16.3.
6. **Forms in the Quran.** RTL row from `sarfOf`, attested forms only (of 20 verbs the imperfect stands in the Quran in another person, in the jussive or with the nūn of emphasis only, section 13): perfect, imperfect, verbal noun, active participle, passive participle, command. Up to five in one row; six as two rows of three. Arabic at 23, label 13 / 15 in at most two lines. The form the user is looking at has a `sunken` background and its label in `t1`; at a place of another family than its entry (section 10) none has. Tapping a form opens the first word in that form; the cell takes the `sunken` fill at once, also while the word loads. Tapping the form that is open at its first place does nothing. Leave the section out when there are no forms.
7. **Your revision.** Collected words only, after "Forms in the Quran" (or the last section there is), with the padding and top hairline of a section. It gives no answer away, so it stays while the user guesses. Top to bottom:
   - the label "Your revision" (a header for screen readers) and, on the right, the stage of the word (section 13; `body`, `t1`): "Starting", "Fresh", "Settling" or "Firm". Screen readers hear "Settling, step 3 of 8";
   - the step line (7.7) of the word's step, 10 above and below; it never fills here;
   - the return line (`meta`, `t2`): "Ready to revise. Know all of it, and it waits 14 days." when the word is due, else "Comes back in 5 days. Know all of it then, and it waits 14 days."; on step 8 only the first sentence. The days are those after the next step up; "1 day" for one;
   - for a remembered word, in place of the stage, the step line and the return line: "You marked it remembered, so it is not asked." It never says "Remembered" by itself: the action bar does;
   - "All known 5 of 6 times." (`meta`, `t3`, 2 above), reviews without a lapse of all reviews; left out before the first review;
   - up to five `sm` marks of the last answers, oldest on the left, 12 apart, 10 above, then "Last answers" (`meta`, `t3`). They wrap, and are left out while there is none. A flag that does not apply is empty, as in any mark. Each mark is one node for screen readers: the date and what was known.
8. **Already know this word?** with the link "Mark remembered". Uncollected words only, so in the reader it appears only with "Collect on tap" off or after an undo.
9. **The marks** (7.10). Shown, on the phone sheet too, until five words have been collected; after that in Settings and behind the rail mark.

While a row is still hidden, parts 4 to 6 are replaced by three 48 high rows: "Grammar" with the link "Show"; "Dictionary word" and "Forms in the Quran" with "After root and family". Grammar can be opened early because it does not reveal an answer. The other two appear when both root and family are revealed (or do not apply).

**Action bar**, pinned to the bottom in the sheet and in the pane, `divider` on top, buttons 48 high on phone and 46 elsewhere, 10 apart:

| State | Buttons |
|---|---|
| Not collected ("Collect on tap" off, after an undo, or opened outside the reader) | "Collect word", primary, full width |
| Learning | "Collected" with check (`sunken`), "Mark remembered" (outlined) |
| Remembered | "Remembered" with check (`sunken`), "Back to learning" (outlined) |

Tapping "Collected" or "Remembered" asks before it removes the word (section 10). "Mark remembered" shows the undo bar. If the window is less than 480 high, the action bar scrolls with the content.

**Phone sheet.** Opens at 56% of the height (472 of 844), drags up to 92%, closes below 40%, on back, or on tapping the selected word again. No scrim: the text behind stays usable, and tapping another word swaps the content. Build it with `DraggableScrollableSheet` inside the page's `Stack`, not `showModalBottomSheet`. While open, give the reader list a bottom padding equal to the sheet height, and scroll so the tapped ayah starts under the bar; if the tapped line would still be covered, scroll until its highlight ends 4 above the sheet. The same when the window shrinks and the sheet takes the place of the pane, at once; a word that was scrolled away stays away. Do not scroll back on close.

**Side pane.** Always present in Read from 760 wide, and in the Library from 1280. Elsewhere (Library from 760 to 1279, root page from 760) it comes and goes with its word, and has a cross to close it: a strip of 48 at its top, as high as the bar of the root page, with a 44 x 44 target on the right (`t2`, the cross itself ends where the text does; "Close word" for screen readers and as a tooltip for the mouse). The heading starts under the strip, in place of the space above it, so the cross never meets the Arabic, and nothing moves when a note is edited. The strip stays while the pane scrolls; in a window less than 480 high it scrolls too. It is the first tab stop in the pane. If the focus was in the pane when the word closes, it goes back to the row that opened the word, and the list scrolls there if that row is out of sight. A pane that is always there has no cross, nor has the sheet, which has its grabber. Before a word is chosen: the sentence from 9.3 (`rowTitle`, `t2`) and the marks key.

### 7.5 Buttons and controls

- **Primary:** `accent`, text `onAccent`. **Outlined:** 1px `border`, text `t1`. **Quiet:** `sunken`, text `t1`. All radius 12, `button` type. One primary per screen.
- **Text link:** `action`, `t1`, 1px underline in `outline`, offset 4; 44 high target.
- **Chip:** 36 high, radius 18, padding 12, 1px `border`, count in `t3`. Selected: `accent` fill, no border, label and count both in `onAccent` (count weight 400, full opacity). A chip row wraps with an 8 gap when it does not fit. The Library's rows on phone do not: they use padding 9 and gaps of 5, and if that is still too wide the row scrolls sideways to the screen edge. Each row is 44 high to touch.
- **Segmented control:** `sunken` track, padding 3, radius 12; segments 38 high, padding 15. The target of a segment is as high as the whole control, 44: the track above and below it can be touched too. Selected: `surface` (dark: `sunken2`), 1px `border`, weight 600.
- **Search field:** 44 high at every width, `sunken`, radius 12, no border, icon 16 at 13 from the left. Arabic vowel marks and Latin diacritics may be left out.
- **Switch:** 48 x 28. Off: 1.5px `outline` ring, 16 knob in `outline`. On: `accent` fill, 20 knob in `onAccent`. Do not use Material's `Switch`.
- **Slider:** 2px track in `border`, filled part and 22 knob in `accent`, steps of 5%.
- **Undo bar:** `accent`, radius 12, 48 high, 20 from the sides, 12 above the navigation or action bar. From 600 wide: left aligned on the content gutter, 24 above the bottom, at most 420 wide. In Read it follows the gutter of the text block (9.2). Text on the left, "Undo" underlined on the right. Arabic in it is 17, and the line is raised by 1, so that every sign stays 4 inside the bar. A screen can ask for it 12 below the top of its column instead (`UndoBarRegion(atTop: true)`).
- **Standing message:** the same bar in the same place, for as long as something about the user's words is wrong (texts in section 10). "Details" opens Settings at its top. It wraps instead of being cut short, so on a phone it is two lines, and it has no time limit: it goes when the notice is dismissed in Settings, or when a save succeeds. An undo bar replaces it, and it comes back afterwards. It waits while Settings is showing, during a revision session, while the word sheet is open and while the keyboard is up. Each message is announced to screen readers once. It lies over the page, and text in view stays where it is; but it stays long, so nothing may be left under it. What it covers, with 12 above it, is therefore part of the bottom inset of the page, as high as the bar is drawn: the end of a list and "Start" come clear of it at every width. On a phone the shell does this for every screen; from 600 wide only the column under the bar gets the room, not the panes beside it (`UndoBarRegion`, or `StandingRoom` for a page without one). A row reached with the arrow keys in the Dictionary, and paging in the reader, stop above it too, and so does whatever the Tab key reaches in a list (`Tappable`). The undo bar goes by itself and takes no room. If both apply, the failed save comes first. Code: `ShellMessages`, `StandingMessage`, `StandingRoom`.
- **Dialog:** `surface`, radius 16, 1px `border`, at most 360 wide, padding 24; title `rowTitle`, text `body` 400 `t2`, two 46 high buttons.

### 7.6 Flashcard

- **Bar:** 48 high (56 larger). "End session", "4 of 9" (number 600), "Skip". A 2px progress line at the bottom: `gold` on `divider`.
- **Front:** "Al-Baqarah 2:3" and why the word is here, then the ayah. The target word is `t1` on `sunken2`; every other word is `t2`. The highlight runs from 1.45q above the baseline (1.9q if the word carries a pause sign) to 0.76q below (1.0q for a deep word). Lines end 0.91q below the baseline (1.15q with a deep word) and are 0.25q taller at the top with a pause sign, as in 4.3. No marks, no gloss, no translation. "Reveal", primary, full width, where the answer side has its buttons; tapping the ayah also reveals.
- **Why line:** on the line of the place, 10 after it, the reason in `gloss` 400 `t3`; left on phone, centred from 600. If both do not fit, the reason takes a second line. It is there before and after Reveal, unchanged, and is taken when the card comes up, so it never changes on the card that is leaving. The first rule that holds: never reviewed and due when collected, "First time"; never reviewed, "Starting again" (after "Back to learning"); not due yet, "Extra practice"; a flag that applies is off, "Trying again"; otherwise "Last seen today", "yesterday", "3 days ago" or "2 months ago", calendar days since the last review. Screen readers read it as a second text after the place.
- **Recall prompt:** "Say the answer to yourself first." (`meta`, `t3`), only in a session that starts while all reviews of all words add up to fewer than 10; decided once, when the session starts. On phone and in a low window it stands 12 under the ayah (or under "Show the whole ayah"), left aligned, and scrolls with it. From 600, where the answer keeps its room, it lies over the hidden answer, 14 from its top, centred, so nothing is laid out anew. It goes with Reveal and has no motion of its own.
- **The ayah stays in one place.** Reveal only adds content. On phone the label starts 12 below the bar on both sides of the card. From 600 wide, build one column for both sides and hide the answer with `Visibility(maintainSize: true)`, so the centred block has the same height and position before and after (`extras/revise-front-tablet.png`, `extras/revise-tablet.png`).
- **If the meaning would not show after the reveal** (phone, or a low window): first the distances shrink: translation to divider 10 to 6, word 10 / 8 to 4 / 2, rows 5 to 2. Only if that is not enough does the card scroll, just far enough to show the meaning, keeping the line of the asked word on screen where possible. This is the one exception to the rule above.
- **Fades:** wherever the card's content goes on beyond the top or bottom edge, the last 24 fade to `bg`, at every width.
- **Long ayahs:** if the ayah takes more than three lines, show the line with the target and one line on each side (at the start or end of the ayah, the first or last three). Under it the link "Show the whole ayah", which makes the block scroll. On the answer side a windowed ayah leaves the translation out; the link brings back both.
- **Answer, phone:** ayah, translation, `divider`; transliteration and segments as one group on the left, centred against the word at 32 on the right (padding 10 above, 8 below; a long word gets smaller as in 7.4, and takes at most 0.57 of the width); then Root, Family, Meaning as rows (76 label column, padding 5). The family is that of the word at this place, or "No verb family" where it is a noun, as in 7.4; the grade button for Family stays, because it is about the dictionary word. The Root row has the two separate targets of 7.4. Without a root note, "Add a note" and the pencil stand on the line of the letters if there is room (otherwise "Add what this root means" below them); the field opens below the letters. The segments have plus signs only when all fit on one line, otherwise they wrap, 18 apart, without plus signs. The meaning is `answer` size, the largest Latin text on the card.
- **Answer, 600 and up:** column at most 880 wide, centred both ways: ayah and translation (max 600) centred, word at 48, transliteration, segments; then the three answers in **three equal columns, 16 apart, exactly above the three grade buttons**.
- If the content is taller than the screen, everything above "What did you get?" scrolls. The grade buttons and actions stay fixed at the bottom. While a note is edited with the on-screen keyboard they hide, as in 7.4.
- **Double tap on Reveal:** "Reveal" is full width and "Next word" takes its place in the same frame, so a second tap would grade a word that was not looked at. For the 300 ms in which the answers settle in (6), "Next word", "Finish" and "Mark remembered" ignore taps. This runs under reduced motion too, changes nothing in their look, and uses no timer. It is the only tap that is ever lost: grade buttons, "All three", Skip, End session, "Reveal" on the next card and every key work from the first frame.
- **Skip:** leaves flags and schedule untouched, moves the counter on, and does not show the word again in this session. The word stays ready for the next one.
- **End session:** goes to the summary if at least one word was graded, otherwise to the start screen. The card on screen counts as not graded.

### 7.7 Grading

Above the question, in place of a hairline, the **step line**: 8 equal parts 3 apart across the column, one for each step up (the rungs of `intervalDays`). The steps reached are 2 high in `gold`, the rest 1 high in `border`; it takes 1 in the layout, the gold is painted from 1 above to 1 below. When every applicable button is on, the word is due and below step 8, the next part fills from the left (6), and it empties when a button goes off. It never fills for extra practice, on step 8, or on the card that is leaving, and a step down after a miss is never drawn: "Comes back soon" says enough. Silent for screen readers; the text beside it says the step. Gold is right here: it says where you are, and it is a divided line across the column, never a bar under a word.

"What did you get?", then "Tap each one you knew" 10 to its right, and at the right edge the text link "All three", which switches on every button that applies. It reads "Both" when two apply, is left out when one applies, and reads "Clear" once all are on. Three equal buttons, 68 high on phone and 80 larger, 8 or 16 apart, radius 12:

- **Off:** 1px `outline`, name (15, 600), "Not yet" (13.5, `t2`), a 14 x 2 `mark` dash at the foot.
- **On:** flag tint, no border, check in the flag's text colour, "Got it", a 4px bar in the hue across the foot.
- **Not applicable:** no border, no fill, not tappable: name in `t3`, "Does not apply". The other two keep their width.
- **Every card starts neutral:** all applicable buttons are off (`extras/revise-tablet.png`). Do not prefill them with the stored flags: tapping a flag the user did know would then switch it off. The earlier flags are shown by "Last time".
- "Next word" grades what is on. With nothing on, the word counts as not known; to pass without grading, use "Skip".
- The `single` marks beside the answers follow the buttons live.

Under them: "Last time" with the mark as it was before this card ("First time" for a word never reviewed), "now" with the mark as graded, and on the right "Comes back in 3 days" (`Sched.waitLabel` after `review`) if every applicable flag is on, otherwise "Comes back soon". The days are calendar days up to the due date; it can also read "soon", "later today" or "in 2 months". Words come due at 04:00 local time; a missed word after 10 minutes. A correct answer before a word is due is practice: rung and due date stay, and the label shows the time that is left. A miss counts as always. Screen readers hear "Comes back in 7 days. Step 3 of 8." (the step after this grade when the line fills, else the step now).

Actions: "Mark remembered" (outlined) and "Next word" (primary; "Finish" on the last card). "Mark remembered" moves to the next card and shows the undo bar there; undo returns to the word. The bar goes away on "Reveal", so that it never covers the answers, and when the user comes back from another page to a revealed card.

Keyboard: Space reveals; 1, 2, 3 toggle; A is "All three"; R marks remembered; Enter goes on; Esc ends. Show key caps only from 1280 wide.

### 7.8 Library rows

- **Word row:** exactly 72 high (`itemExtent: 72`). Left: gloss (`rowTitle`, one line), under it root letters at 17 and "Family IV · verb", with " · remembered" added when it applies. `describeEntry` would say in its place that two rows of a root look alike ("noun · listed twice"); no two words of the data do. Right: lemma at 26 with its `sm` mark, both right aligned: baseline 37 below the top of the row, mark from 58 to 62, so it ends 9 above the divider. The lemma is placed by its baseline, not centred. From 1280 wide the root letters get their own 72 wide column (21, `t2`).
- **Root row:** 72 high: root note, or "Add what this root means" in `t3`; "4 of 14 words collected"; root letters at 26 on the right.
- **Selected row** (side pane open): `sunken`, radius 10, reaching 12 past the text on both sides.
- Dictionary words follow the chosen font, root letters stay Amiri (3.2). Heights, baselines and marks are the same in both fonts; here, on the root page (7.9) and in the Dictionary (16).
- Tap opens the word panel (sheet, or side pane). From here the panel opens with everything revealed, because the row already shows the meaning.

### 7.9 Root page rows

68 high on every size. The lemma's baseline is 33 below the top of the row and the mark runs from 52 to 56, 12 above the next divider. Uncollected words keep the same baseline. Columns: 32 slot (44 target) | gloss over kind | count, right aligned | lemma at 24 with `sm` mark. The lemma column is at least 104 wide and the count 44 on phone, 124 and 60 when wide. Where that would cut a gloss or a kind line, both shrink, on the whole page alike, to the widest word plus 4 and the widest count, measured in the chosen font. The slot holds a plus in `t3` for an uncollected word (one tap collects it) or a check in `t3`. Its width never changes. Uncollected words have gloss and lemma in `t2` and no mark; the hollow pill is not repeated here, because the header already says "Root known". Two rows of a root that looked alike would say so after the kind ("verb · listed twice", `lemmaTwinNote`); the words that the corpus lists twice are one entry each (section 13), so none does. Tapping the row opens the word at its first occurrence.

### 7.10 The marks (key)

Label "The marks, always root, family, meaning". Five rows, 28 high, mark in a 58 wide column: "Root, family and meaning known", "Learning, none known yet", "Family does not apply", "Remembered", "Not collected, but you have met its root". Under them, in the text column: "Hold a word to collect it".

## 8. Guess first: what is hidden when

Applies when `Settings.selfTest` is on. Hidden rows are tracked per opened word and reset when another word opens. Remembered words, and words opened from the Library or by a row on the root page, start revealed. With `selfTest` off, everything is revealed.

| While hidden | Also hide |
|---|---|
| **Meaning** | The translation of **every ayah that contains the selected lemma**, not only the ayah of the selected word (for words without a root, such as مِن, only that ayah). See the veil below. The gloss under the selected word and under other visible words of the same lemma: "· · ·". The morph note. On the root page, when it was opened from this word's panel, the gloss of this lemma: "· · ·" |
| **Root** | Root note, link to the root page, dictionary word, forms |
| **Family** | Pattern, explanation, dictionary word, forms |

**Translation veil.** Keep the height of the hidden text so nothing jumps, and fill it: `sunken`, radius 12, from 4 above the text block to 8 below it, at least 44 high, as wide as the translation. Inside, 14 from the sides and on the first text line: "Translation hidden while you guess" (15 serif italic, `t3`) on the left, the link "Show" on the right. The whole veil is the target.

"Show" restores all hidden translations at once and nothing else, until another word is selected. When nothing is selected, or the sheet is closed, all translations and glosses are visible as the toggles say.

## 9. Screens

### 9.1 Breakpoints (window width)

| Name | Width | Structure |
|---|---|---|
| compact | below 600 | bottom bar, one column, word sheet |
| medium, narrow | 600 to 759 | rail; word panel as a bottom sheet, at most 560 wide, centred in the content area |
| medium | 760 to 999 | rail 72, content, word pane 344 |
| medium, wide | 1000 to 1279 | rail 72, content, word pane 384, hanging ayah numbers |
| expanded | 1280 and up | rail 72, list pane 272, content, word pane 404. In Read the list pane is there only from 1348, where at least 600 is left for the text; below that the list slides over, as from 1000 |

**Library and root page follow the width of their own column, not the window.** Below 600 of column width they use the phone arrangement, even on a tablet with the word pane open.

Panes are divided by 1px `divider` and scroll independently. The word pane is `surface`; the rest is `bg`. Resizing keeps the selected word, what is revealed and the reading place: the word that the first change of layout held on to, the selected one or the first of the top line, is held through all that follow, until the user scrolls, jumps or selects another word. So a window dragged narrow and wide again, or a font switched there and back, ends at the same line.

The shell keeps all screens clear of the system areas at the left and right (a phone on its side); a screen looks at the top and bottom insets only. A tab that is not showing keeps its size and is neither built nor laid out until it is shown again.

### 9.2 Per screen

| Screen | Phone 390 x 844 | Tablet 834 x 1194 | Tablet landscape 1194 x 834 | Desktop 1440 x 900 |
|---|---|---|---|---|
| **Read** | gutter 20 | reader 418, gutter 24; pane 344 | reader 738, gutter 36; pane 384 | surah list 272; reader 692, gutter 40; pane 404. On wider windows the text block, number column included, is at most 760 wide and centred, with the bar and the undo bar on its edges |
| **Surahs** | full page: back link, title, search, rows of 60 | same rows in a 344 pane that slides over the word pane | same, 384 | always open; rows of 56; current surah on `sunken` |
| **Revise start** | title at top, content centred, "Start" 20 above the bottom bar | block centred; "Start" 320 wide, 28 under the length control | same | same |
| **Flashcard** | rows, buttons at the bottom | rail stays; column max 880, side padding 48 | same; scrolls if needed | same |
| **Revise summary** | centred, buttons at the bottom | column max 350, buttons in a max 880 row | same | same |
| **Statistics** | back link "Revise", title; one column, gutter 20 | one column at most 560, centred, gutter 40 | at most 880, centred, gutter 48: block 1 across, under it two columns 40 apart, left 2 and 5, right 3 and 4. With the word pane open (738) as on the tablet | same; with the word pane open (964) still two columns |
| **Library** | title and Words / Roots on one line; search; two chip rows (status, then "Missing"); list | gutter 48, chips in one row. Tapping a word opens the 344 pane; the 418 wide list then has gutter 20 and two chip rows (`extras/library-tablet-pane.png`) | same, pane 384; the 738 wide list keeps gutter 48. The list is at most 760 wide, centred, here and on desktop (gutter at least 40) | 272 pane with title, Words / Roots, search and filters as 44 high rows; list in the middle with a 56 high header; word pane 404, always present |
| **Root page** | note left, letters right; one line of figures; groups stacked, heading above its rows | gutter 48; group heading in a 172 column, 28 gap, rows beside it. With the 344 pane open: phone arrangement, gutter 24, headings above their rows, note 20 / 27, letters 60 (`extras/root-tablet-pane.png`) | same, column max 760 centred | same, column max 760 centred; no word pane until a row is tapped |
| **Settings** (and the licences page) | gutter 20, title 10 from the top | column max 560, centred, gutter 40, title 20 from the top | same | same |

**Read** opens at `lastSurah`, `lastAyah`, and saves the top visible ayah when scrolling stops. A visit (16.3) leaves that place alone until he scrolls there, picks a surah or changes tab. The surah search also accepts "2:255".

**Surah row:** number, name over "The Cow · 286" (current one: "The Cow · ayah 3 of 286"), Arabic name.

**Revise start:** up to nine of the waiting words as Arabic (29, `t2`, centred, 22 apart), "9 words are ready", "About 3 minutes. Stop whenever you like, the rest will wait." (25 seconds a word, rounded up), length control, "Start". The length control offers "5 words", "10 words" and "All 9", leaving out lengths that are not below the total; with five words or fewer there is no control. It starts at 5 words the first time and at the last choice after that (or the nearest shorter length on offer). The minutes follow the selection: 5 words is "About 3 minutes". **The number is capped at 20.** With more than 20 waiting, the headline is "Some words are ready", the lengths are "5 words", "10 words", "20 words", there is no "All", and the total appears nowhere. When nothing is due but there are learning words: "Nothing is waiting", "The next word comes back in 1 day. You can still practise a few words." (`waitLabel` of the next word), "Practise". Practice takes the words not reviewed today first, soonest due, then the others, longest ago first. At the right end of the title row, on the title's baseline, the text link "Statistics" (44 to touch), in every state while a word is collected; it opens the Statistics page over Revise, as Settings opens the licences page, so there is no sixth tab. The summary does not link to it.

**Summary:** counts graded words only; skipped words are left out, and words marked remembered count as graded with every applicable flag. "9 words revised"; one line comparing with last time, shown only if something improved; three rows with mark and "7 of 9" (out of the words the flag applies to); up to four words that gained a flag, "meaning, new today" (`action` weight 400, `t2`) on the left and the lemma at 26 on the right, in rows of 52 or more (two lines of large text keep 4 above and below); "Another round" (only if words are left) and "Done". The line under each of the three rows is 2 high in the flag's hue over `divider`, as long as the share known, and grows once (6); the numbers stand still from the first frame, and each row stays 44 high. Under the words, 16 below, centred, `meta`, `t2`, 4 apart, each only when true: "3 words moved up a step." (graded words whose step went up; words marked remembered do not count), and "The next word comes back in 1 day." when "Another round" is not offered and a word is being learned.

The bottom padding is 30 on phone, so the buttons sit where the flashcard's buttons were.

**Statistics:** what the user has done and knows, from his own marks; nothing about what is waiting. Like the Library it follows the width of its own column: below 600 one column, 600 to 839 one column of at most 560, from 840 two. Blocks split by hairlines, 16 above and below, each with a section label; the last line is "All of this comes from what you marked yourself." (`meta`, `t3`). A word opens in the sheet or the pane, and back closes the word first. Numbers and dates come from the app's own formatters.
1. **In the Quran.** The share of the words of the Quran (77,429, a test counts them in the data) whose meaning the user knows (meaning on, or remembered): the number (`numeral`, the phone size on phone), "of the words of the Quran are words whose meaning you know." (`body` 400, `t2`), then "With the meaning of all your words it would be 6%. Counted by dictionary word." (`meta`, `t3`). From 10% rounded down ("28%"), below that one decimal rounded down ("4.2%"), above 0 but below 0.1 "under 0.1%". Beside the text 10 x 10 squares of 10 with 3 between, one for each percent, on `divider`: the known ones filled in `t2` in reading order, the last partly, and those up to the whole share with a 1.5 ring in `outline`. They go under the text where it would be narrower than 150, or at a text scale above 1.15 on a phone. With nothing known the number is the whole share and only the second sentence shows. It can fall after a miss; nothing says so.
2. **Last 4 weeks.** "You revised on 9 days" (`body`, `t1`) and "74 reviews" (`meta`, `t2`) over the 28 study days up to today (from 04:00 to 04:00). Bars 56 high at most, one slot a day, at most 14 wide, top corners 2, `t2`, at least 3 high; a day without reviews is empty. A 1px `border` base line from the first counted day, and a 2 high `gold` line under today. A tap on the chart (one target, at least 72 high) chooses the nearest counted day: its bar turns `t1` and the second line reads "30 December: 12 reviews"; the same bar again, or a tap outside, brings the total back. While counting began less than 28 days ago, "Counted since 2 January." (`meta`, `t3`). From 10 such reviews, "When a word came back on a later day, you knew all of it 17 of 20 times." (`sys`, `t2`). Screen readers hear "You revised on 9 of the last 28 days. 74 reviews."
3. **What you know.** Root, Family, Meaning: `single` mark, name, "25 of 45" (`sys`, `t2`), a 4 high line in the hue, at least 44 a row; of is the collected words the flag applies to, known those with it on. A row with none is left out.
4. **How firm your words are.** The five stages (13), always all five: name, a note (`meta`, `t3`: "new, or started again", "waits up to 3 days", "waits 1 or 2 weeks", "waits a month or more", "not asked any more"), the count, a 4 high `t2` line as long as the count is of the largest. They add up to the words collected.
5. **Worth another look.** Up to five learning words not known at least twice and on step 4 or below, the most often not known first: "Not all known, 3 of 5 times" (`meta`, `t2`) and the lemma with its mark, rows of 52 or more. No meaning: tapped, the word opens with its answers hidden, as in the reader, and its heading leads to the ayah. Left out when there is none.

**Library** filters: All, Learning, Remembered are single choice. Missing Root, Family, Meaning can be combined with each other and with status; they match learning words where the flag applies and is not set. Their small grey dash is the "not yet" mark. Default order is newest first. On phone the chips stay in place while the list scrolls. A tapped row takes the selected fill at once, also while its word loads. Where the word pane is not permanent (here and on the root page), back ends editing, then closes the pane, and only then leaves the page; the pane also has a cross (7.4). Esc closes the word at every width, also after it was opened by mouse or touch and after a visit to another tab (`WordHost` holds the focus while nothing else in the page does); while a note is edited, the first Esc saves the note.

The title keeps at least 12 from "Words / Roots". Where large text leaves it less room than it needs (beside the open pane, on the narrowest phones) it is set smaller, never cut.

**Library search** finds a word by its row (gloss, dictionary word, root letters), by any English word that glosses a real share of its places (16.2), and by its spellings in the Quran and of today, as in the Dictionary (16.2): "spend" finds "he spent", "village" "a town". Hamza forms, vowel marks and words like "to" and "he" do not matter. The order of the list stays. One or two Arabic letters find whole words and what the row shows; if that is nothing, they find the words with a spelling that begins with them, so that a word still being typed does not empty the list. Roots are found through their collected words in the same way, and by the root note. The search data (`QuranRepo.loadSearchIndex`) loads when the field is first focused or typed in, never at the start. Until it is there only the rows are searched, and an empty result shows no message. Then the search runs again, but not while the list is touched or moving, and in a scrolled list the row at the top edge stays in its place. If loading fails, the next letter tries again.

**Root page:** groups from `lemmasByFamily`: families ascending, then what is outside the ten families, then "Other nouns". Heading: roman numeral, pattern, short explanation, uses. "Outside the ten families" has the size of "Other nouns" and takes at most two lines, 28 apart, beside its pattern. Figures: "879 uses", "15 words", "4 collected", and "Root known" with its mark, or "Root not known yet" with a dash. They stay on one line: 18 apart, or 12 if needed, then "Root not known". Under the note (on phone in the full width under note and letters) "In the Quran: believed, a believer, faith" from `RootDictionary.summaryOf` (`meta`, `t3`, at most two lines); it is left out when the page was opened from a word whose meaning is still being guessed. The label over the note is "What this root means to you", beside wide roots "What it means to you".

**Settings**, in this order:
1. *Backup.* "Saved 2 minutes ago" with "Every change is saved on this phone by itself"; the path from `BackupStatus.path`, but only while the file is known to be there and up to date (`written`); "Export a copy", "Import". With `BackupStatus.error`: "The last backup did not work", then the error text and "Try again". The error may be "The backup folder does not answer. Use Export to save a copy.", from ten seconds after a step in that folder began until it ends. On the web: "Saved in this browser" and "Export a copy to keep it safe"; no path. If the last changes could not be saved, in place of the saved line: "Your last changes could not be saved", "The storage of this phone may be full. Export a copy, or they are lost when the app closes." (on the web "The browser does not allow it, or its storage is full.") and "Try again". If the app found damage at its start, above the saved line until "OK": "Your words were restored", "Your words were restored from the backup", "Some of your words or notes are damaged" or "Your saved words could not be read", with an explanation, "The damaged file is kept as …" and, if the backup was set aside as well, "The backup is kept as …". In the same place, if a backup has changes that no save ever had and it is not known why: "The backup has changes that are not here", "To add them, tap Import and pick this file. If you have imported it before, tap OK: words you removed since would come back." If the backup beside a sound save cannot be read, also when it is tried again: "The backup could not be read", "Your words here are safe, and a new backup takes its place. If something is missing, try Import with the old file." If there was no save and only the backup could not be read: the same title, "The app started without it. If words are missing, use Import with a copy you exported."; it goes by itself if it turns out later that there is no backup. If the save could not be read and no other copy either: "The app started without them. To bring them back, use Import with a copy you exported." Where the backup was set aside, both say "try Import with the old backup, or with a copy you exported": that file may have all the words. These notices and "Your saved words could not be read" also go with an import. For the first two the explanation is "The app could not open the last save, so it opened the one before it. Your last changes may be missing." and "The app could not open the last save, so it opened the backup. Your last changes may be missing." (texts: `recoveryText` in `backup_section.dart`). If the save had words that the dictionary had twice (13, "Words that were two"), in the same place until "OK", after any of the above: "Words listed more than once are now one" (for one, "A word listed more than once is now one"), "3 words were in the dictionary more than once and are now one each. Their marks and notes were put together." (for one, "1 word was in the dictionary more than once and is one word now. Its marks and notes were put together.") and "Your words from before are kept as …". If no copy could be made, the text ends "A copy of your words from before could not be kept." and no file is named. If the app comes across a backup it may not open, whatever the collection holds, until "OK" or an import: "There is a backup from an earlier install", "The app cannot open it by itself. To add its words, tap Import and pick this file. If you have imported it before, tap OK: words you removed since would come back.", and its path. Android can put an old save back after a new install, so the words that are there may not be all. While there are no words and no notes, in place of the saved line and the path: "Nothing to save yet", "Words you collect are saved by themselves." While no word is collected, also if there are notes, and unless an earlier backup is named above: "Used Iqra before? Tap Import and pick the newest mufradat-backup file. It is usually in Documents/Mufradat." (on the web "Used Iqra before? Tap Import and pick the file you exported."); after a new install Android does not let the app read the earlier backup by itself. A failed save is still told then. If there is a notice or a failed save, coming to Settings starts at the top of the page.
2. *Reading.* Switches: "Collect on tap" ("Tapping a word adds it to your words", on by default), "Translation", "Gloss under each word", "Guess first" ("Root, family and meaning start hidden").
3. *Appearance.* "Theme": System, Light, Dark. "Arabic font": Madinah, Amiri (3.2). "Arabic size": slider 80% to 160%. Under them a live line on `sunken`, the first four words of 2:2, in the font on screen and at the size of the reader. A font is used as soon as it is chosen; if it still has to load, the row shows the choice at once and the text changes when the font is there. The reading place stays. If the font cannot be loaded, the row goes back to the font on screen, with "That font could not be loaded." under it (`meta`, `t2`, announced to screen readers) until a font has been changed. The same line is there when the chosen font could not be opened at the start; the row then shows Amiri, and tapping "Madinah" tries again.
4. "The marks" (opens the key), "Text, fonts and licences".

**Text, fonts and licences:** first the sources of the text, among them "Word text for the Madinah font", "Quran.com, its QPC Hafs text". Then each font with what it is for and its licence in full, in the order KFGQPC Uthmanic Script HAFS, Amiri Quran, Mufradat Sans, Mufradat Serif. The first two say which name they have in Settings; Amiri Quran also says that roots, single letters and surah names are always in it.

Title to first section label 12; each section 16 above and 16 below its content; 8 between a section label and its first row; rows 48. "Arabic size" is `body` in `t1` like its neighbours, "100%" is 400 in `t2`. The page scrolls on phone.

### 9.3 Empty states

One sentence, at most one action, no picture. Centred, `rowTitle` in `t2`. The one addition is the pointer to Import while no word is collected; Settings then says how (9.2).

| Where | Text | Action |
|---|---|---|
| Library | "Words you collect while reading appear here." | "Open the reader"; under it, 24 lower, "Used Iqra before? Import your words in Settings." |
| Library, filter or search without result | "No words match." | "Clear filters" |
| Roots | "Roots appear here once you collect a word." | "Open the reader"; while no word is collected, the same line under it |
| Revise, nothing collected | "Collect a word while reading, and revise it here." If there are no words at all, also the line "Used Iqra before? Import your words in Settings." (`meta`; all of it is a link to Settings) | "Open the reader" |
| Word pane, nothing selected | "Tap a word to look at it and collect it." With "Collect on tap" off: "Tap a word to look at it. Hold it to collect it." | the marks key |
| Surah search | "No surah with that name." | |
| Statistics, no words | "Collect a word while reading. Your statistics start there." | "Open the reader" |
| Statistics, words but never a review | blocks 1 and 4; in place of 2 and 3 "Revise once, and your days and answers show here." (`sys`, `t2`) | |
| Statistics, reviews from before the log, or none in the last 28 days | all blocks; block 2 is its label and "Your days are counted from your next revision." | |

## 10. Copy

**The app's name** is اقرأ, in Latin letters Iqra. The phone's launcher says اقرأ, the web page is titled "اقرأ · Iqra" and English sentences say "Iqra". The names under which the words are kept are those of its first name and never change: the folder `Documents/Mufradat`, the files `mufradat….json`, `"app":"mufradat"` in them, the Android package and the font families.

**Family names and short explanations** (used in the panel, flashcard and root page): I "the plain verb" · II "to do it intensely, or make someone do it" · III "to do it with or towards someone" · IV "to cause / to make (causative)" · V "to do it to oneself, step by step" · VI "to do it to one another" · VII "it happens to the subject" · VIII "to do for oneself (reflexive)" · IX "to take on a colour or trait" · X "to seek it or ask for it". Patterns come from `FamilyInfo.perfect`. Verbs on another pattern, all rare, get no number: they are "Outside the ten families" (`FamilyInfo.isOutside`), with "a four-letter pattern" (وَسْوَسَ, اطْمَأَنَّ, and also اشْمَأَزَّ, مُهَيْمِن and مُصَيْطِر, which the corpus lists under three letters) or "a rare pattern for colours" (مُدْهامَّتان). That family can be marked as known like the others.

**An entry with two families.** The corpus sometimes puts places of another verb of the root into one entry: رَأَى holds four places of أَرَى, "he showed". The entry keeps the family of the form it shows, and says "4 places are family IV" (`lemmaOtherFamilies`) on the root page, after the kind, and in the places header. It also puts a few nouns into the entry of a verb: أَوْفَىٰ "more faithful" (9:111, 53:41), أَرْبَىٰ "more numerous" (16:92) and أَحْصَىٰ (18:12). Those entries say "2 places are nouns" or "1 place is a noun". `Lemma.formAt(loc)` gives the family of one place, 0 for such a noun; use it wherever a single place is described, with "No verb family" (`noFamily`) for 0. What is about the dictionary word stays with the family of its entry: the marks, the counts and filters of the Library, the groups of the root page. The gloss of an entry, and the first place it opens at, come from the places of its own family. Two entries for the same verb would say "listed twice", or "also under family IV" where their families differ (`lemmaTwinNote`); no two entries of the data are such (13).

**Notes when empty:** "Add what this root means", "Add how it morphed", and for words without a root "Add a note". On a flashcard an empty root note is "Add a note" beside the letters (7.6).

**Library filter group:** "Missing" at every width.

**Undo bar:** "Collected يُوقِنُونَ", "Marked remembered", "Back to learning" (after clearing a flag on a remembered word), "Removed from your words". The same bar without "Undo" confirms an import: "Imported 214 words".

**Standing messages** (7.5), each with "Details": "Your words were restored from a backup copy." It is said for both copies; Settings says which one it was. If damage was found but nothing was restored: "Some of your words or notes are damaged." or "Your saved words could not be read." If the backup had changes that no save ever had and was set aside: "The backup has changes that are not here." If the backup could not be read: "The backup could not be read." If words that the save had twice are one now: "Words listed more than once are now one." (for one, "A word listed more than once is now one."). After a failed save: "Your last changes could not be saved."

**Dialogs**
- Remove a word: "Remove this word?" / "Its flags and your note on how it morphed will be deleted. The root note stays." / "Keep", "Remove" (`danger`).
- Import (shown after the file is chosen and checked, before anything is written): "Import 214 words?" / "They are added to your words. Where both have a word, the newer one is kept. Where the notes differ, both are kept." / "Cancel", "Import". That goes for the notes on a word, a root and a family: the newer text comes first, with a blank line between; a text that holds the other already is kept alone. A text link "Replace everything instead" leads to: "Replace all your words?" / "The 14 words on this phone will be deleted." / "Cancel", "Replace" (`danger`).
- Import failed: "This file is not an Iqra backup." / "OK".
- End session: no question. What was graded is saved.

Write "×" (U+00D7) after counts, " · " between facts, and sentence case everywhere. No exclamation marks.

## 11. Large text and long content

- **System text scaling:** Latin text follows it up to 1.3 (`MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3)`). Arabic follows only the app's own slider. Fixed row heights grow by the same factor.
- At scale above 1.15 on phone, the know rows drop the label column: label above the answer, toggle still on the right.
- Reader at 160% with glosses on: `extras/reader-phone-largest.png`. At 80%: `extras/reader-phone-smallest.png`.
- Glosses and notes wrap in the panel; list rows cut with an ellipsis.

## 12. CSS to Flutter

| In the mockups | In Flutter |
|---|---|
| `line-height: normal` with negative margins on Arabic | `TextPainter` without `height`, placed by baseline (4.3) |
| `.ui` Arabic | `TextStyle(height: 2.0)`; nothing else needed |
| `line-height` on Latin text | `height: line / size` with `leadingDistribution: TextLeadingDistribution.even` |
| `text-wrap: balance` on short centred texts and glosses | not available: lay out with `TextPainter`, narrow the width until the line count would grow |
| 1px lines | `BorderSide(width: 1)`; do not use width 0 |
| Selected segment `box-shadow: 0 0 0 1px` | `Border.all(width: 1)` |
| `position: absolute` hidden translation | `Stack` with the real text in `Visibility(maintainSize: true, maintainAnimation: true, maintainState: true)`, excluded from semantics |
| Grid columns | `Row` with `SizedBox` for fixed columns and `Expanded` for the flexible one |

## 13. Link to the code in `lib/core`

- State: `UserStore.watch(lemma)` gives a `WordMark`. `status == none && familiarRoot` is the hollow pill; `rootApplicable` and `familyApplicable` give the empty slots.
- Actions: `collect`, `setFlag` (collects if needed), `setRemembered` (also sets all flags that apply), `remove`, `grade`, `setNote`, `setRootNote`, `setFamilyNote`. `setFlag(…, false)` on a remembered word puts it back to learning, due now.
- **Undo must restore the whole earlier record.** `setRemembered(lemma, false)` is not enough: `setRemembered(true)` has already overwritten the flags. The store needs a way to put back a `WordEntry`.
- **Import must be split in two.** `importBackup` picks the file, writes it and returns the count in one call, so the dialog in section 10 cannot be shown in between. Replace it with `pickBackup()`, which picks, parses and validates the file and returns its contents with the word count, or null if cancelled, without writing; and `applyBackup(contents, merge: ...)`, which imports and flushes. An invalid file throws in the first call.
- **"Collect on tap"** and the last chosen session length need new fields in `Settings`: `collectOnTap` (default true) and `sessionLength` (default 5).
- **Session:** take the queue once at the start with `sessionQueue(limit: chosen length)`; "Skip" calls nothing in the store. Note that `limit` stops at 20 by default, which is also the cap in 9.2.
- **"Last time"** on the flashcard needs the flags from before grading: read them when the card opens. So do the why line and the step line: `ReviseCard` keeps the schedule and the reason from when it came up (`sched`, `why`).
- **Stages** (`lib/core/word_stage.dart`, derived, never saved): the first that holds of Remembered (`status`), Starting (`sched.reviews == 0`), Fresh (`box` 0 to 2), Settling (3 or 4), Firm (5 to 8). The step is `sched.box`. A miss lowers it by two and the word comes back in 10 minutes whatever its stage, so a stage never promises a return date; the return line does. "Firm" is earned by reviews, "Remembered" is the user's word, and no word becomes Remembered by itself. `cardWhy` gives the reason of the why line, `calendarDays` the days between two moments whatever summer time does.
- **The review log** (`lib/core/review_log.dart`, saved as `reviewLog` beside the words). Written only in `UserStore.grade`; Skip, "Mark remembered", flags set by hand and undo write nothing. Per study day (the date of the moment 4 hours earlier, `studyDayOf`): `reviews`, every graded card; `later`, those whose word was last reviewed on an earlier study day; `laterKnown`, those of them with every applicable flag known. Per word (`Lemma.key`): the five newest answers, each its time in seconds and the three flags. Nothing else: no goal, no time spent, no session list. Every run counts in a row of its own, so two copies (tabs, backup, import) are put together by taking the higher count of each row, and never double or lose a review; about 400 days are kept. A bad entry is left out and is no damage; an empty log is not written, and an older build may drop the log without harm to a word. It is part of `store.changes`. The screens read `reviewDays(last: 28)`, `firstReviewDay` and `lastAnswers(lemma)`.
- List rows show `Lemma.gloss` as it is in the lexicon ("believed", "he spent"): the gloss of a place where the word stands in its dictionary form, if the Quran has one. Names have a capital in every gloss ("Musa", "Hell"); words the translation writes with a capital out of reverence or at the start of a sentence do not ("a book", "he said"). Panel and flashcard show the gloss of the word in its ayah ("believe"). The gloss has a sense the word has at many of its places, at least half as many as its most frequent one: حَبْل is "a rope", not "jugular vein" (50:16). A passive does not speak for a verb shown as active. A noun is shown without the English of what is attached to it in the ayah: عَصا is "staff", not "with your staff", and "any" and "surely" go too. A verb loses the persons of the verse its gloss is from: فَتَحَ is "opened", not "we opened", and دَلَّ "direct", not "direct you"; only "he" stays, the person a verb is shown in, and "humble themselves" is "humble oneself". The build stops at a verb that keeps another. A verb the Quran has only in the passive (58 of them) is shown in the active and has an active meaning: أَشْرَبَ is "make drink", and "they were made to drink" at its place. A word shown in the singular has the meaning of one, also where all its places are plurals (مُنافِق, "a hypocrite"; مُقْسِط, "one who acts justly"; صائِمَة, "a woman who fasts"); nouns of a kind, and plurals without a singular in the Quran, keep that of many (نَخْل, "date-palms"). Two senses stand side by side, with a semicolon where they are far apart: غُرْفَة is "a high dwelling; a handful scooped up". Some glosses are set by hand in `tool/meanings.py`: `BY_HAND` picks one of those the word has in the Quran; `IN_OUR_WORDS` has a wording of our own, the plain dictionary sense, for words whose glosses all belong to a neighbour or are cut (ف is "so, then", not "they"). The build stops if an entry stands in the wrong one of the two, and prints the words whose gloss stands for less than one place in five.
- **Corrected data.** `tool/morphology.py` corrects the grammar tags of about 315 verbs (voice, tense, person, mood, family), about 250 other pieces and the case of about 795 nouns, the family of 49 nouns, the gender or number of 38 words, and the entry of some places (for those of build 1.0.0+9 see the next point): 7:22 فَدَلَّىٰهُمَا is a word of its own (دَلَّى, root دلو; since build 1.0.0+3), and so is أَدْعِيَآءَكُمْ, "adopted sons", in 33:4 and 33:37 (دَعِيّ, not دُعاء). `tool/spelling.py` parts two more (`APART`): هَوَآء in 14:43, and بُنَىَّ, "my little son", at its six places. The three entries that build 1.0.0+4 added are بُنَيّ, هَوَآء and دَعِيّ. A new entry comes after all words of the earlier builds, so none of those moves. 9:37 يُضَلُّ is the passive of أَضَلَّ and 53:51 أَبْقَىٰ the perfect of family IV, though the corpus files both under family I; يُسْقَوْنَ (76:17, 83:25) is the passive of سَقَى and of أَسْقَى alike and is left as the corpus has it. 19:32 بِوَٰلِدَتِى, "to my mother", is a place of وَالِدَة, not of وَالِد. A card of the old entry that was saved at such a place opens at its next one. Five more places went to the word they are: فَرِجَالًا in 2:239 and رِجَالًا in 22:27 are "on foot" (رَجِل), not "men"; أَسْفَارِنَا in 34:19 is "our journeys" (سَفَر), not "books"; بِٱلسُّوقِ in 38:33 and سُوقِهِۦ in 48:29 are the plural of ساق, "a leg, a stem", not "a market". Seven وَ that only join or begin a sentence are a conjunction or a resumption particle, not the circumstantial "while" of the corpus: 4:21 وَكَيْفَ (the "while" of that ayah is the later وَقَدْ), 4:97 وَسَآءَتْ, 4:103 وَعَلَىٰ جُنُوبِكُمْ, 4:151 وَأَعْتَدْنَا, 4:173 وَلَا يَجِدُونَ, 5:13 وَنَسُوا۟ and 5:72 وَمَأْوَىٰهُ. The second half of a number from eleven to nineteen (عَشَرَ, عَشْرَةَ) is built and has no case; the first half has the case of its place (74:30 تِسْعَةَ عَشَرَ, nominative). The other pieces are mostly لا (negative or prohibition, by place), and مَن and ما (relative, conditional or question). The nouns are duals and plurals in ي that the corpus calls nominative (بَيْنَ يَدَيْهِ), nouns that are called with what they belong to (يَـٰقَوْمِ), which are accusative, and, mostly in surahs 9 to 57, words whose ending leaves the case open, where the corpus put one without looking at the sentence: ٱلسَّمَـٰوَٰتِ in خَلَقَ ٱلسَّمَـٰوَٰتِ (accusative), هَادٍ in 13:7 (nominative), and words in a long a, with "my" or without tanween. A kasra is not always a genitive: مَـَٔابِ in 13:36, صَالِ in 37:163 and ٱلْجَوَارِ in 42:32 are nominatives that have lost a ya. Eight words with "my" whose ya the mushaf leaves out have a piece for it, like the others of the kind (وَنُذُرِ, "and My warnings", six times in surah 54, مَـَٔابِ and وَعِيدِ in 50:14). Some plurals had no tag that says so and showed as singular (وَٱلْبُدْنَ, ٱلْأَعْجَمِينَ, شَتَّىٰ). The corpus has "masculine" for many feminines that do not show it; `GENDERS` corrects those that end in the feminine alif (دَعْوَىٰ, نَجْوَىٰ, تَقْوَىٰ) or that the Quran itself treats as feminine (عَصا, حَرْب, ساق, عِير), and نَبات and وِزْر, which are masculine. رُبَّ in رُبَمَا (15:2) is a preposition and has no case. وَأَقْنَىٰ in 53:48 is a verb, not a noun, and its entry too. Two words are cut elsewhere than in the corpus: كِتَـٰبِيَهْ in 69:25 has "my", and يَـٰصَـٰحِبَىِ in 12:39 and 12:41 is a dual without it. So Voice, Tense, Mood, Case, Number, Gender, Family and Kind may differ from corpus.quran.com. The build compares every imperfect with its ending and with the particle before it, and the case of every noun with its ending and with some words before it (a preposition, إِنَّ, بَيْن, ءَالِ), and stops at one that does not fit; places that grammarians read both ways are as the corpus has them. `tool/case_checks.py` goes on from there, for the words whose ending leaves the case open. It compares an adjective with its noun, a noun joined by وَ with the one before it, the second of two nouns that belong together, the noun after a preposition, after إِنَّ or كَانَ and after a verb that already has its subject, and phrases that stand at several places of the Quran word for word. A report is no proof: the place is read, and is then either corrected (`CASES_READ` in `tool/morphology.py`, one line for each place) or written down as rightly different (`RIGHT` in `tool/case_checks.py`, with the reason). The build stops at a report that is neither. It also reports a genitive in a kasra that nothing asks for, where the word may have lost a ya. The rules settle 3,729 of the 5,922 nouns with an open ending; the others rest on reading alone. Every noun of surahs 9 to 58 whose ending hides the case was read once more in its ayah by itself. A verb with the nūn of emphasis has the mood `EMPH`, and no imperfect in "Forms in the Quran" is taken from it: نَصْبِرَ of لَنَصْبِرَنَّ is no form of its own. 20 verbs would show none for that reason or a similar one: 17 stand only with that nūn, نازَعَ only so in the plural (22:67), رَقِيَ only in the 2nd person after أَوْ, "or until" (17:93 تَرْقَىٰ, a subjunctive), and غَنِيَ, "dwell", only in the jussive after لَمْ (10:24 تَغْنَ, يَغْنَى). Their imperfect is given by hand in `IMPERFECTS` of `tool/verb_citation.py`: the form of that place with the person and the ending of a dictionary (أُصَلِّبَنَّكُمْ, يُصَلِّبُ). The build compares each with its place. An imperfect that is missing for another reason stays missing. The build stops at a participle or verbal noun of families II to X that has no family and is not on a list of exceptions (`tool/noun_family.py`).
- **Places of another word.** The corpus files some places under a word of the same root that they are not: أَرْبَعِينَ, "forty", under أَرْبَع, أَغْلَـٰل, "iron collars", under غِلّ, "rancor", يَغْنَوْا۟, "they had lived", under أَغْنَى. Since build 1.0.0+9 they are under the word they are (`PARTED_NOUNS` and `PARTED_VERBS` in `tool/morphology.py`, one line for each word, with its places). Most of these words had no entry; they are the last 24 of the dictionary, in the order they were added (`PARTED_ENTRIES`, which the build holds against the entries it makes): one added later comes after them, wherever its places are. No key went and none has another meaning: the word that the places were under keeps its entry with the other places, and its gloss is that of those (بَعُدَ "was far", and no longer "perished" too). The numbers in the table are surah, ayah and word.

  | Was under | Is under | Places |
  |---|---|---|
  | أَرْبَع, "four" | أَرْبَعِين, "forty" | 2:51:4, 5:26:5, 7:142:10, 46:15:19 |
  | هَوَى, "fall, go down; incline" | هَوِيَ, "desire" | 2:87:22, 5:70:14, 53:23:19 |
  | هُود, "Hud" | هائِد, "a Jew" | 2:111:8, 2:135:3, 2:140:10 |
  | قائِم, "standing" | قِيام, "standing; a means of support" | 4:5:9, 5:97:6, 51:45:4 |
  | أَغْنَى, "avail; enrich" | غَنِيَ, "dwell, flourish" | 7:92:6, 10:24:37, 11:68:3, 11:95:3 |
  | ثَلاث, "three" | ثَلاثِين, "thirty" | 7:142:3, 46:15:12 |
  | سَبْع, "seven" | سَبْعِين, "seventy" | 7:155:4, 9:80:10, 69:32:5 |
  | غِلّ, "rancor" | غُلّ, "a shackle, an iron collar" | 7:157:27, 13:5:17, 34:33:24, 36:8:5, 40:71:2, 76:4:5 |
  | حَصِرَ, "be constricted, be reluctant" | حَصَرَ, "besiege" | 9:5:10 |
  | فَرَقَ, "parted" | فَرِقَ, "be afraid" | 9:56:10 |
  | بَعُدَ, "was far" | بَعِدَ, "perish" | 11:95:9 |
  | شِعْر, "poetry" | شَعْر, "hair" | 16:80:21 |
  | ثانِي, "the second" | ثانٍ, "twisting, turning away" | 22:9:1 |
  | شُحّ, "stinginess" | شَحِيح, "stingy, miserly" | 33:19:1, 33:19:22 |
  | تِسْع, "nine" | تِسْعُون, "ninety" | 38:23:6 |
  | خَصِيم, "an opponent" | خِصام, "dispute, argument" | 43:18:7 |
  | حُلُم, "a dream; puberty" | حِلْم, "the mind, reason" | 52:32:3 |
  | هَوَى, "fall, go down; incline" | أَهْوَى, "he overthrew" | 53:53:2 |
  | آنِيَة, "boiling" | إِناء, "a vessel" | 76:15:3 |
  | نَصَبَ, "set up, fix" | نَصِبَ, "toil, strive" | 94:7:3 |
  | مَثَل, "example" | مِثْل, "like" (was there) | 6:38:12, 6:160:6, 7:194:8, 47:10:16, 47:38:29, 56:23:1, 56:61:4, 76:28:8 |
  | أَظْهَرَ, "to make prevail; to reveal" | تَظاهَرَ, "support one another" (was there) | 28:48:22 |
  | تَقِيّ, "righteous" | تُقاة, "caution, fear" (was there) | 3:102:7 |
  | حَفِيظ, "a guardian" | حافِظ, "guardian" (was there) | 6:61:7 |
  | تَمارَى, "doubt" | مارَى, "argue" (was there) | 42:18:17, 53:12:1 |
  | كَبُرَ, "is great, is hard to bear" | كَبِرَ, "grow up" | 4:6:19 |
  | لَبَسَ, "mix" | لَبِسَ, "wear" | 16:14:12, 18:31:15, 35:12:19, 44:53:1 |
  | بَلَا, "tests" | بَلِيَ, "decay, wear out" | 20:120:13 |
  | حَرام, "sacred" | حَرَم, "a sanctuary" | 28:57:12, 29:67:5 |
  | سُجُود, "the prostration" | ساجِد, "prostrating" (was there) | 2:125:22, 22:26:16 |
  | لَيْل, "night" | لَيْلَة, "night" (was there) | 19:10:12, 34:18:15, 69:7:4, 89:2:1 |

  What was collected at such a place was saved as the old word, and it stays that word, with its marks and notes: the app cannot know which of the two was meant. Its card opens at another place of the old word, the place saved is kept in the record, and the new word is there to be collected (`test/parted_words_test.dart`). Who had "rancor" from 13:5 sees غِلّ with the ayah 7:43. The kind, family, gender and number of a place are those of its new word, so هُودًا in 2:111 is "a Jew", the plural of هائِد, and no name.
- **The word shown and the word saved.** `Lemma.text` is the word as it stands alone; `Lemma.key`, under which it is saved, is the word and root of the corpus and never changes. For verbs the two differ where the corpus has another form than the perfect (`tool/verb_citation.py`). For 114 nouns and particles `tool/spelling.py` says what to show, because the corpus filed them under a stump: a singular made from a plural (ظُلْمَة, not ظُلُمَة), ة before a pronoun (عِبادَة, not عِبادَت), a plural or dual cut before a noun (ناسِك, كَفّ, ظالِم, not ظالِمِي), a hamza on the seat of an ending (قِثّاء), a ya without its dots (خِزْي). A word on a weak letter that the corpus gives without it is shown indefinite, with tanween: هادٍ, داعٍ, قاضٍ. مُغِيرَة (100:3) stands under غور, though its key says غير. هَوَآء, "empty", of 14:43 is a word of its own; the other places of its old entry are هَوًى, "desire", with the plural أَهْواء. A search finds a word by the spelling shown, by the one of the corpus, and قاضٍ also as قاضي. ابْن, "a son", with its plural بَنُون, and بُنَيّ, "a little son", are two words. A new spelling or root goes into `SHOWN` and `ROOTS`, and `test/support/lemma_keys.txt` and `test/support/saves/` (files written by the earlier builds) prove that no saved word is lost. A word that the corpus lists twice, or three times, is one entry under one of its keys, with all the places, and so is a plural or a dual with its singular: أَصْحاب is in صاحِب, رِجال in رَجُل, بَنُون in ابْن (`tool/twins.py`, 84 words). The entry is shown in the singular, and its places show the plural. The 92 keys that went are `moved` in the lexicon, each with the key that stays (`test/support/moved_keys.txt`), and `QuranRepo.currentKey` leads a saved one to it.
- **Known limits of the entries.** One entry is one word with its plurals, not a whole root: كِتاب and كاتِب stay two. Feminines are words of their own (صاحِبَة beside صاحِب), and so are أَبَوان, "parents", and nouns of a kind, which are no plurals (شَجَر beside شَجَرَة, نَخْل and نَخِيل beside نَخْلَة). Some plurals stay apart too: قُدُور, "cooking pots", حُجُور, رُجُوم, مَرافِق, "elbows", and حِداد, "sharp", whose singular is not the entry of the root that looks like it, and مَثانِي, مَعاذِير, أَعْجَمِين, مَراضِع, عَمَد, دِهان and قُعُود, whose singular is disputed or not certain. بادِي of 11:27 (بَادِىَ ٱلرَّأْىِ, "apparent") is not the same word as بادٍ. 47:23 وَأَعْمَىٰٓ أَبْصَـٰرَهُمْ, "and blinded their sight", is of family IV but stays under عَمِيَ: its own entry would have the key of أَعْمَى, "blind".
  - Two words that look alike and have the same root are one entry, because the app would say that they are "listed twice": بَعْل is "a husband" and the idol Baal (37:125), صالِح "righteous" and the prophet, and صَدَّ "hinder" and صَدَّ يَصِدُّ "raise an outcry" (43:57 يَصِدُّونَ, with the kasra of Hafs; some read it as the same verb in another dialect).
  - Places that may be another word and were left, because the dictionaries or the readers differ: ٱلْخِصَامِ (2:204) in خَصِيم, a plural or a verbal noun; عُلَمَـٰٓؤُا۟ (26:197, 35:28) in عَلِيم, or of عالِم; أَثْقَال (16:7, 29:13, 99:2) in ثَقَل, or of ثِقْل; طِبَاقًا (67:3, 71:15) in طَبَق, or a verbal noun of III. ٱلْقَوَٰعِدُ in 24:60, "women past childbearing", stays in the entry of "foundations", whose gloss says both.
  - Looked at and left as the corpus has them: ثَيِّبَة (which singular is meant is not certain), duals that stand for themselves (ثَقَلانِ), هُزُو and كُفُو, and two families on which grammarians may differ: لِزام (none, or III) and يُنزَفُونَ in 37:47 (IV, or I). The rules of the build settle about three of five nouns whose ending hides the case; the others were read place by place, so a slip there would not stop the build. Those others, 2,192 without تُقَاتِهِۦ in 3:102 (a genitive, which a rule settled until the word was a verbal noun), were held against two books of iʿrāb, الجدول في إعراب القرآن and إعراب القرآن of الدعّاس (`tool/case_reference.py`). A book states the case of the data for 1,537, of which a sample was read; 154 are أَيّ in a call, where the data and the books only name one thing differently; the other 501 were read with the texts of the books open, and 456 are right as they are, 44 can be read two ways and stay, and one was corrected (74:30 تِسْعَةَ). The case of the data is that of the place, not the vowel that shows: a called word is mostly accusative (a single called name may have the case of its ending), as is the noun of a لا that denies a whole kind; a noun after an extra preposition is genitive; a built word has the case of its place. Grammarians read these places in two ways, and the app shows one of them: 2:211 كَمْ, 3:17 the five words from ٱلصَّـٰبِرِينَ to وَٱلْمُسْتَغْفِرِينَ, 3:124 مُنزَلِينَ, 3:134 وَٱلْعَافِينَ, 4:11 أَيُّهُمْ, 5:5 مُتَّخِذِىٓ, 6:69 ذِكْرَىٰ, 7:2 وَذِكْرَىٰ, 7:4 وَكَم, 10:61 أَصْغَرَ and أَكْبَرَ, 11:13 مُفْتَرَيَـٰتٍ, 11:22, 16:23, 16:62 and 16:109 جَرَمَ, 11:41 مَجْر۪ىٰهَا and مُرْسَىٰهَا, 11:71 يَعْقُوبَ, 12:31 and 12:51 حَـٰشَ, 13:29 طُوبَىٰ, 15:43, 15:59 and 32:13 أَجْمَعِينَ, 16:102 وَهُدًى وَبُشْرَىٰ, 17:101 بَيِّنَـٰتٍ, 18:19 أَيُّهَآ, 18:25 سِنِينَ, 18:59 ٱلْقُرَىٰٓ, 20:23 and 53:18 ٱلْكُبْرَىٰ, 20:53 شَتَّىٰ, 20:71 أَيُّنَآ, 21:15 دَعْوَىٰهُمْ, 22:45 فَكَأَيِّن, 26:209 ذِكْرَىٰ, 27:2 هُدًى وَبُشْرَىٰ, 28:38 غَيْرِى, 30:10 ٱلسُّوٓأَىٰٓ, 33:53 مُسْتَـْٔنِسِينَ, 34:52, 44:13, 47:18 and 89:23 أَنَّىٰ, 38:23 أَخِى, 38:46 ذِكْرَى, 39:68 أُخْرَىٰ, 46:12 وَبُشْرَىٰ, 48:21 وَأُخْرَىٰ, 58:7 أَدْنَىٰ, 69:47 حَـٰجِزِينَ, 72:23 وَرِسَـٰلَـٰتِهِۦ, 75:34 and 75:35 فَأَوْلَىٰ, and 18:12 أَحْصَىٰ as a comparative. Gender and number were not read through: only what was met is corrected, so a feminine without a sign of its own may still say "Masculine", and a broken plural "Singular". سِيمَا stays masculine, as the corpus has it. يَـٰٓأَيُّهَا and names that are called keep the case of the corpus.
- **Pieces.** The Breakdown shows the pieces of the corpus. A small ya inside one stands on the stroke that the mushaf gives it (نَّبِيِّـۧنَ), so that the piece stays joined.
- **Saving:** words and notes are saved 1.5 s after a change, settings and the reading place on their own after 0.8 s, the backup within 30 s; all of it at every pause. The writes of the words and the settings run one after another. What is done in the shared folder of the backup (the look at it, setting it aside, writing it, the search for one of an earlier install) runs beside them, also one after another. A file call there can take long or never return, and the words never wait for it, except for the first look and then 3 s at most. A second backup is never written while the first is on its way. `flush` waits for the words and the settings, and 3 s at most for the backup. `saveFailed` is true while the last changes are not saved; `notice` (until `dismissNotice()`) says what was found damaged at the start, and then that words were put together (9.2, Settings). The shell tells both wherever the user is (7.5). A start takes the save if it can be read. If not, it reads both other copies, the one before the save and the backup, and takes the one saved last (`savedAt`; the one before the save if they are equal). The backup is usually the newer one, so mostly nothing is lost. This start waits for the backup 12 s at most: it may be the only copy of the words. If it comes later, it is still taken, together with what was collected meanwhile. A damaged save, or a damaged copy before it, is set aside under a dated name before anything is written: first inside the private folder, then moved to the backup folder, for which the start waits 12 s at most. So is a backup, before the next one replaces it, if it cannot be read, if single records of the save are damaged, or if it clearly holds more words than the app has. Where nothing can be written beside the backup, it is written in place, and the old one is kept in the app's own folder until that is done. A full disk is no such case: the backup there stays as it is, under its own name, and the write is reported as failed. While Android names no shared folder (right after the phone was switched on, for example), nothing is written in its place and Settings shows no path, only that the backup did not work; every later write asks for the folder again.
- **Which copy is the last:** `savedAt` is the time, but always at least one more than before, so a clock that was set back does not matter. Copies of the same words have the same `savedAt`. A backup written while its changes are not in the app's own copy names that copy in `after`. A save made before the backup of this run could be read, or while the backup still has more, has `unseen`: a list with one entry for every start since the backup was last seen, the oldest first (the first and the last 29 of them). Each has the `savedAt` of the save that start had and what leads back to its words, notes on roots and notes on families: the old record of everything changed since, or null for what is new. `missed` marks a start that would have taken the backup had it been readable in time, `replaced` one whose words were replaced as a whole. So the next start knows every state the backup may have been written from, however many starts were cut short. Once the backup has been seen, the list goes. Build 1.0.0+4 wrote the `savedAt` of the save before as a plain number; that is still read, but nothing can be put together from it. A save is always later than a backup that was read, so a clock that was set back does not make it look older. After a damaged save `savedAt` skips a thousand, so that no other save gets the time of the lost one, which a backup may name in `after`.
- **Putting two sides together** (a backup that is ahead, two browser tabs, an import): what only one side has changed or removed since both were the same is taken from that side. A word changed on both sides is taken from the newer one, but its note from the side that changed it; notes that both have changed are joined. A word removed on one side and changed on the other stays; but where the other side only took one of the records of a word that was put together, adding nothing, the word is removed. An import does not know what both sides started from, so notes that differ are joined and removed words come back.
- **Words that were two.** The dictionary had 84 words under two or three keys, 38 until build 1.0.0+7 and, with the plurals, the others since 1.0.0+8; `QuranRepo.movedKeys` says which key stays for each that went. Wherever a document with words is read (the save, the backup, an imported file, another window, the states in `unseen`, each once it has been rebuilt), the records of one word are put together before anything else is done with them, and what is written has only keys that stay. A damaged record stays in `unreadable` as it was, and an unknown key where it was. The rule (`putTogether`): where some records are remembered and some still learning, the word follows the one that was changed last. If that is a learning one (a word put back into revision, or collected or worked on after its other entry was retired), the word is learning, and only its learning records have a say in the marks and the review record, so that it is in revision as it was and a mark that was taken off is not set again. Otherwise, also when both were changed at the same moment, it is remembered and has every mark that applies. Among the records that have a say, the leading one is the one reviewed last (never counts as never; at a tie the one changed last; at a tie again the one under the key that stays). A mark is set if the leading record has it, or if another has it and was changed after the leading one was last reviewed; if none was ever reviewed, every mark that any has. The review record is the leading one's, whole; if none was ever reviewed, the word is due on the earliest day of them. Places: those of the record changed last first, none twice, at most five. Notes: all of them, one that another holds only once, the one collected first on top. Collected at the earliest, changed at the latest. An imported file is put together first and then imported like any other. If the app's own save had two records of a word, it is first kept as it is, as `mufradat-before-merging-<day>.json` in private storage and then also in the backup folder, and Settings says so until OK. That is saved in the settings (`merged`) before the words are. An older copy that has only one of the records of a word, as it was, is not a backup with changes that are not here. Known limits: of a word that had three keys, a backup that is ahead and lacks one of its records can bring the word back if it was removed before that backup was read (the joined note of two records is no part of the note of three); if the settings cannot be saved at that start while the words can, the telling is lost at the next start, though the copy stays; in a browser the copy is an entry of the browser's storage, which the user cannot open as a file (Settings then says "kept in this browser as").
- **The backup is looked at once in every run:** a second after the start, or before the first save if that is earlier. If it is missing or out of date, it is written again. If its `after` names the save the app started from, or one of the starts in `unseen`, its changes are put together with those made since, removals too, as between two browser tabs. If it is newer without that (a save of an older version, a file put back by hand) it might bring back words the user removed: if it has a word or a note that is not here and was not in any of the states in `unseen` either, it is set aside and he is told. If everything in it is here or was here, it is an old copy, and nothing is said. That a backup is set aside and why is saved in the settings (`moving`) before the file is moved: if the app is killed then, the next start looks whether the file is there and tells him; if it was not moved, nothing is said until it is. No other backup is moved before that is known. If the look takes long, the words are saved without it, and it is decided in the same way once the backup has been read. A backup that could not be read is tried once more before the next one is written; only if that fails too is it set aside, and he is told. If there are backups in several folders, the one saved last counts, and one that was not looked at is never overwritten but moved aside. `UserStore.earlierBackup` is a file in the backup folder that this install may not write; the settings document keeps which one is done with (`earlierDone`).
- `UserStore.isEmpty` says whether there is nothing of the user's yet, no words and no notes; what this version cannot read counts as his.
- **Start:** `loadApp` reads the save, the Quran data and the last surah (`QuranRepo.load(firstSurah: …, arabicFont: …)`) side by side. With "Madinah" chosen this includes its text, parsed off the main thread, and its font, so the first frame already has the right font; with "Amiri" neither is read. If they cannot be read, the app stays in Amiri. After the first frame it calls `QuranRepo.warmUp()`, which loads the first place of every word. From then on `firstWordIfReady(lemma, tense: …)` answers at once; `firstWord` and `firstWordOfTense` wait for it. None of them loads a surah or `occ.json`.
- **Arabic font:** `AppData` follows `Settings.arabicFont` and hands the matching `QuranScript` down in `AppScope`. The old font stays on screen until the text and the file of the new one are there. If they cannot be read, the setting goes back.
- **Hidden pages:** screens follow the store with `VisibleBuilder` or `WhileVisible`, so they do no work while another tab or page is on top.

## 14. Check on a device

1. Marks in both themes at 80%, 100% and 160%, on 2:2 to 2:7, on a mid-range phone and on a 1x desktop browser.
2. Lines at 2:7 (deep word) and 2:61 (pause signs) are not clipped and do not touch the marks above. Select a word with a pause sign, and one with a sign beneath it: the highlight holds the first sign and clears the second.
3. Scrolling through 2:282 with glosses on, in profile mode: no frame above 16 ms.
4. Tapping مِن, لَا and هُمْ at 80%.
5. Fold or resize across 600, 760, 1000 and 1280 with a word selected, in Read, Library and the root page.
6. Edit a root note on a phone in the sheet and on a flashcard: the field stays above the keyboard.
7. Reveal a flashcard at every width: the ayah does not move, or on a small phone the card scrolls to the meaning.
8. Collect a word, press Home: `Documents/Mufradat/mufradat-backup.json` is new and no `.tmp` file is left beside it. Damage the private `mufradat.json` and start again: all words are back, also the one just collected, which only the backup has; a bar says so until "OK" in Settings, and Settings names the backup. Damage it again, delete the backup and start: the words come from `mufradat.json.bak`, the last ones may be missing, and Settings says "the one before it". Start several times without a change, also right after the phone was switched on: no new dated file appears beside the backup. Uninstall and install again: Settings, Revise and Library point to Import. Collect a word and wait half a minute: Settings names the backup of the earlier install until "OK" or an import.
9. The Madinah font, on a phone and in a browser, light and dark. Compare 2:1 to 2:7 and 2:255 with a printed Madinah mushaf: every mark sits on its letter, and there are no boxes, dotted circles or doubled rings around the ayah number. Look at the three open forms of tanween (2:2 هُدًى, 2:5, 2:7), the small letters (2:26, 2:255) and the pause signs.
10. In Madinah, the sajdah line at 22:18 and 13:15 at 360 wide: it runs over the right words. Where the text breaks inside it, it may reach into the gutter, and tiny gaps between words are the font's own.
11. In Madinah at 160% with glosses on, 2:2 to 2:7 and 2:61: no sign is cut off at the top of a line or touches the marks above, and glosses stay under their words.
12. Change "Arabic font" in the middle of 2:282 and go back to Read: the same ayah is at the top. The word panel, Library, Dictionary and a flashcard have the font too; roots and surah names stay in Amiri. Close the app and start it: the first frame has the chosen font, without a jump. On a slow phone, compare the start with "Madinah" and with "Amiri".
13. In a browser, choose "Amiri", reload, go offline and choose "Madinah": the row goes back to "Amiri" and says so. Online again, it works at the next tap. (If the browser has the font in its cache, clear that first.)
14. With TalkBack, "Arabic font" reads both choices and says which one is selected.

## 15. About the mockups

- Arabic, glosses, counts and grammar come from the app's data. Flags, notes, dates and session numbers are sample state. The brief lists 13 words for the root أ م ن; the lexicon has 14, and those add up to 879.
- The brief marks all three flags of ٱلْكِتَـٰبُ as known; the lexicon gives it no verb family, so Family does not apply there.
- In `revise-phone` and `revise-desktop` the user has already tapped Root and Family.
- Rebuild: `./shoot-all.sh [name filter]`.

| Extra | Shows |
|---|---|
| `reader-phone-collect`, `reader-phone-particle`, `reader-phone-sheet-full` | word just collected by a tap, with the undo bar; word without root or family; sheet at 92% |
| `reader-tablet-dark` | the same word not collected (after undo, or "Collect on tap" off), with "Collect word" |
| `reader-phone-pause` | selected word with a pause sign |
| `root-tablet-pane`, `library-tablet-pane` | word pane open beside a narrow column |
| `revise-front-tablet`, `revise-tablet` | front, and the answer just revealed with neutral buttons |
| `reader-phone-dense`, `-dense-dark` | nearly every word marked |
| `reader-phone-2-7` | deep word, 2:282, undo bar |
| `revise-front-phone`, `revise-front-long-phone`, `revise-na-phone`, `revise-summary-phone`, `revise-start-desktop` | the other Revise states |
| `roots-phone`, `surahs-phone`, `library-tablet`, `root-desktop` | the other lists |
| `*-dark` | word sheet, tablet, desktop, flashcard, library, root page, settings in dark |

## 16. Dictionary (added after the mockups)

There is no mockup for this section. Build it from this text, in the same language as the Library: lines not boxes, ink on paper, the same rows, fields and controls. It exists so the user can look any root up here instead of on corpus.quran.com.

### 16.1 Navigation

Five destinations, in this order: Read, Revise, Library, Dictionary, Settings. The bottom bar has five equal items. The rail has Read, Revise, Library and Dictionary from the top and Settings at the bottom, as before.

Dictionary icon (24 grid, stroke 1.6, same style as the others), a closed book:
`M6 4.5h10.5A1.5 1.5 0 0 1 18 6v13.5H7.5A1.5 1.5 0 0 1 6 18z`, `M6 18a1.5 1.5 0 0 1 1.5-1.5H18`, `M9.5 8.5h5M9.5 11.5h3`.

### 16.2 The dictionary screen

Every root of the Quran (1,651), from `RootDictionary.of(repo)`.

- **Header:** title "Dictionary". On the same line, right: the segmented control "A to Z" / "Most used" (as Words / Roots in the Library). Under it the search field, placeholder "Root, word or meaning".
- **Letter strip** (order A to Z, nothing typed): the 28 letters, right to left with أ at the right edge, in two rows of 14 spread over the column where 560 fits and the window is at least 560 high, otherwise in one row; each a 40 x 44 target, Arabic at 21 in `t2`. The letter whose section is at the top of the list is `t1` with a 2px `gold` line under it, as an "on" reader toggle. The single row scrolls sideways, by touch, mouse drag or wheel, and keeps the current letter in view. Tapping a letter jumps the list to that section. On phone the header, search and strip stay in place while the list scrolls.
- **Section row** (A to Z only): 52 high. Right: the letter at 26, its baseline 32 below the top. Left: "106 roots" (`meta`, `t3`). A 1px `border` line under it, as between family groups on the root page.
- **Root row:** exactly 68 high, `divider` under it, the geometry of a root page row (7.9): root letters, spaced, at 26 on the right with their baseline 33 below the top of the row; a `single` mark under them from 52 to 56. The mark is the root's state: a solid root bar when the root is known (`WordMark.familiarRoot` of any of its words), a dash when the user has collected words of this root but none has the root flag, nothing otherwise. Left, first line (`rowTitle`, one line, ellipsis): the user's root note in `t1` when there is one, otherwise `RootDictionary.summaryOf(root)` in `t2`. Second line (`meta`, `t3`): "879× · 14 words", and " · 4 collected" when the user has collected words of it. With larger text the Arabic and the mark move down by half of what the row grows.
- **Tap** a row: `AppNav.openRoot(root)`. Coming back restores the scroll position, the order and the search.
- **Most used:** the same rows without sections and without the letter strip, from `byFrequency`.
- **Search** (anything typed): no sections, no strip. Results from `RootDictionary.search(query, noteOf: store.rootNote)`, in the order it returns. It finds a root by its letters, any word in any form the Quran has, in the spelling of the Quran or of today, and any English word that glosses a real share of its places; vowel marks, hamza forms and words like "to" and "he" may be left out. Exact matches come first, then beginnings; within a rank the more frequent first, among beginnings roots before words without a root. The index loads with `loadSearch()` when the screen is first shown, and with it the first places (`QuranRepo.warmUp`); when it is done the search runs again, and until then an empty result shows neither a count nor a message. Above the list "12 roots · 1 word" (`meta`, `t3`). A cross at the right end of the field clears it (44 target).
  - **A real share** is one place in twenty, all inflections of the English word counted together, so "said" finds قَالَ and not a word that stands once next to it. A word with up to twenty places keeps all its glosses. For a frequent word three places are enough if no other entry has the English word at more than four times as many: "torment" finds عَذَاب, "yourself" نَفْس. Kept as well are the words of the gloss it shows, and an English word that no other entry has for a larger share, so everything in the glosses still finds something, and a few words by hand, so that "day of judgment" finds يَوْم (`KEPT`). The rule is `telling_words` in `tool/search_index.py`. How the app reads what was typed (hamza forms, prefixes, words that do not count, beginnings) is `SearchRules` in `search_index.dart`, for the Dictionary and the Library alike.
  - **The order of English results.** By how many places of the word have the meaning, all inflections of the typed word counted together. A word whose gloss is nothing but the typed word, in any form, counts four times, and is no mere beginning: "open" finds فَتَحَ, "we opened", before "wide open" and "apparent".
  - **What people type and the glosses do not say.** A small table (`_answers` in `search_index.dart`) names the words for "mosque", "village", "boat", "begin", and for common terms in Latin letters: "taqwa", "sabr", "zakat". It holds real translations only, because the row shows them: "a town, also “village”". Rules cover British spellings ("favour", "judgement", "recognise", "travelled"), and a form no gloss has is looked for by the word's other forms ("dogs", "teeth"). A form with a usual ending (-s, -ed, -ing) is looked for by its other forms even when a gloss has it, because the gloss of one word may have it while the places of many say it otherwise: "opening" finds جَيْب, "bosom, neck opening of a garment", and then فَتَحَ, "open", "opened". What has the form typed always comes before what has only another form of it: "goods" is عَرَض and بِضاعَة before the roots of "good", "evening" عَشِيّ, أَصِيل and أَمْسَى before لَو, "even if". A form of another word, as "was" and "being" are of "be" and "died" of "die", is looked for as that word only when no gloss has it: "being" is بَشَر, "a man", not كانَ. What is no word of the Quran, such as "widow" or "wudu", finds nothing.
  - **The order of Arabic results.** The letters of a root find that root first, unless all vowel signs or a letter such as إ or ة show that a word is meant, or the letters are far more often another word: لهم is "for them", not the root of أَلْهَمَ (`_Rank.rootShare`). Of several words spelled like the query the likeliest is first (`SearchRules.likelihood`). That is an estimate of how many places of the word are spelled so. The word, a verb also in its other tenses and the passive, is looked for inside what was typed; what stands before and after it must be what Arabic puts there (وَ, ٱلْ, an ending, a pronoun), and vowel signs, a doubled letter, tanween and the seat of a hamza count when they are typed. So عليهم finds عَلَى and not عالٍ, فَانٍ finds فانٍ and not إِنّ, and مَن and مِن, أَنَّ and إِنَّ, مَلِك and مَلَك each find their own word first. Stems that no rule makes are in `_otherStems`: irregular plurals (أَصْحاب of صاحِب) and a few others (بِسْم, أَيْدٍ, أَلَّا, يَذَّكَّرُ). A word written with just the letters typed goes before one that is so only without its hamza, unless that is some hundred times as likely (`_Rank.looseWordShare`): بدعا is بِدْعًا, not بِدُعاء, but ان stays إِنّ. Where no rule gets it right, a short table names the word for a spelling typed exactly so (`_writtenSo`: أولى, جزؤا, عم, صفا, غلا, and مَالِ, which is ما and the لِ of the next word; and امري, امرى and امروا, which are أَمْرِى, "my affair", and أُمِرُوٓا۟ typed without the hamza, not ٱمْرِئ, "a man", whose entry has more places since its three cases became one). Where a root has several words for what was typed with its signs, the row names the one that the Quran is known to write so: by its first place or the first of one of its tenses, or by a second table (`_namedSo`); this changes no order. Measured on the data: every one of the 21,281 spellings of the Quran, typed with its signs, finds the root or word of its own first. The row names another word for one, where the data files the place under a word that it may not be (يُسْقَوْنَ 83:25, section 13). Of the 14,805 spellings without signs, 31 find first a root or word that is not written so, and 58 one that is not written so at the most places: the letters of a root (نقص), or a far more frequent word (هاد, ومن).
  - **Several words.** A phrase that no word has as a whole is looked for word by word: "من ربهم" shows رَبّ, then مِن, and "mercy of the lord" the words for mercy and for lord. The best answer to each word is before the second best to any, and words with a root are before particles. In the Library all the words must fit, because there the search is a filter.
  - **English names.** The glosses write Musa, Ibrahim, Taurat. A short fixed table (`IN_ENGLISH` in `tool/names.py`) lets "Moses", "Abraham" and "Torah" find them as well. It serves the search only: "Musa, also “Moses”".
- **Root found through a word:** that word stands at 22 in `t2`, in the chosen font, 24 to the left of the root letters and on their baseline. Its gloss comes first, in `t1`, then up to two other glosses in `t2`, so the user sees why the root is listed. If the gloss lacks the English word he searched for: "he spent, also “spend”" in `t1`, without other glosses; a long gloss is shortened before that part is.
- **Word row** (a word without a root, only in a search): the geometry of a root row, with the word at 26 and its `sm` mark; its gloss in `t1`, then "77× · proper noun". Tap: `AppNav.openOccurrences(lemma)`.
- **Empty:** "No root or word matches." with the link "Clear search".
- **Keyboard:** "/" focuses the search; Up and Down move through rows, Enter opens, Esc clears the search.

| | Phone | Tablet | Tablet landscape | Desktop |
|---|---|---|---|---|
| **Dictionary** | gutter 20; title and control on one line; search; letter strip; list | gutter 48; list column max 760, centred | same | 272 pane with title, the two orders as 44 high rows, search, and the letters as a grid of seven columns, right to left, each 34 x 44; the list in the middle, column max 760 centred, with a 56 high header "1,651 roots" (or the result count) |

### 16.3 All places a word occurs

In the word panel's "Dictionary word" section (7.4, part 5), "537× in the Quran" becomes a text link when the count is above 1. It calls `AppNav.openOccurrences(lemma)`, which pushes `OccurrencesPage` inside the content area, as the root page is pushed. "1× in the Quran" is a link to the ayah in the reader where the heading has one (7.4, part 1).

- The header word and the line of Arabic in a place row follow the chosen font, each with its own text (3.2); surah names and root letters stay Amiri. The heights below hold for both fonts.
- **Header:** back link. Right: the dictionary word at 44 (36 on phone) with its mark 8 under it (`lg`, `sm` below 600), both right aligned to the column. Left, bottom aligned: its gloss (`rowTitle`), then "Verb · Family IV" and the spaced root letters at 17 (`meta`), then "537 places in the Quran" (`meta`, `t3`), and under it, where it applies, "4 places are family I" or "1 place is a noun" (section 10). The root letters open the root page.
- **Surah row:** 44 high. Left: "Al-Baqarah" (`body`) and " · 57" (`meta`, `t3`). Right: the Arabic surah name at 21. A 1px `border` line under it.
- **Place row:** exactly 88 high, `divider` under it. Right: one line of the ayah at 26, baseline 38 below the top: the word in `t1` with up to four neighbours in `t3`, as many before as after, more on the other side at the start or end of the ayah. Pause, sajda and section signs are left out (`QuranScript.plainTextOf`). Below 600: "2:3" (`meta`, weight 500, `t3`) and the word's gloss there (`rowTitle`) on the left, baseline at 73. From 600: both stand on the baseline of the Arabic, which takes at most 62% of the column, and under them the ayah's translation (`meta`, `t2`), one line, ellipsis, baseline at 74. A place of another family than the header names it quietly after its gloss: "Family I", or "No verb family" for a noun. No mark: every row is the same dictionary word.
- **Tap** a row: `AppNav.openInReader(loc)`. It opens a **visit**: a second reader on top of the page he came from, with "Back" in its bar (7.2). Back, by the link or the system, returns to the list, tab or word as he left it, and visits unwind one by one. Picking a surah or changing tab ends the visit: he now reads there.
- Rows ask for their ayah (`repo.ayahAt`) once the list moves slowly enough, and show only the reference until it arrives. Only this page loads `occ.json`. Heights are fixed, so nothing moves. The list is a `ListView.builder` over surah rows and place rows with known extents.
- Column max 760, centred, gutters as the Library.
