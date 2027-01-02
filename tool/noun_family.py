"""Looks for nouns whose verb family the corpus leaves out or has wrong.

A participle or a verbal noun shows its family by its shape, once the root is
known: مُعْتَدٍ of عدو can only be of VIII. `check` compares the family every noun has
in the app's data with that. What it finds belongs in `DERIVED` of morphology.py,
or, if the noun only looks like one, in the lists here; the build stops until it
is in one of them. The shape is that of the word the app shows (spelling.py), the
lists name it as the corpus does.
"""
import collections
import unicodedata

from morphology import DERIVED
from verb_citation import (
    A, HAMZA, I, SHADDA, U, letters, perfects, plain, present_stems, root_type)

# Not participles or verbal nouns, although they look it.
NO_FAMILY = {
    "مُحَمَّد",  # a name
    "تَسْنِيم",  # a name, a spring in Paradise
    "مُصَلًّى",  # a place; the grammars take it for the noun of place of II
}
# On فِعال like the verbal nouns of III, beside a verb of III, but of family I or
# plain nouns. خِلاف is "opposite sides" or "behind" in the Quran, and فِداء may be
# of I as well.
NOT_OF_THREE = {"كِتاب", "كِتابِي", "خِلاف", "رِباط", "فِداء", "عِشار"}
# The same word as a participle or a verbal noun but for its ending, with a meaning
# of its own (بَسْطَة, "abundance"), or for doing something once: زَجْرَة, "a single shout".
NOT_TWINS = {"طائِفَة", "والِد", "والِدَي", "فاكِهَة", "مَرَّة", "زَجْرَة", "بَطْشَة", "دَكَّة", "بَصطَة",
             "قِيامَة"}
# Rightly of their family, in a shape `shapes` does not know: plurals (فُجّار, جَوار,
# رَواسِي), intensive forms (تَوّاب, أَفّاك), a spelling of the Quran (مُؤْصَدَة with a hamza)
# and verbal nouns that lost a letter (إِقام).
OTHER_SHAPES = {
    "تَوّاب", "حُكّام", "حَفِيظ", "فَعّال", "رَواسِي", "أَفّاك", "فُجّار", "جَوار", "حَمّالَة",
    "مَبْسُوطَتان", "مُتَحَيِّز", "مُؤْصَدَة", "مُنشَآت", "إِقامَت", "إِقام", "كِذّاب",
}


def _nfc(words: set[str]) -> set[str]:
    """Marks may be typed in either order; the corpus has one."""
    return {unicodedata.normalize("NFC", w) for w in words}


NO_FAMILY, NOT_OF_THREE, NOT_TWINS, OTHER_SHAPES = map(
    _nfc, (NO_FAMILY, NOT_OF_THREE, NOT_TWINS, OTHER_SHAPES))
# Looked at, and rightly without a family.
NO_FAMILY |= _nfc({lemma for (lemma, _), (family, _) in DERIVED.items() if not family})

_ENDINGS = ("ة", A + "ت", "ت", "ي", I + "ي", U + "وا", U + "و", "و", "تان", A + "ين", "ين", A + "ون", "ان")


