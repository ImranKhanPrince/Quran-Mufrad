"""The dictionary form of every verb: perfect, 3rd person masculine singular,
active, vowelled (كَتَبَ).

The corpus files a verb under the stem of whichever form it met first: كَتَبَ
for one verb, but أَحْبَبْ, جَرَيْ, مَلَكَتْ, يَحْزُن or أُغْرِقُ for others. `citations`
gives each of them the form a dictionary would use, or says that it cannot.

How the form is found, most certain first ("how" of a Citation):

  attested   the 3rd masc. sing. active perfect itself stands in the Quran.
  perfect    another person of the active perfect does (أَحْبَبْتُ). Its vowels
             are known, so only the ending is restored.
  pattern    no active perfect occurs, but root and family leave one
             possibility (families II to X; hollow and doubled verbs of I).
  lexical    family I, only the imperfect occurs (يَقْرَبُ). The middle vowel of
             the perfect is a matter of vocabulary: it is taken from
             Wiktionary and Qutrub, and only if both give the same single
             vowel for a verb with this root and this imperfect.
  reviewed   the two sources offer more than one vowel, or only one of them
             has the verb. Decided by hand from the meaning, in REVIEWED.
             The choice must still be offered by at least one source.
  none       not a dictionary form; `kind` says what the text is instead.

Everything is compared in a plain spelling (see `plain`), because the Quran,
the corpus' lemmas and the two dictionaries spell the same form differently.
"""
import collections
import dataclasses
import json
import pathlib
import re
import unicodedata

CACHE = pathlib.Path(__file__).parent / ".cache"

A, U, I, SHADDA, SUKUN = "\u064e", "\u064f", "\u0650", "\u0651", "\u0652"
VOWELS = A + U + I
HAMZA = "ء"
ENDINGS = ["", A, U, I]

# Verbs without a normal conjugation, already listed as they are cited.
FROZEN = {"لَيْسَ", "بِئْسَ", "نِعْمَ"}

# (corpus lemma, root) -> citation. Family I verbs for which the sources offer
# several vowels, or only one source has the verb, chosen by the meaning the
# verb has in the Quran.
REVIEWED = {
    # Both sources have it; other verbs of the root share the imperfect vowel.
    ("يَشْعُرُ", "شعر"): "شَعَرَ",  # to perceive (شَعُرَ: to become a poet)
    ("يَقْنُتْ", "قنت"): "قَنَتَ",  # to be obedient
    ("تَقْصُرُ", "قصر"): "قَصَرَ",  # to shorten (قَصُرَ: to be short)
    ("يَلْعَبْ", "لعب"): "لَعِبَ",  # to play (لَعَبَ: to drool)
    ("تَذْهَلُ", "ذهل"): "ذَهَلَ",  # to forget, neglect
    ("نَبْرَأَ", "برأ"): "بَرَأَ",  # to create (بَرِئَ: to be free, to recover)
    ("تَفْتَؤُا۟", "فتأ"): "فَتِئَ",  # to cease; فَتَأَ is listed as its variant
    ("ابْلَعِ", "بلع"): "بَلِعَ",  # to swallow
    ("يُحْبَرُ", "حبر"): "حَبَرَ",  # to make happy; only a transitive has a passive
    ("يَحْزُن", "حزن"): "حَزِنَ",  # to grieve, 26 of 37 places; see OTHER_VERB
    # Wiktionary has one vowel, Qutrub that one and another.
    ("يَعْمَهُ", "عمه"): "عَمِهَ",
    ("تَعْثَ", "عثو"): "عَثِيَ",
    ("يَصْفَحُ", "صفح"): "صَفَحَ",
    ("يَطْهُرْ", "طهر"): "طَهُرَ",
    ("يَسْأَمُ", "سأم"): "سَئِمَ",
    ("يَكْفُلُ", "كفل"): "كَفَلَ",
    ("امْسَحُ", "مسح"): "مَسَحَ",
    ("مُلِئَتْ", "ملأ"): "مَلَأَ",
    ("اثْبُتُ", "ثبت"): "ثَبَتَ",
    ("يُنقَصُ", "نقص"): "نَقَصَ",
    ("يَطَأُ", "وطأ"): "وَطِئَ",
    ("تَرْكَنُ", "ركن"): "رَكِنَ",
    ("اطْرَحُ", "طرح"): "طَرَحَ",
    ("اجْنُبْ", "جنب"): "جَنَبَ",
    ("يَعْرُجُ", "عرج"): "عَرَجَ",
    ("تَفْضَحُ", "فضح"): "فَضَحَ",
    ("تَسْرَحُ", "سرح"): "سَرَحَ",
    ("تَنْهَرْ", "نهر"): "نَهَرَ",
    ("يَكْلَؤُ", "كلأ"): "كَلَأَ",
    ("تَخْضَعْ", "خضع"): "خَضَعَ",
    ("نَسْفَعًۢ", "سفع"): "سَفَعَ",
    ("عُثِرَ", "عثر"): "عَثَرَ",
    ("يَأْلُ", "ألو"): "أَلا",
    ("يَلُ", "ولي"): "وَلِيَ",
    ("يُصْحَبُ", "صحب"): "صَحِبَ",
    ("تُقْلَبُ", "قلب"): "قَلَبَ",
    ("نُقِرَ", "نقر"): "نَقَرَ",
    ("فُرِجَتْ", "فرج"): "فَرَجَ",
    ("نُصِبَتْ", "نصب"): "نَصَبَ",  # to set up (نَصِبَ, "to toil", of 94:7 is another word)
    ("حَصَرَ", "حصر"): "حَصَرَ",  # to besiege, a command only (حَصِرَ, "to be constricted", is another word)
    # Only Qutrub has the verb with this imperfect.
    ("كَبِرَ", "كبر"): "كَبِرَ",  # to grow up, grow old (كَبُرَ: to be great), of 4:6 يَكْبَرُوا۟
    ("تَعْضُلُ", "عضل"): "عَضَلَ",
    ("يَبْخَسْ", "بخس"): "بَخَسَ",
    ("يَزِرُ", "وزر"): "وَزَرَ",
    ("يَلِجَ", "ولج"): "وَلَجَ",
    ("يَنْحِتُ", "نحت"): "نَحَتَ",
    ("تَلْقَفُ", "لقف"): "لَقِفَ",
    ("يَعْكُفُ", "عكف"): "عَكَفَ",
    ("يَسْبِتُ", "سبت"): "سَبَتَ",
    ("يَرْكُمَ", "ركم"): "رَكَمَ",
    ("يَجْمَحُ", "جمح"): "جَمَحَ",
    ("اغْلُظْ", "غلظ"): "غَلُظَ",
    ("يَدْمَغُ", "دمغ"): "دَمَغَ",
    ("يَفْتُرُ", "فتر"): "فَتَرَ",
    ("يَنسِلُ", "نسل"): "نَسَلَ",
    ("يَقْتُرُ", "قتر"): "قَتَرَ",
    ("تَحْنَثْ", "حنث"): "حَنِثَ",
    ("الْغَ", "لغو"): "لَغِيَ",
    ("يَعْشُ", "عشو"): "عَشا",
    ("اعْتِلُ", "عتل"): "عَتَلَ",
    ("يَهْجَعُ", "هجع"): "هَجَعَ",
    ("يَطْمِثْ", "طمث"): "طَمَثَ",
    ("انشُزُ", "نشز"): "نَشَزَ",
    ("بُهِتَ", "بهت"): "بَهَتَ",
    ("يَجْأَرُ", "جأر"): "جَأَرَ",
    ("تَضْحَى", "ضحو"): "ضَحِيَ",
    ("يُسْجَرُ", "سجر"): "سَجَرَ",
    ("تَغْلُو", "غلو"): "غَلا",  # to go too far; no form shows its vowel
    ("يُؤْثَرُ", "أثر"): "أَثَرَ",
}

