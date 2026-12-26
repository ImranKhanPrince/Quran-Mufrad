"""The hidden text the dictionary search looks through: for every dictionary
word the spellings it has in the Quran, and the English words that translate it.

Arabic is stored folded: no vowel marks, one letter for every hamza (ء), one
for ى and ي and for ة and ه. The app folds what the user types in the same way
(`foldArabic` in lib/core/grammar.dart); the first of the `spellings` of a form
must be what that function makes of it.

The Quran's spelling differs from the one on a keyboard, mostly by an alif that
is only a small mark (ٱلْكِتَـٰبُ, typed الكتاب). A form is stored in every such
spelling.
"""
import collections
import itertools
import re

HAMZA = "ء"

# What may be typed for a piece of a Quranic form; the plain folding first.
_PIECES = [
    ("وٰ", ("و", "ا")),  # ٱلصَّلَوٰةَ, الصلاة; not the وَٰ of ٱلسَّمَـٰوَٰتِ
    ("ىٰ(?=.)", ("ي", "ا")),  # هَدَىٰهُمْ, هداهم
    ("ىٰ", ("ي",)),
    ("[صس][\u064b-\u0652]*[\u06dc\u06e3]", ("ص", "س")),  # وَيَبْصُۜطُ, ويبسط
    ("ا\u06df", ("ا", "")),  # a silent alif: يَتْلُوا۟, يتلو
    ("ى\u06df", ("ي", "")),
    ("ٰ", ("", "ا")),
    ("ؤ", (HAMZA, "و")),  # typed without its hamza: مومن
    ("ئ", (HAMZA, "ي")),
    ("ِۦ(?=.)", ("", "ي")),  # يَسْتَحْىِۦٓ; at the end of بِهِۦ nobody types it
    ("ُۥ(?=.)", ("", "و")),  # دَاوُۥدَ
    ("\u06e7", ("", "ي")),  # ٱلنَّبِيِّـۧنَ
    ("\u06e8", ("", "ن")),  # نُـۨجِى
    ("[أإء\u0654\u0655]", (HAMZA,)),
    # آمَنَ in a dictionary word; in three places of the text a long alif.
    ("آ", (HAMZA + "ا", "ا")),
    ("ٱ", ("ا",)),
    ("[ىي]", ("ي",)),
    ("[ةه]", ("ه",)),
    ("[\u0621-\u063a\u0641-\u064a]", None),
    (".", ("",)),
]
_PIECE = re.compile("|".join(f"({p})" for p, _ in _PIECES))
# Pause signs, the sign of a new section, the wave over a long vowel, tatweel.
_SIGNS = re.compile("\\s+[\u06d6-\u06dc]+|[\\s\u06d6-\u06db\u06de\u06e9\u200e\u200f\u0640\u0653]")


def spellings(form: str) -> list[str]:
    """The ways to type a form of the Quran, without its vowels."""
    form = _SIGNS.sub("", form)
    choices = []
    for m in _PIECE.finditer(form):
        choices.append(_PIECES[m.lastindex - 1][1] or (m[0],))
    out = ["".join(c) for c in itertools.product(*choices)]
    # The lam of the article and the next are one in ٱلَّيْل, two on a keyboard.
    if re.search("ٱل[\u064b-\u0650]*\u0651", form):
        out += [s.replace("ال", "الل", 1) for s in out]
    return list(dict.fromkeys(s for s in out if s))


def without_prefixes(segments: list) -> list[str]:
    """The form of a word without its first prefix, without its first two, and
    so on, and a noun also without a possessive ending."""
    prefixes = next((k for k, s in enumerate(segments) if "PREF" not in s[2]), 0)
    out = []
    for k in range(1, prefixes + 1):
        rest = [s[0] for s in segments[k:]]
        if k < prefixes and segments[k][1] == "P" and "DET" in segments[k][2]:
            rest[0] = "ٱل"  # لِلْمُتَّقِينَ
        out.append("".join(rest))
    stem, after = segments[prefixes], segments[prefixes + 1:]
    if stem[1] == "N" and after and all("PRON" in s[2] and "SUFF" in s[2] for s in after):
        out.append(stem[0])
    return out


# Words that carry the grammar of a gloss, not its meaning: "and so that he may
# believe in it" is about believing.
FUNCTION_WORDS = frozenset("""
a an the and or so then but if of to in on at by for from with into upon as than
he she it they we you i him her them us me his its their our your my who whom whose which that
this those these there is are was were be been being am do does did done has have had having will
would shall should may might can could must let not no nor o oh surely indeed certainly verily
himself herself themselves yourself yourselves ourselves myself itself one ones all when what
""".split())

