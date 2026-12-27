"""The words that the corpus lists twice: one dictionary word of the app each.

The corpus files one word under two or three entries where a piece of one of its
places stayed on the word: the plural ending (ظالِمِي beside ظالِم), "my" (كِتابِي beside
كِتاب), a weak last letter written or left out (هادِي beside هاد), a vowel or a shape
of the verb (يُطاعُ beside أَطاعَ). build_assets.py counts the places of both for the
entry that stays, which is shown in the dictionary form (spelling.py,
verb_citation.py).

Words are named by the key under which they are saved, `Lemma.key` in
lib/core/models.dart: the word of the corpus, "|", and the letters of its root.
The key of the entry that stays never changes. lexicon.json holds this table as
"moved", so that the app finds a word that was saved under a key that went; so a
row may be added, but none taken out or turned round.

Kept apart, as two words: بادِي|بدو of 11:27 beside باد|بدو, and the many plurals and
feminines that the corpus files as words of their own (بَنُون beside ابْن).
"""

# key that goes -> key that stays
MOVED = {
    "داع|دعو": "داعِي|دعو",
    "يُرْضِعْ|رضع": "أَرْضَعَتْ|رضع",
    "أَمانَت|أمن": "أَمانَة|أمن",
    "يُوصِي|وصي": "أَوْصا|وصي",
    "تُسَوَّى|سوي": "سَوَّى|سوي",
    "يُطاعُ|طوع": "أَطاعَ|طوع",
    "ظالِمِي|ظلم": "ظالِم|ظلم",
    "امْرُؤٌا|مرأ": "امْرِئ|مرأ",
    "حَسْرَت|حسر": "حَسْرَة|حسر",
    "تَضَرَّعُ|ضرع": "يَتَضَرَّعُ|ضرع",
    "غَمَرَة|غمر": "غَمْرَة|غمر",
    "أَغْنَى|غني": "أَغْنَتْ|غني",
    "شَهْوَة|شهو": "شَهَوَة|شهو",
    "مُهْتَدِي|هدي": "مُهْتَدي|هدي",
    "هادِي|هدي": "هاد|هدي",
    "فِئَت|فأي": "فِئَة|فأي",
    "قُرْبَة|قرب": "قُرُبَة|قرب",
    "وادِي|ودي": "واد|ودي",
    "عال|علو": "عالِي|علو",
    "صُدُّ|صدد": "صَدَّ|صدد",
    "والِدَي|ولد": "والِد|ولد",
    "رادِّي|ردد": "رادّ|ردد",
    "باق|بقي": "باقي|بقي",
    "مُفْتَر|فري": "مُفْتَري|فري",
    "مُهْتَد|هدي": "مُهْتَدي|هدي",
    "حاضِر|حضر": "حاضِرِي|حضر",
    "امْرَأ|مرأ": "امْرِئ|مرأ",
    "فَتًى|فتي": "فَتَى|فتي",
    "تَمَنَّى|مني": "يَتَمَنَّ|مني",
    "عالي|علو": "عالِي|علو",
    "كِتابِي|كتب": "كِتاب|كتب",
    "مُهْلِكِي|هلك": "مُهْلِك|هلك",
    "رِب|ربو": "رِبا|ربو",
    "بادي|بدو": "باد|بدو",
    "غُرُفَة|غرف": "غُرْفَة|غرف",
    "صال|صلي": "صالُوا|صلي",
    "حَسْرَتَى|حسر": "حَسْرَة|حسر",
    "مُعْتَد|عدو": "مُعْتَدي|عدو",
    "مُناد|ندي": "مُنادِي|ندي",
    "يُحادُّ|حدد": "حادَّ|حدد",
    "يَفْتَرِي|فري": "افْتَرَى|فري",
    "مُلاقِي|لقي": "مُلاقُوا|لقي",
    "مُلاق|لقي": "مُلاقُوا|لقي",
}
