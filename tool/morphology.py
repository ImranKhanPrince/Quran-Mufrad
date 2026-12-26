"""The corpus' grammar of every word, with its known slips corrected.

The app shows the tags as facts ("Tense: Past", "Voice: Active") and the build
draws conclusions from them: the family of a verb, its dictionary form, its
meaning. So a wrong tag is put right here, as the file is read, and every later
step sees only the corrected one.

The places were found by comparing the tags of every verb with its vowelled
form, with the word before it (a subjunctive after إِن) and with its English
gloss ("you", "she"), and then read one by one. Places where grammarians differ
are left as they are: 2:233 تُضَآرَّ, 6:151 أَلَّا تُشْرِكُوا۟, 34:6 وَيَرَى, 88:11 تَسْمَعُ.
"""
import collections
import pathlib
import re
import unicodedata

FILE = pathlib.Path(__file__).parent / ".cache" / "quran-morphology.txt"

# (tags the corpus has, tags that are right, places). Said of the verb of the
# word; SUBJECTS says the same of its subject pronoun.
CORRECTIONS = [
    # ---- voice
    # Active perfects with a kasra, which hollow verbs have before a consonant:
    # زِدْنَا, مِتْنَا, خِفْتُ, لِنتَ, طِبْتُمْ, كِلْتُمْ.
    ("PASS", "", """
        3:159:5 16:88:7 17:35:4 17:97:26 18:13:10 23:35:4 23:82:3 26:21:4
        37:16:2 37:53:2 39:73:18 50:3:2 56:47:4"""),
    # Active imperfects with the damma of families II, III and IV. Of III with a
    # doubled root the shape could be either: "Do you argue with me", "do not
    # harm them".
    ("PASS", "", "5:31:7 6:80:4 7:27:14 16:27:10 29:18:2 53:12:1 65:6:8"),
    # Passives without their tag: تُكْوَىٰ, يُغَاثُوا۟, تُظْلَمُ, تُسْكَن, يُنزَفُونَ.
    ("", "PASS", "9:35:7 18:29:20 21:47:7 28:58:10 36:54:3 37:47:7"),

    # ---- tense
    # "He gave", "He enriched", "He made firm": perfects of family IV read as an
    # imperfect with أَ, "I".
    ("IMPF 1S MOOD:IND", "PERF 3MS", "7:190:2 7:190:8 9:75:6 65:7:20"),
    ("IMPF VF:1 1S MOOD:IND", "PERF VF:4 3MS", "9:74:20 79:32:2"),
    ("IMPF VF:1 1S MOOD:SUBJ", "PERF VF:4 3MS", "4:105:10"),  # أَرَىٰكَ, "has shown you"
    ("IMPF MOOD:IND", "PERF", "7:189:13 59:7:29"),  # تَغَشَّىٰهَا, نَهَىٰكُمْ
    ("IMPF 2MS MOOD:IND", "PERF 3MS", "26:61:2"),  # تَرَٰٓءَا ٱلْجَمْعَانِ
    ("PERF", "IMPF MOOD:IND", "79:22:3"),  # يَسْعَىٰ
    # "they disown", "they had overtaken one another": the command looks alike.
    ("IMPV 2MP", "PERF 3MP", "2:167:11 7:38:21 48:25:34 59:9:2"),
    ("PERF PASS 3MP", "IMPV 2MP", "11:55:3"),  # فَكِيدُونِى, "So plot against me"
    ("IMPV", "IMPF MOOD:JUS", "11:37:6"),  # وَلَا تُخَـٰطِبْنِى

    # ---- person
    ("2MS", "1S", "7:17:2"),  # لَـَٔاتِيَنَّهُم, "I will come to them"
    ("3FS", "1S", "69:25:9"),  # لَمْ أُوتَ, "I had not been given"
    ("2MS", "3MS", "2:186:11"),  # دَعَانِ, "he calls Me"
    ("3MS", "3MD", "7:190:4"),  # جَعَلَا, "they both make"
    # The ت of the imperfect is "you" or "she".
    ("3FS", "2MS", """
        4:105:13 4:113:28 7:23:9 7:150:32 9:40:20 9:49:7 9:84:2 10:42:6 10:43:6 10:78:3
        10:94:20 10:95:2 10:99:11 11:17:27 11:36:14 11:46:12 11:49:9 16:127:7 20:131:2
        21:89:7 23:27:27 25:45:2 25:52:2 26:87:2 26:213:2 27:70:2 27:80:3 27:88:3 28:19:14
        28:45:13 28:56:3 28:76:24 28:86:3 28:86:13 28:87:14 28:88:2 29:8:15 29:48:3
        31:15:13 33:37:20 36:10:6 37:56:5 38:22:19 39:19:7 39:46:10 41:39:4 42:7:11"""),
    ("2MS", "3FS", """
        3:120:2 3:120:6 9:50:2 9:50:6 9:55:2 9:85:2 11:87:4 11:113:6 21:80:5 21:103:5
        48:25:22 58:1:6 60:3:2 63:4:3 63:9:5"""),
    ("2D", "3FD", "3:122:6 28:23:15 35:41:7"),  # two groups, two women, sky and earth
    ("3FD", "2D", "46:17:6"),  # أَتَعِدَانِنِىٓ, "Do you promise me"
    ("2MD", "2FD", "66:10:24"),  # ٱدْخُلَا, to two women
    ("2D", "2MP", "4:171:4 5:77:5"),  # لَا تَغْلُوا۟
    ("3MP MOOD:IND", "3FP MOOD:SUBJ", "2:237:16"),  # أَن يَعْفُونَ, the women

    # ---- mood
    # No verb has a jussive in ُ or ونَ.
    ("MOOD:JUS", "MOOD:IND", """
        2:272:28 2:279:17 2:281:15 3:25:15 3:161:21 4:49:13 4:77:47 4:124:15 5:106:45
        6:160:16 8:60:33 10:47:12 10:54:21 16:111:15 17:71:14 21:47:7 23:62:12 36:54:3
        39:69:15 40:28:7 45:22:13 46:19:9"""),
    ("MOOD:JUS", "MOOD:IND", "20:107:2 22:46:16"),  # لَّا تَرَىٰ, لَا تَعْمَى: statements
    # Verbs in ىٰ, which look the same in both moods, with nothing before them
    # that asks for a subjunctive.
    ("MOOD:SUBJ", "MOOD:IND", """
        3:5:4 3:23:16 4:108:14 4:127:9 9:32:7 9:94:17 9:96:11 9:105:3 9:127:10 10:104:21
        11:27:8 11:27:13 11:84:19 11:88:20 11:91:9 12:36:8 12:36:14 12:36:25 12:78:13
        12:111:11 14:38:9 16:59:1 16:70:4 16:90:9 17:13:12 17:18:16 17:107:14 22:30:16
        23:37:7 24:40:23 24:47:7 26:218:2 28:20:6 28:53:2 28:80:14 28:84:11 29:51:7 32:11:2
        33:34:3 35:18:30 35:28:9 35:36:7 36:20:6 38:70:2 39:7:8 39:10:17 39:42:2 40:16:5
        40:67:23 41:35:2 41:35:7 45:24:8 45:34:3 50:17:2 53:4:5 53:12:4 53:40:4 53:41:2
        55:27:1"""),
    # After أَن, حَتَّىٰ and the like.
    ("MOOD:IND", "MOOD:SUBJ", """
        2:221:5 2:222:14 2:228:10 2:232:9 4:19:19 24:60:12 28:86:5 33:37:25 33:72:10
        65:1:21 65:4:19 65:6:18 74:52:7"""),
    ("MOOD:JUS", "MOOD:SUBJ", "4:3:28 26:3:5"),
    # After إِن, لَم, لَمَّا and أَيًّا مَّا, the لْ of a command, and in the answer to one.
    ("MOOD:IND", "MOOD:JUS", "2:85:16 2:85:18 18:82:33"),
    ("MOOD:SUBJ", "MOOD:JUS", """
        5:41:39 8:73:7 9:8:3 9:50:8 9:50:14 9:74:26 9:74:31 9:96:6 11:14:2 11:38:13 14:8:4
        14:31:5 14:31:7 14:34:7 15:3:2 15:3:3 16:18:2 17:25:7 17:53:3 17:110:9 18:20:3
        18:20:5 18:20:7 18:29:19 18:29:20 22:27:5 22:29:2 22:42:2 24:32:9 24:49:5 24:54:7
        24:54:16 24:54:17 26:37:1 29:18:2 33:20:8 33:54:2 33:54:5 35:4:2 35:14:2 35:25:2
        39:7:2 39:7:12 40:12:11 43:83:2 43:83:3 45:14:4 47:36:7 47:36:8 47:37:4 47:38:22
        48:16:15 48:16:21 49:14:16 52:44:2 52:44:7 54:2:2 54:2:4 54:2:5 62:3:4"""),
]