_LATIN = str.maketrans("āīūḍḥṣṭẓḏṯġš", "aiudhstzdtgs", "ʿʾ'’‘`")


def gloss_words(gloss: str) -> list[str]:
    """The words of a gloss that say what the word means. A word that only
    translates as a function word (كانَ, "was") keeps it."""
    words = re.findall("[a-z0-9]+", gloss.lower().translate(_LATIN))
    return list(dict.fromkeys([w for w in words if w not in FUNCTION_WORDS] or words))


def forms_field(headwords: list[str], forms) -> str:
    """Every spelling of a word: those of `headwords` first, of which the first
    is the dictionary word's plain folding, then those of `forms`."""
    out = {}
    for form in itertools.chain(headwords, forms):
        if form:
            out.update(dict.fromkeys(spellings(form)))
    return " ".join(out)


# A word of a gloss often belongs to a neighbour: "Allah said" is once the gloss
# of ٱللَّه. It counts for the search only where it stands for a real share of
# the word's places: one in this many. A word with no more places than that keeps
# all its glosses.
SHARE = 20

# Forms of one English word that do not begin alike. Their places are added up.
_IRREGULAR = {form: group.split()[0] for group in """
know knew known; say said; give gave given; take took taken; bring brought; come came
go went gone; see saw seen; make made; send sent; hold held; find found; leave left
forget forgot forgotten; forgive forgave forgiven; forbid forbade forbidden; hide hid hidden
speak spoke spoken; break broke broken; choose chose chosen; steal stole stolen; swear swore sworn
throw threw thrown; grow grew grown; write wrote written; ride rode; rise rose risen
drive drove driven; fall fell fallen; eat ate eaten; drink drank drunk; begin began begun
sink sank sunk; drown drowned; bear bore borne born; tear tore torn; wear wore worn
think thought; seek sought; buy bought; fight fought; teach taught; catch caught
spend spent; lend lent; build built; bend bent; keep kept; sleep slept; feel felt; deal dealt
mean meant; lose lost; meet met; lead led; feed fed; flee fled; hear heard; tell told; sell sold
stand stood; understand understood; win won; strike struck; slay slew slain; die died death dead
life live lives living lived; man men; woman women; child children; wife wives; foot feet; tooth teeth
believe belief believer; disbelieve disbelief disbeliever; prostrate prostration
""".replace("\n", ";").split(";") if group.strip() for form in group.split()}


def _stem(word: str) -> str:
    """The same for the usual forms of an English word: spend, spends,
    spending. Rough, but it only adds up places of one dictionary word."""
    if word in _IRREGULAR:
        return _IRREGULAR[word]
    w = word
    if len(w) > 4 and w.endswith(("ies", "ied")):
        w = w[:-3] + "y"
    elif len(w) > 5 and w.endswith("ing"):
        w = w[:-3]
    elif len(w) > 4 and w.endswith("ed"):
        w = w[:-2]
    elif re.search("(ss|x|ch|sh)es$", w):
        w = w[:-2]
    elif len(w) > 3 and w.endswith("s") and not w.endswith("ss"):
        w = w[:-1]
    if len(w) > 3 and w[-1] == w[-2] and w[-1] not in "ls":
        w = w[:-1]
    w = w.rstrip("e") if len(w) > 3 else w
    return _IRREGULAR.get(w) or _IRREGULAR.get(w + "e") or w


def telling_words(entries: list) -> list:
    """What is left of the English words of every dictionary word once those
    are gone that stand for too few of its places (see SHARE). `entries` are
    (words with their places, places of the word, the gloss the app shows).

    Two kinds of rare word stay: those of the gloss shown, and one that no
    dictionary word has for a larger share of its places, so that nothing the
    glosses say is out of reach."""
    shares = []
    best = collections.defaultdict(float)
    for words, places, _ in entries:
        together = collections.Counter()
        for word, n in words.items():
            together[_stem(word)] += n
        share = {word: together[_stem(word)] / places for word in words}
        shares.append(share)
        for word, s in share.items():
            best[word] = max(best[word], s)
    out = []
    for (words, _, gloss), share in zip(entries, shares):
        shown = set(gloss_words(gloss))
        out.append(collections.Counter({
            word: n for word, n in words.items()
            if share[word] * SHARE >= 1 or share[word] == best[word] or word in shown
        }))
    return out


def words_field(counts) -> str:
    """English words with how often each translates the word, most first:
    "book=203 record=9 decree". The app ranks a match by it."""
    return " ".join(w if n == 1 else f"{w}={n}" for w, n in counts.most_common())
