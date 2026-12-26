"""Rules that the cases of the nouns are held against, over the whole Quran.

An ending often hides the case: ـَاتِ is accusative or genitive, ـَىٰ any of the
three, and so is a noun with "my" or one that has lost its last ya (صَالِ). There the
corpus has slips, and only the sentence tells. `morphology.check_cases` holds every noun against its own ending;
this file holds the ones with a hidden case against the words around them:

  adjective    has the case of the noun it follows
  joined       a noun joined by و to one of its own kind has its case
  owner        the second noun of "the book of Musa" is genitive
  accusative   after إِنَّ; "in that are signs" of إِنَّ; after a verb that has its
               subject in it (يَعْمَلُونَ ٱلسَّيِّـَٔاتِ); what كانُوا۟ and the like are
  nominative   what is said of هُوَ, هُمْ and the like, or of إِنَّهُمْ, by the next word
  genitive     needs something before it that asks for one
  phrase       words that the Quran repeats have the same cases at each place,
               unless a rule above says why they differ

A rule only finds places to read. None of them corrects anything: a slip belongs in
`CASES` or `CASES_READ` of morphology.py, and a place that is right as it is in
`RIGHT` below. Run alone, this file prints what every rule looked at.
"""
from __future__ import annotations

import collections
import dataclasses
import re

import morphology
from morphology import _MARKS, _SIGNS, _nfc