# The subject pronoun written at the end of these verbs has the same wrong
# person: 55:50 تَجْرِيَانِ, "you two", beside a verb tagged "they two".
SUBJECTS = [
    ("2MP", "3MP", "2:167:11 7:38:21 48:25:34 59:9:2"),
    ("3MP", "2MP", "11:55:3"),
    ("3MP", "3FP", "2:237:16"),
    ("2D", "3D", "3:122:6 28:23:15 35:41:7 55:50:3"),
    ("3D", "2D", "46:17:6"),
    ("2D", "2MP", "4:171:4 5:77:5"),
]

# 16:92 أَرْبَىٰ مِنْ, "more numerous than": a comparative, tagged as a verb.
NOUNS = {(16, 92, 18): (["PERF", "VF:4", "3MS"], ["MS", "NOM"])}

# Nouns whose family the corpus leaves out or has wrong, said of every place of
# the word: (corpus lemma, root) -> (family, kind). noun_family.py finds them.
DERIVED = {
    # Without a family, while مُهاجِر, مُبارَك or مُعْتَد beside them have theirs.
    ("مُعْتَدي", "عدو"): (8, "ACT_PCPL"),
    ("مُبارَكَة", "برك"): (3, "PASS_PCPL"),
    ("مُخْتال", "خيل"): (8, "ACT_PCPL"),
    ("مُؤْصَدَة", "وصد"): (4, "PASS_PCPL"),
    ("مُضاعَفَة", "ضعف"): (3, "PASS_PCPL"),
    ("مُفَصَّلَة", "فصل"): (2, "PASS_PCPL"),
    ("تَذْكِير", "ذكر"): (2, "VN"),
    ("مُتَجاوِرَة", "جور"): (6, "ACT_PCPL"),
    ("مُقْنِعِي", "قنع"): (4, "ACT_PCPL"),
    ("مُعْتَرّ", "عرر"): (8, "ACT_PCPL"),
    ("مُضْطَرّ", "ضرر"): (8, "PASS_PCPL"),
    ("مُهْلِكِي", "هلك"): (4, "ACT_PCPL"),
    ("مُبَشِّرَة", "بشر"): (2, "ACT_PCPL"),
    ("مُسْوَدَّة", "سود"): (9, "ACT_PCPL"),
    ("مُرْتاب", "ريب"): (8, "ACT_PCPL"),
    ("مُنبَثّ", "بثث"): (7, "ACT_PCPL"),
    ("مُهاجِرَة", "هجر"): (3, "ACT_PCPL"),
    # Verbal nouns of III on فِعال, whose verb the Quran has too: قاتَلَ, جاهَدَ,
    # جادَلَ, عاقَبَ, خاطَبَ, مارَى; and of IV like إِصْباح and إِشْراق.
    ("قِتال", "قتل"): (3, "VN"),
    ("جِهاد", "جهد"): (3, "VN"),
    ("جِدال", "جدل"): (3, "VN"),
    ("عِقاب", "عقب"): (3, "VN"),
    ("خِطاب", "خطب"): (3, "VN"),
    ("مِراء", "مري"): (3, "VN"),
    ("إِبْكار", "بكر"): (4, "VN"),
    # Family I, again beside a twin that has it (ظالِم, عابِد, مَعْلُوم).
    ("ظالِمِي", "ظلم"): (1, "ACT_PCPL"),
    ("عابِدَة", "عبد"): (1, "ACT_PCPL"),
    ("حاضِرِي", "حضر"): (1, "ACT_PCPL"),
    ("مَعْلُومَة", "علم"): (1, "PASS_PCPL"),
    ("يابِسَة", "يبس"): (1, "ACT_PCPL"),
    ("تائِبَة", "توب"): (1, "ACT_PCPL"),
    ("سائِحَة", "سيح"): (1, "ACT_PCPL"),
    ("عاصِفَة", "عصف"): (1, "ACT_PCPL"),
    ("رادِّي", "ردد"): (1, "ACT_PCPL"),
    # With a wrong one.
    ("تَكاثُر", "كثر"): (6, "VN"),
    ("لاقِي", "لقي"): (1, "ACT_PCPL"),
    ("ضِعاف", "ضعف"): (0, ""),  # plural of ضَعِيف
    ("سِراع", "سرع"): (0, ""),  # of سَرِيع
    ("حِداد", "حدد"): (0, ""),  # of حَدِيد, "sharp"
    ("رِعاء", "رعي"): (0, ""),  # of راعٍ, "shepherd"
    ("تَراقِي", "ترق"): (0, ""),  # of تَرْقُوَة, "collar bone"
    ("مَجُوس", "مجس"): (0, ""),  # a foreign name
}

