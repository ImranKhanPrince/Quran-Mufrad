"""The Bangla words that the app's searches look through: for every dictionary
word those of its dictionary meaning and of the glosses of its places, each
with the number of places.

It does for Bangla what tool/search_index.py does for English. Two things are
different. Bangla hangs its case endings on the word: মানুষ, মানুষের, মানুষকে are
one word, see `bases`. And a gloss often has a verb of two words, of which only
the first says what it is: বিশ্বাস করা, "belief do".

lib/core/bangla_search.dart reads what was typed by the same rules; its
`_bases` must do what `bases` does here. A test compares the two.
"""
import collections
import re

# What is left out of a gloss as long as something else is there: first the
# conjunctions, then the pronouns, and so on. Of "এবং তারা" (and they) stays তারা,
# of "তাদের মধ্যে" (in them) stays মধ্যে.

# Verbs that carry the grammar of the noun before them: do, be, give, go, stay.
_ENDINGS = ["", *"""
া ার াতে াই ে েন েই েও ো ি িস ুন ুক ব বো বে বেন বি বেই বেনই বেনা বার ত তো তে তেন তাম তেই লে ল লো লাম লেন লেই
ছে ছেন ছি ছ ছো ছিল ছিলো ছিলাম ছিলে ছিলেন
""".split()]
_DONE = """
েছে েছেন েছি েছ েছো েছিল েছিলো েছিলাম েছিলে েছিলেন েনি েননি িনি
""".split()
_AFTER_I = """
য়ে য়েই য়েছে য়েছেন য়েছি য়েছ য়েছো য়েছিল য়েছিলো য়েছিলাম য়েছিলে য়েছিলেন বে বেন বো ব বেনই বেই
তে তো ত তেন তাম লে ল লো লাম লেন চ্ছে চ্ছেন চ্ছি চ্ছ চ্ছো চ্ছিল চ্ছিলো চ্ছিলাম চ্ছিলে চ্ছিলেন
""".split()
LIGHT = frozenset([
    *("কর" + e for e in _ENDINGS + _DONE),
    *("থাক" + e for e in _ENDINGS),
    *("হ" + e for e in _AFTER_I if e not in ("ত", "ব")),
    *("দি" + e for e in _AFTER_I if e not in ("ত", "ব", "ল")),
    *"""
    হয় হন হই হও হোক হউক হত হব হবার হওয়া হওয়ার হওয়াতে হয়ো হয়নি হননি হইনি হয়ও হয়েও
    দেয় দেন দেই দিই দাও দিও দেব দেবে দেবেন দেবো দেয়া দেয়ার দেওয়া দেওয়ার দেননি দেয়নি দিব দিইনি দেবার
    যায় যাই যাও যান যেও যেয়ো যাবে যাবেন যাবো যাব যেতে যেত যেতো যাওয়া যাওয়ার যাক যাচ্ছে যাচ্ছেন যায়নি
    গিয়ে গিয়েছে গিয়েছিল গিয়েছিলো গেল গেলো গেলে গেলেন গেলাম গেছে গেছেন
    আছে আছেন আছি আছ আছো ছিল ছিলো ছিলে ছিলেন ছিলাম রয়েছে রয়েছেন রয়েছি রয়েছো রয়েছ নেই নন নয় নই নও
    পারে পারেন পারি পারো পার পারবে পারবেন পারবো পারব পারতো পারত পারতে
    """.split(),
]) - {"হতে", "দিয়ে"}  # from, with