# Places that a rule reports and that are right, each read in its ayah.
RIGHT = {
    # The word is no adjective of the one before: وَتَمَّتْ كَلِمَتُ رَبِّكَ ٱلْحُسْنَىٰ goes with
    # كَلِمَتُ, لِلَّذِينَ ٱسْتَجَابُوا۟ لِرَبِّهِمُ ٱلْحُسْنَىٰ begins a sentence; كَذَّبَتْ ثَمُودُ ٱلْمُرْسَلِينَ is
    # the object, عِبَادَ ٱللَّهِ ٱلْمُخْلَصِينَ goes with عِبَادَ, قَوْمَ سَوْءٍ فَـٰسِقِينَ with قَوْمَ. 53:18 is read both ways.
    "adjective": """
        7:137:15 13:18:4 15:80:5 21:74:16 26:105:4 26:123:3 26:141:3 26:160:4 26:176:4
        37:40:4 37:74:4 37:128:4 37:160:4 37:169:4 53:18:6""",
    # Joined to a word further back: ذَوِى ٱلْقُرْبَىٰ وَٱلْيَتَـٰمَىٰ, أُو۟لُوا۟ ٱلْقُرْبَىٰ وَٱلْيَتَـٰمَىٰ,
    # وَٱلْكَـٰظِمِينَ ٱلْغَيْظَ وَٱلْعَافِينَ, نَبَاتَ كُلِّ شَىْءٍ ... وَجَنَّـٰتٍ, تِبْيَـٰنًا لِّكُلِّ شَىْءٍ وَهُدًى; or
    # a new pair: وَٱلْعَبْدُ بِٱلْعَبْدِ وَٱلْأُنثَىٰ بِٱلْأُنثَىٰ.
    "joined": """
        2:177:25 2:177:29 2:178:13 3:134:8 4:8:6 6:99:25 6:154:12 12:43:14 12:111:20
        16:89:21 17:21:10 20:71:26 24:22:11 27:33:5 43:33:15 55:54:7""",
    # The word before owns nothing: it is one of those without tanween (نَعْمَآءَ بَعْدَ,
    # وَأُخَرَ يَابِسَـٰتٍ, مَـَٔارِبُ أُخْرَىٰ, رَوَٰسِىَ شَـٰمِخَـٰتٍ, أَكْبَرُ دَرَجَـٰتٍ).
    "owner": "11:10:4 12:43:15 17:21:9 20:18:13 77:27:4",
    # The verb ends a clause, and the noun begins the next: لِّلَّذِينَ أَحْسَنُوا۟ ٱلْحُسْنَىٰ. In 30:10
    # ٱلسُّوٓأَىٰ is what كانَ says of their end.
    "accusative": "10:26:3 30:10:6 41:44:15 57:15:10",
    # هُمُ after كانُوا۟ and the like only adds weight, كَانُوا۟ هُمُ ٱلْغَـٰلِبِينَ, as in ذُرِّيَّتَهُۥ هُمُ
    # ٱلْبَاقِينَ and تَرَنِ أَنَا۠ أَقَلَّ; and مَّا هُنَّ أُمَّهَـٰتِهِمْ, where ما has the force of لَيْسَ.
    "nominative": """
        7:92:13 7:113:11 7:115:10 18:39:16 26:40:7 26:41:12 28:58:17 37:77:4 37:116:4
        43:76:6 53:52:8 58:2:8""",
    # At the start of an ayah: an oath that goes on (فَٱلْجَـٰرِيَـٰتِ يُسْرًا), or a word joined to
    # the ayah before (أَمَدَّكُم بِأَنْعَـٰمٍ وَبَنِينَ, وَجَنَّـٰتٍ وَعُيُونٍ, بِٱلْخُنَّسِ ٱلْجَوَارِ). Joined further back (3:134,
    # 4:127, 24:31), an oath (إِى وَرَبِّىٓ), or after an أَىّ that the corpus gives no case
    # (19:73). 33:53 is read both ways.
    "genitive": """
        3:134:8 4:127:25 10:53:6 19:73:12 24:31:49 26:134:1 33:53:25 34:3:9 37:2:1 37:3:1
        37:46:1 51:1:1 51:2:1 51:3:1 51:4:1 53:37:1 62:3:1 77:2:1 77:3:1 77:4:1 77:5:1
        77:42:1 79:2:1 79:3:1 79:4:1 79:5:1 81:16:1 85:18:1 89:7:1 89:9:1 89:10:1 100:2:1 100:3:1""",
    # The same words in another sentence: يَتْلُوا۟ عَلَيْكُمْ ءَايَـٰتِ ٱللَّهِ, يُجَـٰدِلُ فِىٓ ءَايَـٰتِ ٱللَّهِ.
    "phrase": """
        2:97:17 2:99:4 2:99:5 2:108:8 2:133:20 2:133:21 2:133:22 2:177:25 3:44:15 3:51:3
        3:73:10 3:138:4 4:3:13 4:8:6 5:72:17 5:117:11 6:78:7 6:88:2 7:2:12 7:4:1 7:103:5
        7:105:17 7:134:21 8:42:9 9:72:3 9:72:4 10:75:5 10:75:6 11:117:5 12:6:20 12:6:21
        12:38:4 12:38:5 12:38:6 12:43:14 12:43:15 12:53:11 12:98:5 12:100:17 14:39:9 16:27:7
        17:5:9 18:38:4 19:36:3 19:47:6 19:61:1 20:47:8 20:52:9 24:1:6 24:1:7 26:10:4 26:17:4
        26:62:5 27:2:2 28:36:3 28:43:13 28:48:17 28:62:5 28:74:5 34:50:13 35:1:11 37:59:3
        38:45:3 38:45:4 38:45:5 38:50:1 39:23:22 42:9:11 42:13:15 42:13:16 44:35:5 45:8:2
        45:20:4 48:5:2 48:5:3 48:16:8 53:26:1 54:16:3 54:16:4 54:18:5 54:18:6 54:21:3 54:21:4 54:30:3 54:30:4 57:9:6 57:9:7
        58:7:26 65:11:4 68:34:5""",
}

_CASES = ("NOM", "ACC", "GEN")
_FIXED = {_nfc(word) for word in morphology._FIXED}
# The persons whose verb needs no other subject: "I", "we", "you", and "they" where the
# verb has its ending.
_HAS_SUBJECT = re.compile("1[SP]|2[MF]?[SDP]|3[MF]?[DP]")
_NUMERALS = re.compile("[\u064fو]نَ$|ينَ$|\u064eيْنِ$|\u064eانِ$")