# 7:22 فَدَلَّىٰهُمَا, "he made both of them fall": دَلَّى of the root of دَلْو, "bucket",
# which the corpus files under دَلَّ, "to show". The word it is -> where it was.
# With the marks in the order of the corpus.
MOVED = {(7, 22, 1): ("د\u064eل\u0651\u064e", "دلل")}
_MOVES = [("ROOT:دلل LEM:د\u064eل\u0651\u064e VF:1", "ROOT:دلو LEM:د\u064eل\u0651\u064eى VF:2", "7:22:1")]

_KINDS = {"ACT_PCPL", "PASS_PCPL", "VN"}

_ORDER = ["PERF|IMPF|IMPV", "VF:.*", "PASS", "ROOT:.*", "LEM:.*", "FAM:.*",
          "[123]?[MF]?[SDP]", "MOOD:.*"]


def _rank(tag: str) -> int:
    """The place of a tag of a verb in the order the corpus writes them."""
    return next(k for k, p in enumerate(_ORDER) if re.fullmatch(p, tag))


def _by_place(table: list) -> dict:
    out = collections.defaultdict(list)
    for was, now, places in table:
        for place in places.split():
            out[tuple(map(int, place.split(":")))].append((was.split(), now.split()))
    return out


def _changed(feats: list[str], was: list[str], now: list[str], place) -> list[str]:
    assert all(feats.count(t) == 1 for t in was) and not set(now) & (set(feats) - set(was)), (
        f"{place}: {feats} is not what {was} corrects")
    return [t for t in feats if t not in was] + now