# Words that say how the others belong together: "at, for, surely, not".
RELATIONS = frozenset("""
উপর উপরে ওপর ওপরে জন্য জন্যে জন্যই জন্যেই কাছে কাছ নিকট নিকটে নিকটেই প্রতি দিকে মধ্যে মধ্য মধ্যকার মধ্যেই থেকে
থেকেই হতে হতেই দ্বারা দিয়ে সাথে সাথেই সঙ্গে সহ সম্পর্কে সম্বন্ধে ব্যাপারে বিষয়ে ক্ষেত্রে সেক্ষেত্রে কারণে মাধ্যমে উদ্দেশ্যে
পক্ষ পক্ষে বিরুদ্ধে পরিবর্তে অবস্থায় হিসেবে হিসাবে রূপে ভাবে মতো মত মতোই মতই ন্যায় ছাড়া ব্যতীত পর্যন্ত এর তে কে র ই য়
না নি নাই নয়তো কি কী কেন কিভাবে কীভাবে কোথায় কখন যেন যেনো যাতে যাহাতে যদি যদিও যখন তখন যেদিন সেদিন যেমন তেমন
অবশ্যই নিশ্চয়ই নিশ্চয় নিঃসন্দেহে অচিরেই শীঘ্রই শীঘ্র এখন আবার এভাবে এমন এমনকি তবুও তথাপি অথচ কিন্তু বরং কেবল শুধু শুধুমাত্র
মাত্র খুব খুবই অতি বড়ই বস্তুত আসলে হে ওহে বা অথবা কিংবা নতুবা নচেৎ সম্ভবত হয়তো এক একটি একটা একজন একজনের কোন কোনো কোনোই কিছু কিছুই
সব সকল সকলে সকলের যত তত এত এতো দুই দু জন জনে জনের জনকে উভয় উভয়ে উভয়ের উভয়কে দুজন দুজনে দুজনের দুজনকে সমূহ সমূহের সমূহে সমূহকে
গুলো গুলোর গুলি গুলোকে দের দেরকে অনুরূপ
""".split())

PRONOUNS = frozenset("""
আমি আমরা আমার আমাদের আমাকে আমাদেরকে আমাতে আমিই আমরাই আমারই আমাদেরই
তুমি তোমরা তোমার তোমাদের তোমাকে তোমাদেরকে তুমিই তোমরাই তোমারই তোমাদেরই আপনি আপনার আপনারা আপনাদের আপনাকে আপনাদেরকে আপনিই আপনারই
সে তিনি তারা তাঁরা তার তাঁর তাদের তাঁদের তাকে তাঁকে তাদেরকে তাঁদেরকে তিনিই তারাই সেই তারই তাঁরই তাদেরই তা তাতে তাই তাহা
এ এই এটা এটি এটাই এগুলো এরা এদের একে এতে এতেই ইহা এসব ঐ ওই ওটা ওরা ওদের ঐসব সেটা সেটি সেগুলো সেসব সেখানে এখানে সেথায় যেখানে
যে যা যাকে যার যারা যাদের যাদেরকে যিনি যাঁর যাঁরা যাঁকে যেসব যেগুলো যাহা কে কাকে কার কারা কাদের কেউ কেউই কারো কারোও কাউকে কারও
নিজ নিজের নিজেদের নিজে নিজেরা নিজেকে নিজেদেরকে স্বয়ং
""".split())

CONJUNCTIONS = frozenset("""
এবং ও আর অতঃপর অতএব সুতরাং তবে তাহলে তাহ অত ফলে এরপর তারপর কাজেই যেহেতু কেননা যেই
""".split())

LEVELS = (CONJUNCTIONS, PRONOUNS, RELATIONS, LIGHT)
SKIP = frozenset().union(*LEVELS)

_BRACKETS = re.compile(r"[(\[][^)\]]*[)\]]?")
# Signs inside a word, which people leave out: মু’মিন, দু'জন, আল্লাহ্\u200cর.
_INSIDE = re.compile("\u09cd\u200c|['’‘`\u200c\u200d]")
_WORD = re.compile("[\u0980-\u09e3\u09f0-\u09f1\u09fc]+")


def words(text):
    """The Bangla words of `text`, which is NFC, in order."""
    return _WORD.findall(_INSIDE.sub("", text))


def telling(text):
    """Those that say what `text` means, each once. If there are none but
    words of the lists above, those that say the most of them."""
    left = list(dict.fromkeys(words(text)))
    for level in LEVELS:
        rest = [w for w in left if w not in level]
        if not rest:
            break
        left = rest
    return left


_VOWEL = re.compile("[\u0985-\u0994\u09be-\u09cc]$")
_CASES = [
    # (ending, whether it follows a vowel, whether a consonant)
    ("দেরকে", True, True), ("েদেরকে", False, True), ("দের", True, True), ("েদের", False, True),
    ("য়ের", True, False), ("ের", False, True), ("র", True, False),
    ("কে", True, True), ("েরা", False, True), ("রা", True, True),
    ("েতে", False, True), ("তে", True, True), ("য়ে", True, False), ("য়", True, False), ("ে", False, True),
]
_NUMBERS = ["গুলো", "গুলি", "সমূহ", "গণ", "টি", "টা"]
# What may hang on a word of two letters without a vowel sign: ঘরে, মনের, দলটি.
_ON_SHORT = {"ের", "ে", "কে", "টি", "গুলো", "গুলি", "সমূহ", "গণ"}
# And on one of two signs: মা, মায়ের.
_ON_SHORTEST = {"য়ের", "য়ে"}


