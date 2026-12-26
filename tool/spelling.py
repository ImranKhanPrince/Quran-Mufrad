"""How dictionary words other than verbs are shown, where the corpus has a stump.

The corpus files a noun under what is left of one of its places once prefixes
and endings are cut off: ظُلُمَة from the plural ظُلُمَات, عِبادَت from عِبَادَتِهِۦ, هاد from
هَادٍ. That text cannot be changed, because collected words are saved under it
(`Lemma.key`: the word of the corpus and its root). So the tables here say what
to show instead, and build_assets.py writes both. verb_citation.py does the same
for verbs.

Every entry was read beside the places of its word. Left as the corpus has them
are words that are right as they stand, however unusual: بِنْت, أُخْت and طاغُوت end in
ت, أَبَوان and قَوْسَيْن are whole duals, رَءُوف and مَسْئُول have an accepted hamza, قُرُبَة is a
reading of 9:99.

A word whose stump has a whole twin (أَمانَت beside أَمانَة) is still two entries, which
the app says beside each of them (lemmaTwinNote in lib/core/grammar.dart). So are one word
with and without the ya of the article's form (هادٍ, هادِي) and the three cases of
"a man" (امْرُؤ, امْرَأ, امْرِئ).
"""
import re
import unicodedata

# (word of the corpus, its root) -> the word to show.
SHOWN = {
    # Singulars made from a plural with a vowel of its own: ظُلُمَات, خُطُوَات, شَهَوَات
    # are the plurals of words with a letter at rest.
    ("ظُلُمَة", "ظلم"): "ظُلْمَة",
    ("خُطُوَة", "خطو"): "خُطْوَة",
    ("حُرُمَة", "حرم"): "حُرْمَة",
    ("شَهَوَة", "شهو"): "شَهْوَة",
    ("غَمَرَة", "غمر"): "غَمْرَة",
    ("هَمَزَة", "همز"): "هَمْزَة",
    ("حُجُرَة", "حجر"): "حُجْرَة",
    ("غُرُفَة", "غرف"): "غُرْفَة",

    # Words in ة that were cut before a pronoun, or that the mushaf writes with an
    # open ت before another noun (ٱمْرَأَتُ, فِطْرَتَ). Standing alone they have ة.
    ("أُمْنِيَّت", "مني"): "أُمْنِيَّة",
    ("تِلاوَت", "تلو"): "تِلاوَة",
    ("كِسْوَت", "كسو"): "كِسْوَة",
    ("بَقِيَّت", "بقي"): "بَقِيَّة",
    ("امْرَأَت", "مرأ"): "امْرَأَة",
    ("أَمانَت", "أمن"): "أَمانَة",
    ("أَسْلِحَت", "سلح"): "أَسْلِحَة",
    ("عِبادَت", "عبد"): "عِبادَة",
    ("حَسْرَت", "حسر"): "حَسْرَة",
    ("مَكانَت", "كون"): "مَكانَة",
    ("دِراسَت", "درس"): "دِراسَة",
    ("نُسْخَت", "نسخ"): "نُسْخَة",
    ("فِئَت", "فأي"): "فِئَة",
    ("وَلايَت", "ولي"): "وَلايَة",
    ("مُدَّت", "مدد"): "مُدَّة",
    ("عَشِيرَت", "عشر"): "عَشِيرَة",
    ("غَيابَت", "غيب"): "غَيابَة",
    ("إِقامَت", "قوم"): "إِقامَة",
    ("شاكِلَت", "شكل"): "شاكِلَة",
    ("سِيرَت", "سير"): "سِيرَة",
    ("لِحْيَت", "لحي"): "لِحْيَة",
    ("شِقْوَت", "شقو"): "شِقْوَة",
    ("فَعْلَت", "فعل"): "فَعْلَة",
    ("ابْنَت", "بني"): "ابْنَة",
    ("فِطْرَت", "فطر"): "فِطْرَة",
    ("مِنسَأَت", "نسأ"): "مِنسَأَة",
    ("ساحَت", "سوح"): "ساحَة",
    ("مَوْتَت", "موت"): "مَوْتَة",
    ("خَزَنَت", "خزن"): "خَزَنَة",
    ("وَقْعَت", "وقع"): "وَقْعَة",
    ("رِعايَت", "رعي"): "رِعايَة",
    ("مَعْصِيَت", "عصي"): "مَعْصِيَة",
    ("مانِعَت", "منع"): "مانِعَة",
    ("فَصِيلَت", "فصل"): "فَصِيلَة",
    ("جِمالَت", "جمل"): "جِمالَة",

    # Stumps that are no words, and words with a silent letter of the mushaf that
    # nothing marks as silent.
    ("رِب", "ربو"): "رِبا",  # رِّبًا of 30:39
    ("أَيْيد", "أيد"): "أَيْد",  # بِأَيْي۟دٍ of 51:47; ٱلْأَيْدِ of 38:17
    ("إِلاف", "ألف"): "إِيلاف",  # لِإِيلَٰفِ of 106:1, as this mushaf reads
    ("رَبّانِيِّن", "ربب"): "رَبّانِيّ",
    ("امْرُؤٌا", "مرأ"): "امْرُؤ",
    ("قَوارِيرا", "قرر"): "قَوارِير",
    ("مُحْى", "حيي"): "مُحْيِي",
    ("مَجْرى", "جري"): "مَجْرَى",
    ("مَوْءُدَة", "وأد"): "مَوْءُودَة",
    ("بَصطَة", "بسط"): "بَسْطَة",  # 7:69 is read with س, as 2:247 is written
    ("ه", ""): "ها",  # the "here!" of هَٰٓأَنتُمْ

    # Plurals cut before a noun or a pronoun: مُّلَٰقُوا۟ رَبِّهِمْ, نَاسِكُوهُ. Shown in the
    # singular; those that end in a weak letter as in the group after the next.
    ("مُلاقُوا", "لقي"): "مُلاقٍ",
    ("مُوَفُّو", "وفي"): "مُوَفٍّ",
    ("مُنَجُّو", "نجو"): "مُنَجٍّ",
    ("مُواقِعُو", "وقع"): "مُواقِع",
    ("ناسِكُو", "نسك"): "ناسِك",
    ("ناكِسُوا", "نكس"): "ناكِس",
    ("ذائِقُوا", "ذوق"): "ذائِق",
    ("صالُوا", "صلي"): "صالٍ",
    # The same where the ending is ي: ظَالِمِىٓ أَنفُسِهِمْ, عَابِرِى سَبِيلٍ.
    ("ظالِمِي", "ظلم"): "ظالِم",
    ("حاضِرِي", "حضر"): "حاضِر",
    ("رادِّي", "ردد"): "رادّ",
    ("مُهْلِكِي", "هلك"): "مُهْلِك",
    ("عابِرِي", "عبر"): "عابِر",
    ("مُحِلِّي", "حلل"): "مُحِلّ",
    ("مُقْنِعِي", "قنع"): "مُقْنِع",
    # With "my" at the end: بِّكِتَـٰبِى, يَـٰحَسْرَتَىٰ.
    ("كِتابِي", "كتب"): "كِتاب",
    ("حَسْرَتَى", "حسر"): "حَسْرَة",
    # Duals cut in the same way: نَعْلَيْكَ, كَفَّيْهِ, بِوَٰلِدَيْهِ.
    ("نَعْلَي", "نعل"): "نَعْل",
    ("كَفَّي", "كفف"): "كَفّ",
    ("والِدَي", "ولد"): "والِد",

    # A hamza on the seat that the ending of one place gave it: قِثَّآئِهَا, حَمَإٍ.
    ("مُسْتَهْزِء", "هزأ"): "مُسْتَهْزِئ",
    ("قِثّائ", "قثأ"): "قِثّاء",
    ("هَنِيئ", "هنأ"): "هَنِيء",
    ("مَرِيئ", "مرأ"): "مَرِيء",
    ("أَحِبّاؤ", "حبب"): "أَحِبّاء",
    ("مَلْجَإ", "لجأ"): "مَلْجَأ",
    ("حَمَإ", "حمأ"): "حَمَأ",
    ("مُبَرَّء", "برأ"): "مُبَرَّأ",
    ("سَبَإ", "سبأ"): "سَبَأ",
    ("أَرْجائ", "رجو"): "أَرْجاء",

    # Words on a weak letter without it and without a sign for it. An indefinite
    # one is written هادٍ when it stands alone. That also keeps عادٍ, "transgressor",
    # apart from the people عاد, and هادٍ from the entry هادِي.
    ("باغ", "بغي"): "باغٍ",
    ("عاد", "عدو"): "عادٍ",
    ("مُوص", "وصي"): "مُوصٍ",
    ("داع", "دعو"): "داعٍ",
    ("تَراض", "رضو"): "تَراضٍ",
    ("حام", "حمي"): "حامٍ",
    ("عال", "علو"): "عالٍ",
    ("ناج", "نجو"): "ناجٍ",
    ("هاد", "هدي"): "هادٍ",
    ("مُتَعال", "علو"): "مُتَعالٍ",
    ("مُسْتَخْف", "خفي"): "مُسْتَخْفٍ",
    ("وال", "ولي"): "والٍ",
    ("واق", "وقي"): "واقٍ",
    ("واد", "ودي"): "وادٍ",
    ("باق", "بقي"): "باقٍ",
    ("مُفْتَر", "فري"): "مُفْتَرٍ",
    ("مُهْتَد", "هدي"): "مُهْتَدٍ",
    ("قاض", "قضي"): "قاضٍ",
    ("باد", "بدو"): "بادٍ",
    ("زان", "زني"): "زانٍ",
    ("جاز", "جزي"): "جازٍ",
    ("جَواب", "جبي"): "جَوابٍ",  # plural of جابِيَة; جَواب, "answer", is another word
    ("صال", "صلي"): "صالٍ",
    ("كاف", "كفي"): "كافٍ",
    ("تَلاق", "لقي"): "تَلاقٍ",
    ("تَناد", "ندي"): "تَنادٍ",
    ("جَوار", "جري"): "جَوارٍ",
    ("مُعْتَد", "عدو"): "مُعْتَدٍ",
    ("مُناد", "ندي"): "مُنادٍ",
    ("فان", "فني"): "فانٍ",
    ("آن", "أني"): "آنٍ",
    ("دان", "دنو"): "دانٍ",
    ("مُلاق", "لقي"): "مُلاقٍ",
    ("راق", "رقي"): "راقٍ",

    # The mushaf writes a ya at the end without dots. Most dictionary words have
    # them (بَغْي, سَعْي); without, these look as if they ended in a long a.
    ("شَىْء", "شيأ"): "شَيْء",
    ("خِزْى", "خزي"): "خِزْي",
    ("رَأْى", "رأي"): "رَأْي",
    ("وَحْى", "وحي"): "وَحْي",
    ("طَىّ", "طوي"): "طَيّ",
    ("غَلْى", "غلي"): "غَلْي",

    # Words that the corpus has as one, see APART.
    ("هَواء", "هوي"): "هَوًى",
    ("هَوَآء", "هوي"): "هَواء",
    ("بُنَىّ", "بني"): "بَنُون",
}