def _nfc(text: str) -> str:
    """Marks may be typed in either order; the corpus has one."""
    return unicodedata.normalize("NFC", text)


def _derived(feats: list[str], family: int, kind: str) -> list[str]:
    """The tags of a noun with the family and the kind that are right."""
    rest = [t for t in feats if t not in _KINDS and not t.startswith("VF:")]
    return ([kind, f"VF:{family}"] if family else []) + rest


def read() -> dict:
    """(surah, ayah) -> word -> [(form, part of speech, tags)] of its pieces."""
    morph = collections.defaultdict(lambda: collections.defaultdict(list))
    verbs, subjects = _by_place(CORRECTIONS + _MOVES), _by_place(SUBJECTS)
    nouns = dict(NOUNS)
    derived = {(_nfc(lemma), root): right for (lemma, root), right in DERIVED.items()}
    unused = set(derived)
    for line in FILE.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        loc, form, pos, joined = line.split("\t")
        s, a, w, _ = (int(x) for x in loc.split(":"))
        place, feats = (s, a, w), joined.split("|")
        if pos == "V":
            for was, now in verbs.pop(place, ()):
                feats = sorted(_changed(feats, was, now, place), key=_rank)
            if place in nouns:
                pos, feats = "N", _changed(feats, *nouns.pop(place), place)
        elif place in subjects and "PRON" in feats and "SUFF" in feats:
            for was, now in subjects.pop(place):
                feats = _changed(feats, was, now, place)
        elif pos == "N":
            word = tuple(_nfc(next((t[len(k):] for t in feats if t.startswith(k)), ""))
                         for k in ("LEM:", "ROOT:"))
            if word in derived:
                feats = _derived(feats, *derived[word])
                unused.discard(word)
        morph[(s, a)][w].append((form, pos, feats))
    left = [*verbs, *subjects, *nouns, *unused]
    assert not left, f"corrections of what is not there: {left}"
    return morph