def shapes(root: str) -> dict:
    """The participles and verbal nouns of a root of three letters, in the plain
    spelling: form -> {(family, kind)}. Of family I only the participles."""
    out = collections.defaultdict(set)

    def add(family, kind, *forms):
        for form in forms:
            out[plain(form)].add((family, kind))

    a, b, c = letters(root)
    weak = c in "وي"
    b_ = HAMZA if b in "وي" and root != "سوي" else b
    add(1, "ACT_PCPL", a + "ا" + b_ + I + ("ي" if weak else c), a + "ا" + b + I + ("ي" if weak else c),
        a + "ا" + (b + SHADDA if b == c else b_ if weak else b_ + I + c))
    add(1, "PASS_PCPL", *(
        [f"م{A}{a}{b}{I}ي{SHADDA}", f"م{A}{a}{b}{U}و{SHADDA}"] if weak
        else [f"م{A}{a}{U}و{c}", f"م{A}{a}{I}ي{c}"] if b in "وي" else [f"م{A}{a}{b}{U}و{c}"]))
    for family in range(2, 11):
        for kind, vowel in (("ACT_PCPL", I), ("PASS_PCPL", A)):
            if family not in (5, 6):
                add(family, kind, *("م" + U + stem for stem in present_stems(root, family, vowel)))
                continue
            long, middle = (A, b + SHADDA) if family == 5 else ("ا", b)
            for start in ("ت" + A + a + long, a + SHADDA + long):
                last = ("", "ي", "ى") if weak else (c,)
                add(family, kind, *(f"م{U}{start}{middle}{vowel}{e}" for e in last))
    end = "ا" + (HAMZA if weak else c)
    glide = "ي" if b in "وي" else b
    add(2, "VN", f"ت{A}{a}{b}{I}ي{c}", f"ت{A}{a}{b}{I}{'ي' if weak else c}{A}ة",
        f"ت{A}{a}{I}{b}{SHADDA}{A}ة")
    add(3, "VN", a + I + b + end)
    add(4, "VN", HAMZA + I + ("ي" if a in "وي" + HAMZA else a) + b + end)
    add(5, "VN", f"ت{A}{a}{A}{b}{SHADDA}{U}{c}")
    add(6, "VN", f"ت{A}{a}ا{b}" + (I + "ي" if weak else U + c), f"ت{A}{a}ا{b}" + ("" if weak else U + c))
    add(7, "VN", f"ان{a}{I}{glide}{end}")
    add(10, "VN", f"است{I}{a}{b}{end}")
    for perfect in perfects(root, 8):
        # اِفْتَعَلَ, اِفْتِعال
        start = perfect[:len(plain("ا" + a + "ت"))] if a not in "وي" + HAMZA else perfect[:3]
        add(8, "VN", f"{start}{I}{glide}{end}")
    return out


def _stems(lemma: str) -> set[str]:
    """The word in the plain spelling, also without the ending of a feminine, a
    plural or a noun before its possessor."""
    whole = plain(lemma).replace(A + "ة", "ة")
    cut = {whole.removesuffix(e) for e in _ENDINGS} | {whole.removesuffix("ة") + A + "ة"}
    return cut | {s + I + "ي" for s in cut} | {s + "ى" for s in cut}


def check(nouns: list) -> None:
    """`nouns`: (word of the corpus, word shown, root, family, kind, families of the
    verbs of its root)."""
    twins = collections.defaultdict(set)
    known = {}
    for _, shown, root, family, _, _ in nouns:
        if len(root) == 3:
            twins[(root, min(_stems(shown), key=len))].add(family)
    slips = []
    for lemma, shown, root, family, kind, verbs in nouns:
        if len(root) != 3 or family > 10:
            continue
        if root not in known:
            known[root] = shapes(root)
        found = set().union(*(known[root].get(s, ()) for s in _stems(shown)))
        lemma = unicodedata.normalize("NFC", lemma)
        if family:
            # Verbal nouns of I have many shapes, and verb-like nouns none.
            if (family, kind) not in found and lemma not in OTHER_SHAPES and (
                    kind != "NV" and (family, kind) != (1, "VN")):
                slips.append(f"{lemma} ({root}): {family} {kind}, looks like {sorted(found)}")
            continue
        found = {(f, k) for f, k in found if f > 1 and ((f, k) != (3, "VN") or 3 in verbs)}
        if found and lemma not in NO_FAMILY | NOT_OF_THREE:
            slips.append(f"{lemma} ({root}): no family, looks like {sorted(found)}")
        elif twins[(root, min(_stems(shown), key=len))] - {0} and lemma not in NOT_TWINS:
            slips.append(f"{lemma} ({root}): no family, unlike its twin")
    assert not slips, "nouns to look at, see noun_family.py:\n  " + "\n  ".join(slips)
