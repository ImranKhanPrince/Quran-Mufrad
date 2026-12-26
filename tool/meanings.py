"""The English meaning of every dictionary word, chosen from the glosses of its
places in the Quran.

First the sense: the English word that translates the most places, whatever form
the word has there. Then the wording: among the places with that sense the one
that stands closest to the dictionary form, so that أَنفَقَ is "he spent" and not
"they spend". Without the first step a word that stands once in its plain form
and forty times in others would have the meaning of that one place: بَرّ,
"righteous" once, but "land" in twelve of its places.

Where this still gives a meaning that misleads, `BY_HAND` says which of the
word's glosses is right.
"""
from __future__ import annotations

import collections
import dataclasses
import re
import unicodedata

import search_index

# (corpus lemma, root) -> one of the glosses the word has in the Quran.
BY_HAND = {
    # Words that work with their neighbours, whose glosses are mostly function words.
    ("ذا", ""): "this",
    ("أَيّ", "أيي"): "which",
    ("لَعَلّ", ""): "perhaps",
    ("و", ""): "while",
    ("بَعْض", "بعض"): "some",
    ("تَحْت", "تحت"): "under",
    ("لَدَى", ""): "at",
    ("لَدُن", "لدن"): "from",
    # The usual gloss is a name, a title or a phrase, or fits only some of the places.
    ("شَيْطان", "شطن"): "devil",
    ("حَرام", "حرم"): "sacred",
    ("آباء", "أبو"): "fathers",
    ("زَوْج", "زوج"): "a spouse",
    ("والِد", "ولد"): "a father",
    ("كَتَبَ", "كتب"): "have written",
    ("أَوْصا", "وصي"): "instructs you",
    ("أُفِكَ", "أفك"): "to turn us away",
    ("بَوَّأَ", "بوأ"): "we settled",
    ("قَدَّرَ", "قدر"): "determined",
    ("بَغْي", "بغي"): "rebellion",
    ("وَضَعَ", "وضع"): "lays down",
    ("تَوَفَّى", "وفي"): "take them in death",
    ("وَعَظْ", "وعظ"): "he admonishes you",
    ("كَبُرَ", "كبر"): "great",
    ("اهْجُرْ", "هجر"): "avoid",
    ("أَدْنَى", "دنو"): "nearer",
    ("سَلَم", "سلم"): "peace",
    ("فَصْل", "فصل"): "judgment",
    ("مِيقات", "وقت"): "appointment",
    ("صَنَعُ", "صنع"): "make",
    ("أَخَّرَ", "أخر"): "we delay",
    ("شاكِر", "شكر"): "grateful",
    ("يُؤاخِذُ", "أخذ"): "he takes you to task",
    # In English a passive at the places where the verb stands in its dictionary form.
    ("أَضَلَّ", "ضلل"): "led astray",
    ("ادّارَكَ", "درك"): "they had overtaken one another",
    # Clearer in another wording of the same sense.
    ("تَلَى", "تلو"): "recite",
    ("اسْتَوَى", "سوي"): "be equal",
    ("بَيْع", "بيع"): "trade",
    ("خِلال", "خلل"): "their midst",
    ("عَجِبُ", "عجب"): "they wonder",
    ("سُيِّرَتْ", "سير"): "enables you to travel",
    ("طَلَعَ", "طلع"): "has he looked",
    ("يُعَمَّرُ", "عمر"): "we grant him long life",
    ("اطْمَأَنَّ", "طمأن"): "feel satisfied",
    ("غالِب", "غلب"): "victorious",
    ("عامِل", "عمل"): "a worker",
    ("مُسْتَكْبِر", "كبر"): "arrogant",
    ("سَفِيه", "سفه"): "the foolish",
    ("بَعْل", "بعل"): "her husband",
    ("دُعاء", "دعو"): "the call",
    # Rare, but right: every place has an English word of its own.
    ("جَهْر", "جهر"): "publicly",
    ("يُنقَصُ", "نقص"): "diminishes",
    ("يَنۢبَغِي", "بغي"): "is appropriate",
    ("عَرَضَ", "عرض"): "he displayed them",
    ("أَوْلَى", "ولي"): "nearer",
}
BY_HAND = {tuple(unicodedata.normalize("NFC", s) for s in k): v for k, v in BY_HAND.items()}