# (corpus lemma, root) -> (text to show, what it is[, its family where the
# corpus has a wrong one]). Verbs whose perfect is not in use, is disputed, or
# cannot be told from the Quran.
NOT_CITED = {
    ("يَذَرَ", "وذر"): ("يَذَرُ", "IMPF"),  # its perfect fell out of use
    ("دَعْ", "ودع"): ("دَعْ", "IMPV"),  # likewise
    ("هاتُ", "هات"): ("هاتِ", "IMPV"),  # occurs as a command only
    ("تَعالَ", "علو"): ("تَعالَ", "IMPV", 6),  # "come!", of تَعالَى; a command only
    ("يُهْرَعُ", "هرع"): ("يُهْرَعُ", "IMPF|PASS"),  # هُرِعَ or أُهْرِعَ
    ("سُعِدُ", "سعد"): ("سُعِدَ", "PERF|PASS"),  # سَعِدَ has no passive
    ("يُحْمَى", "حمي"): ("يُحْمَى", "IMPF|PASS"),  # حَمَى, حَمِيَ or أَحْمَى
    ("يَلْهَثْ", "لهث"): ("يَلْهَثُ", "IMPF"),  # لَهَثَ or لَهِثَ
    ("اخْسَأُ", "خسأ"): ("اخْسَأْ", "IMPV"),  # خَسَأَ or خَسِئَ
    ("يُغاثُ", "غيث"): ("يُغاثُ", "IMPF|PASS"),  # غاثَ (rain) or أَغاثَ (help)
}

# (corpus lemma, root) -> (citation, its family; 0 keeps the lemma's imperfect
# and command, if any, out of its conjugation row). Slips of the corpus that
# the search below cannot see through.
TRUE_CITATION = {
    ("اشْمَأَزَّتْ", "شمز"): ("اشْمَأَزَّ", 0),  # root of four letters
    ("اقْتَدِهْ", "قدو"): ("اقْتَدَى", 8),  # its هْ is a pause, not a letter of the verb
    ("اؤْتُمِنَ", "أمن"): ("ائْتَمَنَ", 8),  # hamza + ت; only أخذ has اتَّخَذَ
    ("يَأْتَمِرُ", "أمر"): ("ائْتَمَرَ", 8),
    ("يَأْتَلِ", "ألو"): ("ائْتَلَى", 8),
    ("ادّارَأَ", "درأ"): ("ادّارَأَ", 6),  # the Quran's spelling leaves out its alifs
    ("يَلْ", "لوي"): ("لَوَى", 1),  # يَلْوُۥنَ; the corpus cut the verb's own waw off
    ("حَىَّ", "حيي"): ("حَيِيَ", 1),  # 8:42 حَيَّ, the merged form of the same perfect
}