@dataclasses.dataclass
class Word:
    """What the rules ask of a word. Without a noun that has a case, `case` is empty."""

    place: tuple
    pieces: list
    case: str = ""
    form: str = ""  # of the noun, without the signs of recitation
    lemma: str = ""
    tags: tuple = ()
    article: bool = False
    owned: bool = False  # has a pronoun: "their deeds"
    leads: tuple = ()  # the particles written before the noun, but for the article
    can: frozenset = frozenset(_CASES)  # the cases that the ending leaves open

    @property
    def hidden(self) -> bool:
        return bool(self.case) and len(self.can) > 1

    @property
    def bare(self) -> bool:
        return not self.leads

    @property
    def joined(self) -> bool:
        return len(self.leads) == 1 and "CONJ" in self.leads[0]

    @property
    def tanween(self) -> bool:
        return bool(re.search("[\u064b-\u064d]ا?$|\u064bى$", self.form))

    @property
    def owns(self) -> bool:
        """Whether the next noun may be its owner: no article, pronoun or tanween."""
        if self.lemma in ("قَبْل", "بَعْد"):
            return not self.owned and self.form[-1] != "\u064f"
        if self.lemma == "أَيّ":
            return not self.owned and not _MARKS.sub("", self.pieces[-1][0]).endswith("ها")
        return bool(self.case) and not (
            self.article or self.owned or self.tanween or self.lemma in _FIXED
            or {"PN", "INDEF"} & set(self.tags) or _NUMERALS.search(self.form))

    @property
    def definite(self) -> bool:
        return self.article or self.owned or "PN" in self.tags

    @property
    def verb(self) -> list:
        return next((feats for _, pos, feats in self.pieces if pos == "V"), [])

    @property
    def preposition(self) -> bool:
        """Whether it is, or ends in, a preposition that asks for the next noun."""
        _, pos, feats = self.pieces[-1]
        return pos == "P" and "P" in feats and "PREF" not in feats

    @property
    def inna(self) -> bool:
        """Whether it is إِنَّ or a sister, without a pronoun of its own."""
        _, pos, feats = self.pieces[-1]
        return pos == "P" and "ACC" in feats and "FAM:إِنّ" in feats


def _left_open(word: Word, tanween: set) -> frozenset:
    """The cases that the ending of the noun allows."""
    number = next((t[-1] for t in word.tags if re.fullmatch("[MF]?[SDP]", t)), "")
    text, last = word.form, word.form[-1:]
    if word.lemma in _FIXED or any("1S" in feats for _, _, feats in word.pieces if "SUFF" in feats):
        return frozenset(_CASES)
    if number == "D":
        return frozenset({"NOM"} if re.search("[ا\u0670](نِ)?$", text) else {"ACC", "GEN"})
    if re.search("ين(\u064e)?$|\u0650[ىي]$", text) and number == "P" and word.lemma not in morphology._IN_YA:
        return frozenset({"ACC", "GEN"})
    if re.search("ون(\u064e)?$", text) and number == "P":
        return frozenset({"NOM"})
    long = morphology._LONG.get(_MARKS.sub("", text)[-1:])
    if word.lemma in morphology._OF_FIVE and number not in ("P", "D") and long:
        return frozenset({long})
    if number == "P" and re.search("[\u064e\u0670]ا?ت[\u064d\u0650]$", text) and word.lemma != "بَيْت":
        return frozenset({"ACC", "GEN"})
    if last in ("\u064f", "\u064c"):
        return frozenset({"NOM"})
    if last == "\u0650":
        # صَالِ and ٱلْجَوَارِ, participles that have lost the ya of their root, show no case.
        root = next((t[5:] for t in word.tags if t.startswith("ROOT:")), "")
        weak = "ACT_PCPL" in word.tags and root[-1:] in ("و", "ي") and not re.search("[ةت\u0621]\u0650$", text)
        return frozenset({"NOM", "GEN"} if weak else {"GEN"})
    if last == "\u064d":  # هَادٍ, "a guide", is any of the two
        return frozenset({"NOM", "GEN"} if word.case == "NOM" else {"GEN"})
    if re.search("\u064bا?$", text):
        return frozenset({"ACC"})
    if last == "\u064e":
        # A genitive too of names and other words that never have a tanween.
        certain = word.article or word.owned or _MARKS.sub("", text) in tanween
        return frozenset({"ACC"} if certain else {"ACC", "GEN"})
    return frozenset(_CASES)