# A meaning is listed for review if it stands for less than one place in FEW, of
# at least MANY.
MANY, FEW = 5, 5

RANKS = 5
PLURAL_OR_DUAL = re.compile("[123]?[MF]?[DP]")
_TO_BE = re.compile(
    r"\((?:[^)]* )??((?:(?:will|would|shall|can|could|to|has|have|had) )*"
    r"(?:is|are|was|were|be|been))\) (\w+)")


def _passive(gloss: str) -> re.Match | None:
    """Finds "(was) extinguished"; not "(is) coming" or "(are) patient"."""
    m = _TO_BE.search(gloss)
    word = m[2].lower() if m else ""
    participle = word.endswith("ed") or word in ("cut", "put", "cleft") or (
        search_index.IRREGULAR.get(word, word) != word)
    return m if participle else None


def bare_gloss(text: str) -> str:
    """Gloss without the translator's bracketed additions, for dictionary use."""
    t = re.sub(r"\([^)]*\)", "", text)
    t = re.sub(r"\[[^\]]*\]", "", t)
    return re.sub(r"\s+", " ", t).strip(" ,;:-")


def without_conjunction(gloss: str, segments: list) -> str:
    """The gloss of a word that begins with the prefix و or ف, without the
    English for that prefix: "and grass" -> "grass"."""
    form, pos, feats = segments[0]
    if pos != "P" or "PREF" not in feats or form[0] not in "وف":
        return gloss
    return re.sub(r"^(and|so|then|but|or)\b[\s,]*(?=\w)", "", gloss, flags=re.IGNORECASE)


def plainness(segments: list, main: int) -> int:
    """How close a word of the text is to the dictionary form of its lemma.
    0: it is that form: a verb in the active perfect, 3rd person masculine
    singular, or a word in the singular, with nothing attached. 1: the same
    after و or ف. 2: a noun like that after the article. 3: some other form
    with nothing attached. 4: anything else."""
    _, pos, feats = segments[main]
    before, after = segments[:main], segments[main + 1:]
    if pos == "V":
        plain = "PERF" in feats and "PASS" not in feats and "3MS" in feats
    else:
        plain = not (pos == "N" and any(PLURAL_OR_DUAL.fullmatch(f) for f in feats))
    if after:
        return 4
    if not before:
        return 0 if plain else 3
    if plain and len(before) == 1 and before[0][1] == "P":
        if "CONJ" in before[0][2]:
            return 1
        if "DET" in before[0][2] and pos == "N":
            return 2
    return 4


@dataclasses.dataclass
class Said:
    """What the gloss of one place says of its word."""

    gloss: str  # bare, in lower case; "" if all of it is in brackets
    rank: int
    verb: bool
    passive: bool  # the form, or the English once its brackets are gone

    @staticmethod
    def of(gloss: str, segments: list, main: int) -> Said:
        _, pos, feats = segments[main]
        turned = _passive(gloss) if pos == "V" else None
        if turned:
            # Without its brackets "it (was) extinguished" would say the opposite.
            gloss = f"{gloss[:turned.start()]}{turned[1]} {gloss[turned.start(2):]}"
        return Said(
            without_conjunction(bare_gloss(gloss), segments).lower(), plainness(segments, main),
            pos == "V", pos == "V" and ("PASS" in feats or turned is not None))


def _senses(gloss: str) -> set[str]:
    return {search_index.stem(w) for w in search_index.gloss_words(gloss)}