def _without(word, ending, after_vowel=True, after_consonant=True):
    if not word.endswith(ending):
        return None
    base = word[:-len(ending)]
    if len(base) < 2 or base[-1] == "\u09cd":
        return None
    vowel = bool(_VOWEL.search(base)) or ending == "র" and base[-1] == "হ"  # আল্লাহর
    if not (after_vowel if vowel else after_consonant):
        return None
    if len(base) == 2 and ending not in (_ON_SHORTEST if vowel else _ON_SHORT):
        return None
    return base


def bases(word):
    """`word` itself, and what is left of it without the endings a noun may
    have: মানুষগুলোকেও gives মানুষগুলোকে, মানুষগুলো, মানুষ. Rough, as `stem` is for
    English: two words are taken for one if they share a base."""
    out = [word]
    for emphatic in ("ও", "ই"):
        base = _without(word, emphatic)
        if base and len(base) > 2:
            out.append(base)
    for w in list(out):
        for ending, vowel, consonant in _CASES:
            base = _without(w, ending, vowel, consonant)
            if base:
                out.append(base)
    for w in list(out):
        for ending in _NUMBERS:
            base = _without(w, ending)
            if base:
                out.append(base)
    return list(dict.fromkeys(out))


# The rule of tool/search_index.py for which words of the places count: one
# that stands at a SHARE-th of them, or at OFTEN places if no dictionary word has
# it at more than FAIR times as many, or that no other has for a larger share.
SHARE, OFTEN, FAIR = 20, 3, 4


def telling_words(entries):
    """What is left of the words of every dictionary word without those that
    belong to its neighbours. `entries` are (Counter of words with their places,
    places of the word, its dictionary meaning).

    The words of the dictionary meaning always stay. They say what the word is
    at all its places, whatever the glosses have there: the first of the
    meanings between commas counts for all of them, the second for half."""
    counts = []
    best, most = collections.defaultdict(float), collections.defaultdict(int)
    for said, places, _ in entries:
        by_base = collections.Counter()
        for word, n in said.items():
            for base in bases(word):
                by_base[base] += n
        together = {w: min(places, max(by_base[b] for b in bases(w))) for w in said}
        counts.append(together)
        for word, n in together.items():
            best[word] = max(best[word], n / places)
            most[word] = max(most[word], n)
    out = []
    for (said, places, meaning), count in zip(entries, counts):
        kept = collections.Counter({
            word: n for word, n in said.items()
            if count[word] * SHARE >= places or count[word] / places == best[word]
            or count[word] >= OFTEN and count[word] * FAIR >= most[word] and word not in SKIP
        })
        for i, sense in enumerate(re.split("[,;/]", _BRACKETS.sub("", meaning))):
            for word in telling(sense):
                kept[word] = max(kept[word], places // (i + 1), 1)
        out.append(kept)
    return out


def gloss_words(gloss):
    """The words of the gloss of one place: (those outside its brackets, those
    inside). What stands in brackets is an explanation."""
    outside = telling(_BRACKETS.sub(" ", gloss))
    return outside, [w for w in telling(gloss) if w not in outside and w not in SKIP]


def field(counts):
    """"বই=203 লেখা=9 ফয়সালা", most first."""
    return " ".join(w if n == 1 else f"{w}={n}" for w, n in counts.most_common())


def main():
    """Writes test/support/bangla_bases.txt: what `bases` makes of some words of
    the index, for the test that compares lib/core/bangla_search.dart."""
    import json
    import pathlib

    root = pathlib.Path(__file__).resolve().parent.parent.parent
    index = json.loads((root / "assets/data/bn/search.json").read_text(encoding="utf-8"))
    every = sorted({w.split("=")[0] for row in index["words"] for w in row.split()})
    lines = [" ".join([word, *sorted(set(bases(word)) - {word})]) for word in every]
    with_ending = [line for line in lines if " " in line]
    some = with_ending[::8] + [line for line in lines if " " not in line][::40]
    path = root / "test/support/bangla_bases.txt"
    path.write_text("\n".join(some) + "\n", encoding="utf-8")
    print(f"{len(some)} of {len(every)} words")


if __name__ == "__main__":
    main()