def _read(morph: dict) -> list[list[Word]]:
    """The words of every ayah."""
    ayahs, tanween = [], set()
    for ayah, words in sorted(morph.items()):
        line = []
        for w in sorted(words):
            word = Word((*ayah, w), words[w])
            for k, (form, pos, feats) in enumerate(words[w]):
                case = next((t for t in feats if t in _CASES), "")
                if pos != "N" or not case or "PRON" in feats:
                    continue
                word.case, word.tags = case, tuple(feats)
                word.form = _SIGNS.sub("", form).replace("ا\u06df", "")
                word.lemma = next((_nfc(t[4:]) for t in feats if t.startswith("LEM:")), "")
                word.article = any("DET" in f for _, _, f in words[w][:k])
                word.owned = any("PRON" in f and "SUFF" in f for _, _, f in words[w][k + 1:])
                word.leads = tuple(f for _, _, f in words[w][:k] if "DET" not in f)
                if not word.article and not word.owned and re.search("[\u064b-\u064d\u0650]ا?$", word.form):
                    tanween.add(_MARKS.sub("", word.form.removesuffix("ا")))
                break
            line.append(word)
        ayahs.append(line)
    for line in ayahs:
        for word, after in zip(line, [*line[1:], None]):
            if word.case:
                word.can = _left_open(word, tanween)
            if word.owns and word.form.endswith("\u0650") and not (after and after.bare and any(
                    pos == "N" and "PRON" not in feats for _, pos, feats in after.pieces)):
                # Nothing that it could belong to: وَعِيدِ may be "My threat".
                word.can = frozenset(_CASES)
    return ayahs


def _starts_with_preposition(word: Word) -> bool:
    _, pos, feats = word.pieces[0]
    return pos == "P" and "P" in feats


def _expected(line: list[Word], k: int):
    """(rule, case it asks for, the word that asks) for the noun at `k`."""
    word = line[k]
    before = line[k - 1] if k else None
    if any("P" in feats for feats in word.leads):
        yield "genitive", "GEN", word
    if before is None:
        return
    called = any("VOC" in feats for _, _, feats in before.pieces)
    if word.bare:
        if before.preposition:
            yield "genitive", "GEN", before
        if before.owns and word.hidden:
            yield "owner", "GEN", before
        if before.inna:
            yield "accusative", "ACC", before
        if before.verb and _HAS_SUBJECT.search(" ".join(before.verb)) and word.lemma != "أَيّ":
            said = "ROOT:قول" in before.verb  # قُل رَّبِّىٓ أَعْلَمُ
            if not said:
                yield "accusative", "ACC", before
        subject = before.pieces[-1][2]
        if "PRON" in subject and word.lemma not in _FIXED and (
                "SUFF" not in subject and not any("P" in feats for _, _, feats in before.pieces)
                or any("FAM:إِنّ" in feats and "ACC" in feats for _, _, feats in before.pieces)):
            yield "nominative", "NOM", before
        if before.case and not called and before.lemma not in _FIXED:
            alike = word.article and before.definite or not word.definite and not before.definite
            of_inna = k > 1 and line[k - 2].inna
            if alike and not of_inna and ("ADJ" in word.tags or word.tags[0] == "PASS_PCPL"):
                yield "adjective", before.case, before
    if word.joined and before.case:
        same = (word.article, word.owned, "PN" in word.tags) == (
            before.article, before.owned, "PN" in before.tags)
        if same:
            yield "joined", before.case, before
    # إِنَّ فِى ذَٰلِكَ لَـَٔايَـٰتٍ
    if not before.owns and not before.preposition and "ADJ" not in word.tags and all("EMPH" in feats for feats in word.leads):
        for back in (2, 3):
            if k >= back and line[k - back].inna and _starts_with_preposition(line[k - back + 1]):
                yield "accusative", "ACC", line[k - back]