def _wording(said: list[Said], words: collections.Counter, is_verb: bool,
             senses: set[str] = frozenset()) -> str:
    """The gloss of a dictionary word from those of its places, `said`, the
    plainest first. Where the word stands in its dictionary form the most frequent
    meaning wins, whether it reads "guided" or "he guided", in its most frequent
    wording. Of equally frequent ones of a verb it is the one that comes closest
    to its other places; `words` counts the English words of all of them. A word
    that never stands in that form has the most frequent gloss of all, first of
    places with nothing attached to it; or, if `senses` are given, the one that
    says least besides them: "husbands", not "with my husband"."""
    def meaning(gloss):
        return re.sub(r"^(he|a|an|the|allah) (?=\w)", "", gloss)

    def without_subject(gloss):
        # The subject of a verb is a word of its own: "Allah extends".
        return re.sub(r"^allah (?=\w)", "", gloss) if is_verb else gloss

    def usual(text):
        found = search_index.gloss_words(text)
        return sum(words[w] for w in found) / max(len(found), 1)

    def choose(counter):
        votes = collections.Counter()
        for gloss, n in counter.items():
            votes[meaning(gloss)] += n
        best = max(votes, key=lambda m: (votes[m], usual(m) if is_verb else 0))
        gloss = max((g for g in counter if meaning(g) == best), key=counter.get)
        return without_subject(gloss)

    glosses = [collections.Counter() for _ in range(RANKS)]
    for p in said:
        glosses[p.rank][p.gloss] += 1
    # "and not he delayed" for لَبِثَ alone: words of its neighbours.
    joined = re.compile(r"(and|so|but) \w")
    for counter in glosses[:3]:
        own = {g: n for g, n in counter.items() if not joined.match(g)}
        if own:
            return choose(own)
    if senses and any(glosses[3:]):
        others = sum(glosses[3:], collections.Counter())
        return without_subject(min(others, key=lambda g: (
            sum(search_index.stem(w) not in senses for w in meaning(g).split()), -others[g])))
    for counter in glosses:
        if counter:
            return without_subject(counter.most_common(1)[0][0])
    return ""


class Chooser:
    """Chooses the meanings, and keeps those that a reader should look at."""

    def __init__(self) -> None:
        self._left = dict(BY_HAND)
        self.rare = []  # (share, places, word, meaning, its glosses)

    def gloss(self, key: tuple, shown: str, places: list[Said], is_verb: bool, passive: bool) -> str:
        """The meaning of the word `key`, which the app shows as `shown`;
        `passive` if that is a passive on purpose (نُصِبَ)."""
        # A noun the corpus files under a verb does not say what the verb means:
        # أَحْصَىٰ of 18:12, "best calculated".
        said = [p for p in places if p.gloss and (p.verb or not is_verb)]
        words = collections.Counter(w for p in said for w in search_index.gloss_words(p.gloss))
        senses = collections.Counter(x for p in said for x in _senses(p.gloss))
        if is_verb and len(senses) > 1:
            del senses["allah"]  # the subject, not the verb
        most = max(senses.values(), default=0)
        usual = {x for x, n in senses.items() if n * 2 >= most}
        # A passive says the opposite of the active verb shown: "he was wronged" of
        # ظَلَمَ. It speaks only if nothing else does.
        active = [p for p in said if passive or not p.passive]
        speaking = active if is_verb and active else said
        chosen = _wording(speaking, words, is_verb)
        if chosen and not _senses(chosen) & usual:
            sensible = [p for p in speaking if _senses(p.gloss) & usual]
            chosen = _wording(sensible, words, is_verb, usual) or chosen
        if key in self._left:
            chosen = self._left.pop(key)
            assert any(chosen == p.gloss for p in said), f"{shown} never means {chosen}"
        elif said:
            share = max((senses[x] for x in _senses(chosen)), default=0) / len(said)
            if len(said) >= MANY and share * FEW < 1:
                self.rare.append((share, len(said), shown, chosen, collections.Counter(
                    p.gloss for p in said)))
        return chosen

    def report(self) -> None:
        assert not self._left, f"no such words: {list(self._left)}"
        print(f"meanings that stand for less than one place in {FEW}: {len(self.rare)}")
        for share, n, shown, chosen, glosses in sorted(self.rare, key=lambda r: r[0]):
            print(f"  {shown} {n} places, {share:.0%}: {chosen} | "
                  + ", ".join(f"{g} {k}" for g, k in glosses.most_common(12)))