# Families beyond the ten. The corpus numbers the patterns of four-letter roots
# from I again, and files some under a family of three letters. In the app's data
# they have numbers of their own, which lib/core/grammar.dart puts in words. XII
# to XV of the grammars do not occur in the Quran.
ELEVEN = 11  # افْعالَّ: مُدْهامَّتانِ alone
FOUR_LETTERS = 12  # فَعْلَلَ: وَسْوَسَ
FOUR_LETTERS_DOUBLED = 13  # افْعَلَلَّ: اطْمَأَنَّ

# (corpus lemma, root) of four-letter words whose root the corpus gives in three.
FOUR_LETTERS_IN_THREE = {
    ("اشْمَأَزَّتْ", "شمز"): FOUR_LETTERS_DOUBLED,  # tagged as VIII; like اطْمَأَنَّ
    ("مُهَيْمِن", "همن"): FOUR_LETTERS,  # tagged as II; from هَيْمَنَ
    ("مُصَيْطِر", "سطر"): FOUR_LETTERS,  # tagged as II; from سَيْطَرَ
}

# Places of a verb that belong to another family than the verb they are filed
# under, by surah, ayah and word. Nearly all can be told by their shape, and
# `strays` finds those; the build stops if it finds others. Five more were parted from
# their entry, because they mean something else (PARTED_VERBS of morphology.py).
OTHER_FAMILY = {
    (2, 175, 9): 4,  # مَا أَصْبَرَهُمْ, under صَبَرَ
    (3, 152, 18): 4, (4, 105, 10): 4, (8, 43, 8): 4, (79, 20, 1): 4,  # أَرَى, under رَأَى
    (4, 43, 33): 3, (5, 6, 35): 3,  # لامَسَ, under لَمَسَ
    (5, 101, 9): 4, (5, 101, 18): 4,  # أَبْدَى, under بَدا
    (19, 23, 1): 4,  # أَجاءَ, under جاءَ
    (19, 90, 3): 5, (42, 5, 3): 5,  # تَفَطَّرَ, under فَطَرَ
    (21, 45, 11): 4,  # أَنذَرَ, under نَذَرَ, "to vow"
    (33, 14, 11): 5,  # تَلَبَّثَ, under لَبِثَ
    (33, 59, 8): 4,  # أَدْنَى, under دَنا
    (47, 23, 6): 4,  # أَعْمَى, under عَمِيَ
    (58, 22, 8): 3,  # وادَّ, under وَدَّ
}
# Of these the shape does not tell. أَرَىٰكَهُمْ is cut after its first pronoun. The
# others are passives, alike in I and IV: only the meaning says that تُبْدَ is "to be
# made clear" and that those who يُنذَرُونَ are warned.
BY_READING = {(8, 43, 8), (5, 101, 9), (5, 101, 18), (21, 45, 11)}
# This only looks like another family: تَأْمَ۫نَّا has two merged ns.
NOT_STRAYS = {(12, 11, 6)}

# (corpus lemma, root) -> (its imperfect, the place that shows it). Verbs whose only
# imperfects in the Quran cannot stand as a dictionary would have them: before the nūn of
# emphasis the ending is another (لَأُصَلِّبَنَّكُمْ), and of a 2nd person after أَن nothing is taken
# (أَوْ تَرْقَىٰ). The middle vowel stands there all the same, and the ending has only one
# form, so that nothing is guessed: `imperfect_by_hand` compares each with its place.
IMPERFECTS = {
    ("أَنسَى", "نسي"): ("يُنسِى", (6, 68, 15)),  # يُنسِيَنَّكَ
    ("زَيَّنَ", "زين"): ("يُزَيِّنُ", (15, 39, 5)),  # لَأُزَيِّنَنَّ
    ("حَبِطَ", "حبط"): ("يَحْبَطُ", (39, 65, 10)),  # لَيَحْبَطَنَّ
    ("يُبَطِّئَ", "بطأ"): ("يُبَطِّئُ", (4, 72, 4)),  # لَّيُبَطِّئَنَّ
    ("أَحْضَرَتْ", "حضر"): ("يُحْضِرُ", (19, 68, 5)),  # لَنُحْضِرَنَّهُمْ
    ("يَجْرِمَ", "جرم"): ("يَجْرِمُ", (5, 2, 28)),  # يَجْرِمَنَّكُمْ
    ("أَغْرَيْ", "غرو"): ("يُغْرِى", (33, 60, 12)),  # لَنُغْرِيَنَّكَ
    ("يُصَلَّبُ", "صلب"): ("يُصَلِّبُ", (7, 124, 7)),  # لَأُصَلِّبَنَّكُمْ
    ("قَطَّعَ", "قطع"): ("يُقَطِّعُ", (7, 124, 1)),  # لَأُقَطِّعَنَّ
    ("مَكَّ", "مكن"): ("يُمَكِّنُ", (24, 55, 16)),  # وَلَيُمَكِّنَنَّ
    ("مُلِئَتْ", "ملأ"): ("يَمْلَأُ", (7, 18, 9)),  # لَأَمْلَأَنَّ
    ("أَسْكَن", "سكن"): ("يُسْكِنُ", (14, 14, 1)),  # وَلَنُسْكِنَنَّكُمُ
    ("اسْتَخَفَّ", "خفف"): ("يَسْتَخِفُّ", (30, 60, 7)),  # يَسْتَخِفَّنَّكَ
    ("أَحْتَنِكَ", "حنك"): ("يَحْتَنِكُ", (17, 62, 12)),  # لَأَحْتَنِكَنَّ
    ("حَرِّقُ", "حرق"): ("يُحَرِّقُ", (20, 97, 23)),  # لَّنُحَرِّقَنَّهُۥ
    ("يَحْطِمَ", "حطم"): ("يَحْطِمُ", (27, 18, 14)),  # يَحْطِمَنَّكُمْ
    ("نَسْفَعًۢ", "سفع"): ("يَسْفَعُ", (96, 15, 5)),  # لَنَسْفَعًۢا
    ("يُنازِعُ", "نزع"): ("يُنَٰزِعُ", (22, 67, 8)),  # يُنَـٰزِعُنَّكَ
    ("تَرْقَى", "رقي"): ("يَرْقَىٰ", (17, 93, 8)),  # أَوْ تَرْقَىٰ
    # Only in the jussive, after لَمْ: كَأَن لَّمْ تَغْنَ بِٱلْأَمْسِ (morphology.PARTED_VERBS).
    ("غَنِيَ", "غني"): ("يَغْنَى", (10, 24, 37)),
}


