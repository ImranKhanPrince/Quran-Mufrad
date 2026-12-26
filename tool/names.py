"""Names in the English glosses: which words are names, and the names that
English readers know the people and books of the Quran by.
"""
import collections
import re
import unicodedata

_TOKEN = re.compile(r"[^\W\d_]+(?:['’-][^\W\d_]+)*")

# Ordinary English words that the glosses write with a capital in the middle of
# a phrase, out of reverence and not because they name someone: "the Book",
# "All-Mighty". The pronouns of Allah ("He", "We") are among them.
ORDINARY = frozenset("""
absolute acceptor all-accomplisher all-appreciative all-aware all-capable all-encompassing
all-hearer all-hearing all-knower all-knowing all-mighty all-powerful all-praiseworthy all-provider
all-seer all-strong all-subtle all-sufficient all-wise allah-fearing alone ancient angel angels
appreciative approaching best-knower bestower blaze blazing book books bounties bounty calamity
children cleaver command commandment countenance creator creators criterion crusher day deafening
deciders delight disposer elephant eternity event ever-living expanders fashioner favor fire flames
forbearing forgiver forgivers forgiving garden gardens giver glorious god god-conscious god-fearing
grace gracious grip he hereafter high holy hour house inevitable irresistible judgment keeper knower
last lote loving maintainer majesty merciful mercy message messages messenger messenger's messengers
monument most oft-forgiving oft-pardoning oft-returning originator ours overwhelming pilgrimage
possessor powerful praiseworthy predominant prophet prophethood prophets protector providers reality
reckoner reckoners recorders register responders resurrection rocky scorching scripture scriptures
self-subsisting self-sufficient senders signs sovereign sovereignty spirit spreaders striking
subjugator subtle supreme surah sustainer symbols tablet threat throne tract trustee unapparent verse
verses watchful we wise
easts wests
""".split())

# Names that stand only at the start of a gloss, of words the corpus does not mark
# as proper nouns: a spring and a river of Paradise, and the record of the good.
AT_THE_START = {"tasneem": "Tasneem", "al-kauthar": "Al-Kauthar", "illiyin": "Illiyin"}

# The common English name of someone or something the Quran names, for the
# search alone: "moses" finds مُوسَى, whose gloss is "Musa". Where the gloss has
# the English name (Ishmael, Isaac, Elijah), the Arabic one in Latin letters.
# By the dictionary word of the corpus. Left out are names whose bearer is a
# matter of opinion: Idris (Enoch), Shuaib (Jethro), Dhul-Kifl (Ezekiel).
IN_ENGLISH = {
    "مُوسَى": "moses",
    "إِبْراهِيم": "abraham",
    "عِيسَى": "jesus",
    "مَسِيح": "christ",
    "مَرْيَم": "mary",
    "نُوح": "noah",
    "لُوط": "lot",
    "يُوسُف": "joseph",
    "يَعْقُوب": "jacob",
    "إِسْحاق": "ishaq",
    "إِسْماعِيل": "ismail",
    "داوُد": "david",
    "سُلَيْمان": "solomon",
    "هارُون": "aaron",
    "زَكَرِيّا": "zechariah zachariah",
    "يَحْيَى": "john",
    "أَيُّوب": "job",
    "يُونُس": "jonah",
    "إِلْياس": "ilyas",
    "عُزَيْر": "ezra",
    "طالُوت": "saul",
    "جالُوت": "goliath",
    "فِرْعَوْن": "pharaoh",
    "قارُون": "korah",
    "جِبْرِيل": "gabriel",
    "مِيكال": "michael",
    "شَيْطان": "satan",
    "تَوْراة": "torah",
    "إِنجِيل": "gospel",
    "زَبُور": "psalms",
    "قُرْءان": "koran",
    "مَدْيَن": "midian",
    "سَبَإ": "sheba",
    "يَأْجُوج": "gog",
    "مَأْجُوج": "magog",
    "رُوم": "byzantines",
    "قُرَيْش": "quraysh",
    "مَكَّة": "mecca",
    "بَكَّة": "mecca",
    "يَثْرِب": "medina",
    "كَعْبَة": "kaaba",
    "رَمَضان": "ramadan",
}
# Marks may be typed in either order; the corpus has one.
IN_ENGLISH = {unicodedata.normalize("NFC", k): v for k, v in IN_ENGLISH.items()}


class Names:
    """Collects how the glosses of the whole Quran write each word."""

    def __init__(self) -> None:
        # word in lower case -> spelling -> places, inside and at the start
        self._inside = collections.defaultdict(collections.Counter)
        self._first = collections.defaultdict(collections.Counter)

    def add(self, gloss: str, proper_noun: bool) -> None:
        """A gloss as the source has it. At its start any word may have a
        capital, so that counts only for a proper noun."""
        for k, word in enumerate(_TOKEN.findall(gloss)):
            if k:
                self._inside[word.lower()][word] += 1
            elif proper_noun:
                self._first[word.lower()][word] += 1

    def spellings(self) -> dict[str, str]:
        """Every name in lower case -> as it is written."""
        out = dict(AT_THE_START)
        for word in {**self._inside, **self._first}:
            counts = self._inside.get(word) or self._first[word]
            capital = sum(n for w, n in counts.items() if w[0].isupper())
            if 2 * capital > sum(counts.values()) and word not in ORDINARY:
                out[word] = max((w for w in counts if w[0].isupper()), key=counts.get)
        return out


def write(gloss: str, spellings: dict[str, str]) -> str:
    """`gloss`, which is in lower case, with its names as they are written."""
    gloss = _TOKEN.sub(lambda m: spellings.get(m[0], m[0]), gloss)
    return re.sub(r"\bmount (?=[A-Z])", "Mount ", gloss)