def _licensed(line: list[Word], k: int) -> bool:
    """Whether a genitive has something before it that may ask for it: one of the rules,
    or another genitive that it follows, is joined to or describes."""
    word = line[k]
    if any(rule in ("genitive", "owner") for rule, _, _ in _expected(line, k)):
        return True
    if k == 0:
        return False  # if it goes on from the ayah before, that is for a reader
    before = line[k - 1]
    if "أَجْمَع" in word.lemma:
        return True
    if before.case == "GEN":
        return True
    if any("P" in f and p == "P" for _, p, f in before.pieces):
        # وَكُفْرٌۢ بِهِۦ وَٱلْمَسْجِدِ goes on; in وَإِلَيْهِ مَـَٔابِ the preposition has its word.
        return "PRON" not in before.pieces[-1][2] or bool(word.leads) or not word.owns
    # هَـٰذِهِ ٱلدُّنْيَا: what asks for it stands before the word for "this".
    if "DEM" in before.pieces[-1][2] or any("DEM" in f for _, _, f in before.pieces):
        return k > 1 and (line[k - 2].preposition or line[k - 2].owns)
    # After a joining word of its own (أَوْ, لا), or further on in a row.
    back = line[max(0, k - 5):k]
    return not before.verb and any(w.case == "GEN" for w in back) and not (
        before.case and before.case != "GEN" and not before.owned)


def _spelled(word: Word) -> str:
    text = _SIGNS.sub("", "".join(form for form, _, _ in word.pieces))
    return re.sub("^(.)\u0651", r"\1", text)


def _phrases(ayahs: list) -> dict:
    """The words of two that stand in the Quran more than once."""
    found = collections.defaultdict(list)
    for line in ayahs:
        for k in range(len(line) - 1):
            found[f"{_spelled(line[k])} {_spelled(line[k + 1])}"].append((line, k))
    return {text: places for text, places in found.items() if len(places) > 1}


def look(morph: dict) -> tuple[dict, dict]:
    """What the rules report, and how many hidden cases each of them settles."""
    ayahs = _read(morph)
    reports = {rule: {} for rule in RIGHT}
    settled = collections.defaultdict(set)

    def note(rule: str, word: Word, text: str) -> None:
        reports[rule].setdefault(word.place, f"{word.form}: {word.case}, {text}")

    for line in ayahs:
        # First what an ending or a word that governs the noun settles, then the rules
        # that lean on a neighbour, whose own case may be the slip.
        certain = {word.place for word in line if word.case and not word.hidden}
        for governed in (True, False):
            for k, word in enumerate(line):
                if not word.case:
                    continue
                for rule, case, by in _expected(line, k):
                    if (rule in ("adjective", "joined")) == governed:
                        continue
                    if word.hidden and case == word.case:
                        if governed or by.place in certain:
                            settled[rule].add(word.place)
                            certain.add(word.place)
                    elif case != word.case and (governed and word.hidden or not governed
                                                and not {word.place, by.place} <= certain):
                        note(rule, word, f"but {case} after {_spelled(by)}")
        for k, word in enumerate(line):
            if word.hidden and word.case == "GEN" and not _licensed(line, k):
                note("genitive", word, "and nothing asks for one")
    known = set().union(*settled.values())
    for text, places in _phrases(ayahs).items():
        for at in (0, 1):
            words = [line[k + at] for line, k in places if line[k + at].case]
            if len({w.case for w in words}) < 2:
                continue
            for word in words:
                if word.hidden and word.place not in known:
                    others = sorted({w.case for w in words} - {word.case})
                    note("phrase", word, f"elsewhere {' and '.join(others)} in {text}")
    return reports, settled


def check(morph: dict) -> None:
    """Stops at every report that is not in `RIGHT`, and names the places there that no
    rule reports any more."""
    reports, settled = look(morph)
    slips, idle = [], []
    for rule, found in reports.items():
        right = set(morphology._places(RIGHT[rule]))
        slips += [f"{s}:{a}:{w} {text} ({rule})"
                  for (s, a, w), text in found.items() if (s, a, w) not in right]
        idle += [f"{s}:{a}:{w} ({rule})" for s, a, w in sorted(right - found.keys())]
    assert not slips, "nouns to look at, see case_checks.py:\n  " + "\n  ".join(slips)
    if idle:
        print("no longer needed in RIGHT of case_checks.py:", ", ".join(idle))
    print("hidden cases that a rule settles:", len(set().union(*settled.values())),
          {rule: len(places) for rule, places in settled.items()})


if __name__ == "__main__":
    for rule, found in look(morphology.read())[0].items():
        print(rule, len(found))
        for (s, a, w), text in found.items():
            print(f"  {s}:{a}:{w} {text}")