def _by_hand(table: dict) -> dict:
    """Marks may be typed in either order; the corpus has one."""
    return {tuple(unicodedata.normalize("NFC", s) for s in k): v for k, v in table.items()}


REVIEWED, NOT_CITED, TRUE_CITATION, FOUR_LETTERS_IN_THREE, IMPERFECTS = map(
    _by_hand, (REVIEWED, NOT_CITED, TRUE_CITATION, FOUR_LETTERS_IN_THREE, IMPERFECTS))


@dataclasses.dataclass
class Citation:
    text: str
    how: str
    # When how is "none": corpus tags of what `text` is, e.g. "IMPF|PASS".
    kind: str = ""
    root: str = ""
    # The family the form shows; differs from the corpus tag for a few verbs.
    family: int = 0
    # Middle vowels of the imperfects that belong to this verb (family I). A
    # lemma may also hold imperfects of another verb of the same root.
    vowels: str = ""
    # The dictionaries that have the cited form in this family.
    sources: tuple = ()


# ---------------------------------------------------------------- spelling

def plain(s: str) -> str:
    """One spelling for the same form: no sukun, one hamza, long a as bare alif."""
    s = s.replace("ا۟", "").replace("\u064fۥ", "\u064fو").replace("ـٔ", HAMZA)
    s = s.replace("\u0650ۦ", "\u0650ي").replace("\u0650ىٰ", "\u0650ي").replace("\u0650ى", "\u0650ي")
    s = s.replace("ىٰ", "ى").replace("ٰ", "ا").replace("ٱ", "ا").replace("آ", "ءا")
    s = re.sub("[ًٌٍْٓۖ-ۭـ]", "", s)
    s = re.sub("[أإؤئءٔ]", HAMZA, s)
    s = re.sub(f"([{VOWELS}]){SHADDA}", rf"{SHADDA}\1", s)
    s = s.replace(A + "ا", "ا").replace(A + "ى", "ى")
    return re.sub("ى(?=.)", "ي", s)


def spell(p: str) -> str:
    """A plain perfect in the spelling of the app's dictionary words."""
    out = []
    for i, ch in enumerate(p):
        after = p[i + 1] if i + 1 < len(p) else ""
        before = p[i - 1] if i else ""
        if ch == HAMZA:
            if i == 0:
                out.append("إ" if after == I else "أ")
            elif i == 1 and before == "ا":  # ائْتَمَنَ
                out.append("ئ")
            elif after == I or before == I:
                out.append("ئ")
            elif after == U or before == U:
                out.append("ؤ")
            elif before == "ا":
                out.append("ء")
            else:
                out.append("أ")
        else:
            out.append(ch)
        letter = ch not in VOWELS + SHADDA + "اى"
        if letter and after and after not in VOWELS + SHADDA + "اى":
            out.append(SUKUN)
    # Like the corpus: a long a needs no fatha, except at the end (رَمَى, دَعَا).
    return re.sub(f"(?<=[^{A}])([اى])$", A + r"\1", "".join(out)).replace("أا", "آ")


# ---------------------------------------------------------------- patterns

def letters(root: str) -> list[str]:
    return [HAMZA if c in "أإؤئءا" else c for c in root]


def root_type(root: str) -> str:
    c = letters(root)
    if len(c) == 4:
        return "four"
    if c[2] in "وي":
        return "defective"
    if c[1] == c[2]:
        return "doubled"
    if c[1] in "وي":
        return "hollow"
    return "sound"