# (word of the corpus, its root) -> the root to show it under, if the corpus has
# another. مُغِيرَة, "raiding", is of أَغارَ, which the dictionaries have under غور.
ROOTS = {("مُغِيرَة", "غير"): "غور"}

# Places that get an entry of their own: (surah, ayah, word) -> the word the
# corpus has there, and the one the new entry is saved under. The new one must
# be no word of the corpus.
#
# هَوَآءٌ, "empty", stands in 14:43 alone. The corpus has the LEM tag هَواء there, and
# the same at the ten places of ٱلْهَوَىٰ, "desire". The entry of that name keeps the
# ten, so what was collected at any of the eleven still opens.
#
# يَـٰبُنَىَّ, "O my (little) son", stands at six places. The corpus has them with the 74 of
# بَنُون and بَنِى, "sons, children", and calls all of them بُنَىّ. The entry of that name
# keeps the 74.
APART = {
    (14, 43, 9): ("هَواء", "هَوَآء"),
    **{place: ("بُنَىّ", "بُنَيّ") for place in [
        (11, 42, 13), (12, 5, 2), (31, 13, 7), (31, 16, 1), (31, 17, 1), (37, 102, 6)]},
}

_SMALL_YA = re.compile("\u06e6(?=[\u064b-\u0652]*[\u0621-\u064a])")
_SHADDA_LAST = re.compile("([\u064b-\u0650])\u0651")