def perfects(root: str, family: int, vowel: str = A) -> list[str]:
    """Plain citation forms of a verb; more than one where the ت of V, VI or
    VIII may merge with the next letter. `vowel` is the middle vowel of I."""
    kind = root_type(root)
    if kind == "four":
        a, b, c, d = letters(root)
        known = {1: a + A + b + c + A + d + A, 4: "ا" + a + b + A + c + A + d + SHADDA + A}
        return [plain(known[family])] if family in known else []
    a, b, c = letters(root)
    if root == "رأي" and family == 4:
        return [plain("أَرَى")]
    before = {
        1: [a + A], 2: [a + A], 3: [a + "ا"], 4: [HAMZA + A + a],
        5: ["ت" + A + a + A, "ا" + a + SHADDA + A],
        6: ["ت" + A + a + "ا", "ا" + a + SHADDA + "ا"],
        7: ["ان" + a + A], 8: ["ا" + a + "ت" + A], 9: ["ا" + a], 10: ["است" + A + a],
    }.get(family, [])
    if family == 4 and a == HAMZA:
        before = ["ءا"]
    if family == 8:
        if a in "وي" + HAMZA:
            before = (["اءت" + A] if a == HAMZA else []) + ["ات" + SHADDA + A]
        elif a in "صضطظ":
            before = [] if a == "ط" else ["ا" + a + "ط" + A]
            before.append("ا" + a + SHADDA + A)
        elif a in "دذز":
            before = ["ازد" + A] if a == "ز" else ["اد" + SHADDA + A]
        elif a in "تث":
            before = ["ا" + a + SHADDA + A]
    out = []
    for p in before:
        middle = b + (SHADDA if family in (2, 5) else "")
        v = vowel if family == 1 else A
        if family == 9:
            out.append(p + b + A + c + SHADDA + A)
        elif kind == "doubled" and family not in (2, 5):
            out.append(p + (A if family in (4, 10) else "") + b + SHADDA + A)
        elif kind == "hollow" and family not in (2, 3, 5, 6) and (root, family) != ("حوذ", 10):
            out.append(p.removesuffix(A) + "ا" + c + A)
        elif kind == "defective":
            if v == A:
                out.append(p + middle + ("ا" if (family == 1 and c == "و") or b == "ي" else "ى"))
            else:
                out.append(p + middle + I + "ي" + A)
        else:
            out.append(p + middle + v + c + A)
    return [plain(x) for x in out]


def perfect_stems(cited: str, root: str, family: int) -> set[str]:
    """What is left of an active perfect once the corpus has cut its endings off."""
    kind = root_type(root)
    if not cited.endswith(A):  # رَمى, دَعا
        x = cited[:-1]
        return {plain(x + e) for e in (
            "ا", "ى", A, A + "ت", A + "ت" + I, A + "ت" + U, A + "و", A + "ي", A + "و" + U,
            A + "ي" + A, A + "و" + A)}
    x = cited[:-1]
    out = {x, x + A, x + U, x + A + "ت", x + A + "ت" + I, x + A + "ت" + U, x[:-1]}
    if x.endswith(I + "ي"):  # رَضِيَ, رَضُوا
        out |= {x[:-1], x[:-2] + U}
    if x.endswith(SHADDA):  # رَدَّ, رَدَدْتُ; أَحَبَّ, أَحْبَبْتُ
        y, c = x[:-2], x[-2]
        out |= {y + c + v + c for v in (VOWELS if family == 1 else A)} | {y + c}
        if family in (4, 10):
            out.add(y[:-1] + c + A + c)
    elif kind == "hollow" and x[-2] == "ا":  # قالَ, قُلْتُ
        y, c = x[:-2], x[-1]
        for v in (U + I if family == 1 else A):
            out |= {y + v + c, y + v}
    return {plain(s) for s in out}


def _present(before: str, middle: str, vowel: str, last: str, kind: str) -> set[str]:
    if kind == "defective":
        ends = ("ى", "ا", A, A + "ي", A + "و", A + "ي" + A, A + "ي" + I, A + "و" + U) \
            if vowel == A else ("", I + "ي", I + "ي" + A, I, U)
        return {before + middle + e for e in ends}
    out = {before + middle + vowel + last + e for e in ENDINGS}
    if last in "نتك":
        out.add(before + middle + vowel)
    return out


def present_stems(root: str, family: int, vowel: str) -> set[str]:
    """Plain imperfect and imperative stems after the prefix. `vowel` is the
    middle vowel; for families above I it only tells active from passive."""
    kind = root_type(root)
    if kind == "four":
        a, b, c, d = letters(root)
        if family == 1:
            out = {a + A + b + c + vowel + d + e for e in ENDINGS}
        else:
            out = {a + b + A + c + vowel + d + SHADDA + e for e in ENDINGS}
        return {plain(s) for s in out}
    a, b, c = letters(root)
    if root == "رأي" and family in (1, 4):
        return {plain(s) for s in _present("", "ر", vowel, c, kind)}
    if family == 1:
        starts = {"و": ["", "و"], HAMZA: [HAMZA, ""]}.get(a, [a])
    elif family in (2, 3):
        starts = [a + (A if family == 2 else "ا")]
    elif family in (5, 6):
        long = A if family == 5 else "ا"
        starts, vowel = ["ت" + A + a + long, a + SHADDA + long], A
    elif family == 4:
        starts = [a, "و"] if a == "ي" else [a]
    elif family == 9:
        return {plain(a + b + A + c + SHADDA + e) for e in ENDINGS}
    else:
        starts = [p[1:] for p in {
            7: ["ان" + a + A], 10: ["است" + A + a],
            8: ["ات" + SHADDA + A, "اءت" + A] if a in "وي" + HAMZA
            else ["ا" + a + "ط" + A, "ا" + a + SHADDA + A] if a in "صضطظ"
            else ["ا" + a + "د" + A, "اد" + SHADDA + A] if a in "دذز"
            else ["ا" + a + SHADDA + A] if a in "تث" else ["ا" + a + "ت" + A],
        }[family]]
    out = set()
    for p in starts:
        if kind == "doubled" and family not in (2, 5):
            inner = vowel if family in (1, 4, 10) else ""
            out |= {p + inner + b + SHADDA + e for e in ENDINGS}
            out |= {p + b + vowel + c + e for e in ENDINGS}
        elif kind == "hollow" and family not in (2, 3, 5, 6) and (root, family) != ("حوذ", 10):
            if family == 1:
                long = {A: "ا", U: U + "و", I: I + "ي"}[vowel]
            else:
                long = "ا" if vowel == A or family in (7, 8) else I + "ي"
            short = long[0] if long[0] in VOWELS else A
            q = p.removesuffix(A) if family in (7, 8) else p
            out |= {q + s + c + e for e in ENDINGS for s in (long, short)}
            if c in "نت":
                out |= {q + long, q + short}
        elif family == 1 and kind == "defective" and vowel == U:
            out |= {p + b + e for e in ("", U, U + "و", U + "و" + A)}
        else:
            out |= _present(p, b + (SHADDA if family in (2, 5) else ""), vowel, c, kind)
    return {plain(s) for s in out}


def passive_stems(root: str, family: int) -> set[str]:
    """Plain stems of the passive perfect."""
    kind = root_type(root)
    ends = ENDINGS + [A + "ت", A + "ت" + I, A + "ت" + U]
    if kind == "four":
        a, b, c, d = letters(root)
        return {plain(a + U + b + c + I + d + e) for e in ends}
    a, b, c = letters(root)
    starts = {
        1: [a + U], 2: [a + U], 3: [a + U + "و"], 4: [HAMZA + U + (a if a != HAMZA else "و")],
        5: ["ت" + U + a + U], 6: ["ت" + U + a + U + "و"],
        8: ["ات" + SHADDA + U, "اءت" + U] if a in "وي" + HAMZA
        else ["ا" + a + "ط" + U] if a in "صضطظ" else ["ا" + a + "د" + U] if a in "دذز"
        else ["ا" + a + SHADDA + U] if a in "تث" else ["ا" + a + "ت" + U],
        10: ["است" + U + a],
    }.get(family, [])
    if family in (1, 2) and a == "و":
        starts = starts + [HAMZA + U]
    out = set()
    for p in starts:
        m = b + (SHADDA if family in (2, 5) else "")
        if kind == "defective":
            out |= {p + m + e for e in (I + "ي" + A, I + "ي", U, I + "ي" + A + "ت", I + "ي" + A + "ت" + I)}
        else:
            out |= {p + m + I + c + e for e in ends} | {p + m + I}
        if kind == "doubled" and family not in (2, 5):
            out |= {p + (I if family in (4, 10) else "") + b + SHADDA + e for e in ends}
        if kind == "hollow" and family in (1, 4, 8, 10):
            q = p if family in (4, 10) else p.removesuffix(U)
            out |= {q + s + c + e for e in ends for s in (I + "ي", I)}
    return {plain(s) for s in out}


def _spellings(form: str) -> set[str]:
    """`form`, without the doubling a preceding word causes, and with the alif
    that a prefix swallows."""
    p = plain(form)
    single = re.sub(f"^(.){SHADDA}", r"\1", p)
    return {p, single, "ا" + p}


def fits_present(form: str, tags: list[str], root: str, family: int, vowel: str) -> bool:
    """Whether an imperfect or imperative can be of this verb. `vowel` is the
    middle vowel of the active imperfect in family I."""
    passive = "PASS" in tags
    family_one = family == 1 and root_type(root) != "four"
    v = A if passive else vowel if family_one else I
    stems = present_stems(root, family, v)
    if family in (5, 6):
        stems = stems | present_stems(root, family, A)
    if "IMPV" in tags:
        cut = set()
        for p in _spellings(form):
            cut |= {p, p.removeprefix("ا")}
            if family == 4:
                cut |= {p.removeprefix(HAMZA + A), p.replace("ءا", HAMZA, 1)}
        return bool(cut & stems)
    four = root_type(root) == "four"
    prefix = U if passive or (family == 1 if four else family in (2, 3, 4)) else A
    if family_one and vowel == I and root_type(root) == "defective":
        if plain(form).endswith(U) and not {"3MP", "2MP"} & set(tags):
            return False  # يَدْعُ, not يَرْمُونَ
    for p in _spellings(form):
        # تَلَظَّى for تَتَلَظَّى
        if family in (5, 6) and not passive and p in stems:
            return True
        m = re.match(f"[يتن{HAMZA}]([{VOWELS}]?)", p)
        if m and m[1] in ("", prefix) and p[m.end():] in stems:
            return True
        if p.startswith("ءا") and HAMZA + p[2:] in stems:  # أَ + أْخُذُ = آخُذُ
            return True
    return False


# ---------------------------------------------------------------- dictionaries