def _nfc(text: str) -> str:
    """Marks may be typed in either order; the corpus has one."""
    return unicodedata.normalize("NFC", text)


def _by_word(table: dict) -> dict:
    return {(_nfc(word), root): right for (word, root), right in table.items()}


# With the marks in the order of the corpus, where a shadda comes first.
SHOWN = {k: _SHADDA_LAST.sub("\u0651\\1", v) for k, v in _by_word(SHOWN).items()}
ROOTS = _by_word(ROOTS)


def shown(word: str, root: str) -> str:
    """The spelling to show for a word of the corpus."""
    return SHOWN.get((_nfc(word), root), word)


def shown_root(word: str | None, root: str | None) -> str | None:
    """The root to show a word of the corpus under."""
    return ROOTS.get((_nfc(word), root), root) if word and root else root


def typed(text: str) -> list[str]:
    """Other ways to type a word shown as `text`: قاضي for قاضٍ."""
    return [text[:-1] + "\u0650ي"] if text.endswith("\u064d") else []


def piece(form: str, word: str) -> str:
    """A piece of `word` as the breakdown shows it. The corpus writes the small ya
    inside a word (ٱلنَّبِيِّـۧنَ) as the one after a word, which joins to nothing and
    breaks the piece in two. Where the mushaf has it on a stroke the piece gets
    the same; not in 106:2 إِۦلَـٰفِهِمْ, where it has none. Nor at the end of a piece:
    the first of 7:196 وَلِـِّۧىَ would end in a stroke that makes its ل look like a ك."""
    return _SMALL_YA.sub("\u0640\u06e7", form) if "\u0640\u06e7" in word else form


def check(lemmas: list) -> None:
    """`lemmas`: (word of the corpus, root, part of speech) of all entries."""
    known = {(_nfc(word), root): pos for word, root, pos in lemmas}
    assert len(known) == len(lemmas), "two entries would be saved under one key"
    for key in [*SHOWN, *ROOTS]:
        assert key in known, f"no such word: {key}"
        assert known[key] != "V", f"{key} is a verb, see verb_citation.py"
    for was, apart in APART.values():
        assert _nfc(was) != _nfc(apart)