class Dictionaries:
    """The vowelled perfects of Wiktionary and Qutrub."""

    ROMAN = {"I": 1, "II": 2, "III": 3, "IV": 4, "V": 5, "VI": 6, "VII": 7, "VIII": 8,
             "IX": 9, "X": 10, "Iq": 1, "IIq": 2, "IVq": 4}
    WORD = re.compile("[\u0621-\u0652\u0670\u0671]+")

    def __init__(self) -> None:
        # (plain perfect, family) -> plain imperfects
        self.wiktionary: dict[tuple[str, int], set[str]] = collections.defaultdict(set)
        # plain perfect of family I -> middle vowels of the imperfect
        self.qutrub: dict[str, set[str]] = collections.defaultdict(set)
        text = (CACHE / "wiktionary-arabic-verbs.jsonl").read_text(encoding="utf-8")
        for line in text.splitlines():
            for head in json.loads(line)["heads"]:
                m = re.match(r"(.+?) • \(.*?\) ([IVXq]+)\b", head)
                if not m or m[2] not in self.ROMAN:
                    continue
                present = re.search(r"non-past (.*?)(?:, verbal noun|, no |, active|$)", head)
                forms = {plain(w) for w in self.WORD.findall(present[1])} if present else set()
                for word in self.WORD.findall(m[1]):
                    p = re.sub(f"^ا[{VOWELS}]", "ا", plain(word))
                    self.wiktionary[(p, self.ROMAN[m[2]])] |= forms
        haraka = {"فتحة": A, "ضمة": U, "كسرة": I}
        text = (CACHE / "qutrub-triverbtable.txt").read_text(encoding="utf-8")
        for m in re.finditer(r"'verb':u'([^']+)'.*?'haraka':u'([^']+)'", text):
            if m[2] in haraka:
                self.qutrub[plain(m[1])].add(haraka[m[2]])

    def past_vowels(self, root: str, present: str) -> tuple[set[str], set[str]]:
        """Middle vowels of the family I perfects whose imperfect has the
        middle vowel `present`, by Wiktionary and by Qutrub."""
        wiktionary, qutrub = set(), set()
        stems = present_stems(root, 1, present)
        for v in VOWELS:
            for p in perfects(root, 1, v):
                if any(f[1:2] == A and f[2:] in stems for f in self.wiktionary.get((p, 1), ())):
                    wiktionary.add(v)
                if present in self.qutrub.get(p, ()):
                    qutrub.add(v)
        return wiktionary, qutrub

    def has(self, cited: str, family: int) -> tuple:
        out = []
        if (cited, family) in self.wiktionary:
            out.append("wiktionary")
        if family == 1 and cited in self.qutrub:
            out.append("qutrub")
        return tuple(out)


# ---------------------------------------------------------------- the choice

def _past_options(root, family):
    """vowel -> plain citations"""
    if family == 1 and root_type(root) in ("sound", "defective"):
        vowels = VOWELS if root_type(root) == "sound" else A + I
        return {v: perfects(root, 1, v) for v in vowels}
    return {A: perfects(root, family)}


def _is_active_perfect(tags):
    return "PERF" in tags and "PASS" not in tags


def present_vowels(root: str, segments) -> collections.Counter:
    """How often each middle vowel stands in the active imperfects and
    imperatives of a family I verb, where the form shows it."""
    out = collections.Counter()
    for form, tags, n in segments:
        if "PERF" in tags or "PASS" in tags:
            continue
        if root_type(root) == "defective" and {"3MP", "2MP", "2FS"} & set(tags):
            if plain(form).endswith((A, A + "و")):  # يَرْضَوْنَ; the rest is hidden
                out[A] += n
            continue
        fit = [v for v in VOWELS if fits_present(form, tags, root, 1, v)]
        if len(fit) == 1:
            out[fit[0]] += n
    return out


def _fits_family(form, tags, root, family):
    if _is_active_perfect(tags):
        return any(_spellings(form) & perfect_stems(p, root, family)
                   for ps in _past_options(root, family).values() for p in ps)
    if "PERF" in tags:
        return bool(_spellings(form) & passive_stems(root, family))
    vowels = VOWELS if family == 1 else A
    # Some passives are not tagged as such (يُغَاثُوا۟).
    return any(fits_present(form, t, root, family, v)
               for v in vowels for t in (tags, tags + ["PASS"]))


def cite(lemma: str, root: str, family: int, segments, books: Dictionaries) -> Citation:
    """`segments`: every (form, tags, count) the corpus files under the lemma."""
    key = tuple(unicodedata.normalize("NFC", s) for s in (lemma, root))
    if lemma in FROZEN:
        return Citation(lemma, "attested")
    if key in NOT_CITED:
        text, kind, *moved = NOT_CITED[key]
        return Citation(text, "none", kind, root, *moved)
    if key in TRUE_CITATION:
        text, family = TRUE_CITATION[key]
        return Citation(spell(plain(text)), "reviewed", "", root, family, VOWELS if family else "")

    # The forms the lemma text was cut from; the rest may be another verb's.
    own = [s for s in segments if plain(s[0]) == plain(lemma)] or segments
    # A few verbs carry the wrong family. Trust the shape of the word.
    if not any(_fits_family(f, t, root, family) for f, t, _ in own):
        others = [
            x for x in range(1, 11)
            if x != family and any(_fits_family(f, t, root, x) for f, t, _ in own)
        ]
        if len(others) != 1:
            return Citation(lemma, "none", _kind_of(own))
        family = others[0]

    options = _past_options(root, family)
    active = [s for s in segments if _is_active_perfect(s[1])]
    own_active = [s for s in own if _is_active_perfect(s[1])]

    def fitting(segs):
        """(vowel, citation) -> number of these perfects it explains"""
        out = {}
        for v, ps in options.items():
            for p in ps:
                stems = perfect_stems(p, root, family)
                n = sum(k for f, _, k in segs if _spellings(f) & stems)
                if n:
                    out[(v, p)] = n
        return out

    found = fitting(own_active) or fitting(active)
    if found:
        most = max(found.values())
        found = {k: n for k, n in found.items() if n == most}
    shown = present_vowels(root, segments) if family == 1 else collections.Counter()

    vowel, cited, how = "", "", ""
    if len(found) == 1:
        vowel, cited = next(iter(found))
        whole = any("3MS" in t and cited in _spellings(f) for f, t, _ in active)
        how = "attested" if whole else "perfect"
    elif len(options) == 1:
        # Families II to X, hollow and doubled verbs. The unmerged form first.
        vowel, (cited, *_) = next(iter(options.items()))
        how = "pattern"
    elif key in REVIEWED:
        cited = plain(REVIEWED[key])
        vowel = next(v for v, ps in options.items() if cited in ps)
        how = "reviewed"
    else:
        candidates = {v for v, _ in found} or set(options)
        if len(shown) == 1:
            wiktionary, qutrub = books.past_vowels(root, next(iter(shown)))
            agreed = wiktionary & candidates if wiktionary == qutrub else set()
        elif not shown:
            # Only passives or hidden vowels: the verb must have one perfect.
            in_w = {v for v in options if any((p, 1) in books.wiktionary for p in options[v])}
            in_q = {v for v in options if any(p in books.qutrub for p in options[v])}
            agreed = in_w if in_w == in_q else set()
        else:
            agreed = set()
        if len(agreed) != 1:
            return Citation(lemma, "none", _kind_of(own))
        vowel = next(iter(agreed))
        cited, how = options[vowel][0], "lexical"

    sources = books.has(cited, family)
    if how == "reviewed":
        assert sources, f"no source for {lemma} -> {cited}"
    # Which imperfects belong to this verb, when the lemma holds two (يَحْزَنُ
    # of حَزِنَ and يَحْزُنُ of حَزَنَ).
    keep = VOWELS
    if family == 1 and len(shown) > 1:
        paired = "".join(v for v in shown if vowel in set.union(*books.past_vowels(root, v)))
        keep = paired or VOWELS
    elif family == 1 and len(shown) == 1 and len(options) > 1:
        # قَدِمَ, to come, beside يَقْدُمُ, to go before, from قَدَمَ.
        others = books.past_vowels(root, next(iter(shown)))[0]
        if others and vowel not in others:
            keep = ""
    return Citation(spell(cited), how, "", root, family, keep, sources)


def owns(c: Citation, form: str, tags: list[str]) -> bool:
    """Whether an imperfect or imperative is a form of the verb cited, and may
    stand beside it in a conjugation row."""
    if c.how == "none":
        return True
    if not c.family:
        return False
    if not c.root.endswith("ه"):
        form = form.removesuffix("ه" + SUKUN)  # the pause of ٱقْتَدِهْ
    return any(fits_present(form, tags, c.root, c.family, v) for v in c.vowels)


def imperfect_by_hand(c: Citation, lemma: str, verbs: list) -> str:
    """The imperfect of IMPERFECTS for a verb of which the Quran has none to show, or "".
    `verbs`: every (place, form, tags) filed under it. The form must be the one of its
    place in all but the letter of the person and the ending."""
    key = tuple(unicodedata.normalize("NFC", s) for s in (lemma, c.root))
    if key not in IMPERFECTS:
        return ""
    form, at = IMPERFECTS[key]
    form = re.sub(f"([{VOWELS}]){SHADDA}", rf"{SHADDA}\1", form)  # as the corpus types it
    there, tags = next((f, t) for p, f, t in verbs if tuple(p) == at)

    def stem(f):
        f = plain(f)[1:].rstrip(VOWELS)
        if root_type(c.root) == "defective":  # يُنسِى, يَغْنَى; تَغْنَ
            f = f.removesuffix("ي").removesuffix("ى").rstrip(VOWELS)
        return f

    assert "IMPF" in tags and "PASS" not in tags, f"{at} is no active imperfect"
    assert form[0] == "ي" and form.endswith((U, "ى", "ىٰ")), form
    assert stem(form) == stem(there), f"{form} is not the verb of {at}, {there}"
    assert owns(c, form, ["IMPF", "3MS", "MOOD:IND"]), f"{form} is not of {c.text}"
    return form


def shown_family(lemma: str, root: str, family: int) -> int:
    """`family`, or the number of a pattern outside the ten."""
    key = tuple(unicodedata.normalize("NFC", s) for s in (lemma, root))
    if key in FOUR_LETTERS_IN_THREE:
        return FOUR_LETTERS_IN_THREE[key]
    if family and len(root) == 4:
        # The nouns are tagged as I or II (مُقَنطَرَة), all of فَعْلَلَ.
        return FOUR_LETTERS_DOUBLED if family == 4 else FOUR_LETTERS
    assert family <= ELEVEN, f"no pattern for {lemma}"
    return family


def stray_family(form: str, tags: list[str], root: str, family: int) -> int:
    """The family of a verb form whose shape does not fit `family` but exactly
    one other; 0 if there is none."""
    if root_type(root) == "four" or _fits_family(form, tags, root, family):
        return 0
    fits = [x for x in range(1, 11) if _fits_family(form, tags, root, x)]
    return fits[0] if len(fits) == 1 else 0


def _kind_of(segments) -> str:
    counts = collections.Counter()
    for _, tags, n in segments:
        tense = next((t for t in ("PERF", "IMPF", "IMPV") if t in tags), "")
        counts[tense + ("|PASS" if "PASS" in tags else "")] += n
    return counts.most_common(1)[0][0]
