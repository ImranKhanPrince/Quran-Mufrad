"""The English meaning of every dictionary word, chosen from the glosses of its
places in the Quran.

First the sense: the English word that translates the most places, whatever form
the word has there. Then the wording: among the places with that sense the one
that stands closest to the dictionary form, so that أَنفَقَ is "he spent" and not
"they spend". Without the first step a word that stands once in its plain form
and forty times in others would have the meaning of that one place: بَرّ,
"righteous" once, but "land" in twelve of its places.

The gloss of a noun is then rid of what belongs to its neighbours or to the pieces
attached to it (`without_attached`): عَصا is "staff", not "with your staff". A verb
loses the person of the one verse its gloss comes from (`of_no_place`): فَتَحَ is
"opened", not "we opened", and دَلَّ "direct", not "direct you".

Where this still gives a meaning that misleads, `BY_HAND` says which of the
word's glosses is right, and `IN_OUR_WORDS` what to write where none of them is.
"""
from __future__ import annotations

import collections
import dataclasses
import re
import unicodedata

import search_index

# (corpus lemma, root) -> one of the glosses the word has in the Quran. That of a verb
# still loses its persons: "he displayed them" is shown as "he displayed".
BY_HAND = {
    # Words that work with their neighbours, whose glosses are mostly function words.
    ("ذا", ""): "this",
    ("أَيّ", "أيي"): "which",
    ("لَعَلّ", ""): "perhaps",
    ("بَعْض", "بعض"): "some",
    ("تَحْت", "تحت"): "under",
    ("لَدَى", ""): "at",
    ("لَدُن", "لدن"): "from",
    # The usual gloss is a name, a title or a phrase, or fits only some of the places.
    ("شَيْطان", "شطن"): "devil",
    ("حَرام", "حرم"): "sacred",
    ("زَوْج", "زوج"): "a spouse",
    ("كَتَبَ", "كتب"): "have written",
    ("أَوْصا", "وصي"): "instructs you",
    # Of the entries that twins.py makes one, now that all their places are counted.
    ("مُهْتَدي", "هدي"): "a guided one",  # not "the guided ones"
    ("قُرُبَة", "قرب"): "a means of nearness",  # not "means of nearness"
    ("حاضِرِي", "حضر"): "present",  # not "presented"
    ("بَوَّأَ", "بوأ"): "we settled",
    ("قَدَّرَ", "قدر"): "determined",
    ("بَغْي", "بغي"): "rebellion",
    ("وَضَعَ", "وضع"): "lays down",
    ("وَعَظْ", "وعظ"): "he admonishes you",
    ("اهْجُرْ", "هجر"): "avoid",
    ("أَدْنَى", "دنو"): "nearer",
    ("سَلَم", "سلم"): "peace",
    ("فَصْل", "فصل"): "judgment",
    ("مِيقات", "وقت"): "appointment",
    ("صَنَعُ", "صنع"): "make",
    ("أَخَّرَ", "أخر"): "we delay",
    ("شاكِر", "شكر"): "grateful",
    # In English a passive at the places where the verb stands in its dictionary form.
    ("أَضَلَّ", "ضلل"): "led astray",
    # Clearer in another wording of the same sense.
    ("تَلَى", "تلو"): "recite",
    ("اسْتَوَى", "سوي"): "be equal",
    ("بَيْع", "بيع"): "trade",
    ("عَجِبُ", "عجب"): "they wonder",
    ("طَلَعَ", "طلع"): "has he looked",
    ("اطْمَأَنَّ", "طمأن"): "feel satisfied",
    ("غالِب", "غلب"): "victorious",
    ("عامِل", "عمل"): "a worker",
    ("مُسْتَكْبِر", "كبر"): "arrogant",
    ("سَفِيه", "سفه"): "the foolish",
    # Rare, but right: every place has an English word of its own.
    ("جَهْر", "جهر"): "publicly",
    ("يُنقَصُ", "نقص"): "diminishes",
    ("يَنۢبَغِي", "بغي"): "is appropriate",
    ("عَرَضَ", "عرض"): "he displayed them",
    ("أَوْلَى", "ولي"): "nearer",
    # The gloss chosen belonged to a neighbour, was cut, held at few places, or was a
    # verb's for a noun, a noun's for a verb. The gloss it replaces is beside it.
    ("إِيّا", ""): "alone",  # not "him alone"
    ("أَنَا", ""): "i",  # not "i am"
    ("لَيْسَ", "ليس"): "is not",  # not "not"
    ("وَصِيَّة", "وصي"): "a will",  # not "any will"
    ("رَأْفَة", "رأف"): "compassion",  # not "pity for them"
    ("كامِلَة", "كمل"): "full",  # not "in all"
    ("كُسالَى", "كسل"): "lazy",  # not "lazily"
    ("قُدُس", "قدس"): "holy",  # not "the holy spirit"
    ("رُوح", "روح"): "the spirit",  # not "the holy spirit"
    ("عَزْم", "عزم"): "determination",  # not "the matters"
    ("أَسْكَن", "سكن"): "have settled",  # not "he can cause the wind to become still"
    ("يَذَرَ", "وذر"): "leave",  # not "it left"
    ("هَوَى", "هوي"): "it goes down",  # not "desire"
    ("اخْتَلَطَ", "خلط"): "mingles",  # not "absorbs"
    ("كَبِيرَة", "كبر"): "great",  # not "a great"
    ("أَسْرَى", "سري"): "travel by night",  # not "travel"
    ("يُثْبِتُ", "ثبت"): "confirms",  # not "that they restrain you"
    ("مُدْبِر", "دبر"): "retreating",  # not "flight"
    ("نُصُب", "نصب"): "the stone altars",  # not "a goal"
    ("مَضاجِع", "ضجع"): "beds",  # not "their places of death"
    ("أَشْهَدَ", "شهد"): "take witness",  # not "call allah to witness"
    ("أَذْقان", "ذقن"): "the chins",  # not "on their faces"
    ("ضُحًى", "ضحو"): "forenoon",  # not "its brightness"
    ("بَعِير", "بعر"): "a camel",  # not "a camel's"
    ("مُقام", "قوم"): "a resting place",  # not "stand"
    ("نَجْوَى", "نجو"): "the private conversation",  # not "in private conversation"
    ("مَحَوْ", "محو"): "we erased",  # not "eliminated"
    ("خَوَّلَ", "خول"): "he bestows on him",  # not "we bestowed you"
    ("حَفِظَ", "حفظ"): "guard",  # not "them to guard"
    ("يَلْحَقُ", "لحق"): "joined",  # not "yet joined"
    ("طَوْل", "طول"): "wealth",  # not "afford"
    ("تَبَّ", "تبب"): "perish",  # not "perish he"
    ("هَيِّن", "هون"): "easy",  # not "easy for me"
    ("كَبِّرْ", "كبر"): "magnify",  # not "that you magnify"
    ("رَحُبَتْ", "رحب"): "it was vast",  # not "of its vastness"
    ("يَتَفَكَّرُ", "فكر"): "reflect",  # not "who reflect"
    ("أَطْعَمَ", "طعم"): "feed",  # not "who feeds"
    ("رَبَطْ", "ربط"): "we strengthened",  # not "to strengthen"
    ("يُمَنِّي", "مني"): "arouses desires in them",  # not "surely arouse desires in them"
    ("صَبَرَ", "صبر"): "be patient",  # not "patient"
    ("أَفْلَحَ", "فلح"): "succeed",  # not "successful"
    ("يَرْجُوا۟", "رجو"): "hope",  # not "hoping"
    ("غَضِبَ", "غضب"): "he became angry",  # not "wrath"
    ("كادَ", "كود"): "almost",  # not "he would have almost"
    ("خالِد", "خلد"): "abiding forever",  # not "abide forever"
    ("سَمْع", "سمع"): "the hearing",  # not "hear"
    ("مُعْرِض", "عرض"): "turning away",  # not "turn away"
    ("آخِذ", "أخذ"): "taking",  # not "has grasp"
    ("باسِط", "بسط"): "stretching out",  # not "stretched"
    ("آتِي", "أتي"): "coming",  # not "come"
    ("فاعِل", "فعل"): "doing",  # not "will do"
    ("فاكِه", "فكه"): "enjoying",  # not "amusement"
    ("ساهي", "سهو"): "neglectful",  # not "heedlessness"
    ("شُكُور", "شكر"): "thanks",  # not "to be thankful"
    ("فَساد", "فسد"): "corruption",  # not "spreading corruption"
    ("سِرّ", "سرر"): "the secret",  # not "secretly"
    ("رِئاء", "رأي"): "showing off",  # not "be seen"
    ("ضَرْب", "ضرب"): "striking",  # not "move about"
    ("يَئُوس", "يأس"): "despairing",  # not "despair"
    ("إِنس", "أنس"): "mankind",  # not "any man"
    ("عُسْرَة", "عسر"): "difficulty",  # not "in difficulty"
    # Verbs whose meaning kept a person of one verse that `of_no_place` cannot take out by
    # itself, or that would be cut or unclear without him: "made them slip", "put him down".
    ("أَذاقَ", "ذوق"): "make taste",  # not "we will make him taste"
    ("اسْتَغاثَ", "غوث"): "seek help",  # not "you were seeking help"
    # Verbs that the Quran has only in the passive. The app shows them in the active, and the
    # meaning says the active too: أَشْرَبَ, "make drink", at its place "they were made to drink".
    ("يُوزَعُ", "وزع"): "set in rows",  # not "were set in rows"
    # Nouns shown in the singular, whose places are all or nearly all plurals or duals. Of a
    # participle it is "one who", as above, and "a woman who" where the place is of women.
    ("مَنضُود", "نضد"): "layered",  # not "layers"
    ("ظَهِير", "ظهر"): "a helper",  # not "assistants"
    ("صَفّ", "صفف"): "a row",  # not "rows"
    ("فاكِهَة", "فكه"): "fruit",  # not "fruits"
    ("مُصَيْطِر", "سطر"): "a controller",  # not "the controllers"
}

# The same for words where no gloss of their own would do: here the wording is ours,
# the plain sense of the word that any Arabic textbook gives, nothing that explains a
# verse. Beside each stands the best its glosses had to offer; the headings say what is
# wrong with them. A wording that is one of the glosses belongs in BY_HAND.
IN_OUR_WORDS = {
    # Particles, pronouns and other short words. Their glosses carry the word they stand
    # with: لَهُم, "for them", وَهُوَ, "while he", فَهُمْ, "they".
    ("ف", ""): "so, then",  # not "they"
    ("و", ""): "and, while",  # not "while"
    ("ل", ""): "for, to",  # not "for them"
    ("ب", ""): "with, by, in",  # not "with it"
    ("هَل", ""): "is? do?",  # not "is"
    ("ه", ""): "here, lo",  # not "here you are"
    ("هِيَ", ""): "she, it",  # not "it"
    ("وَيْ", ""): "ah!",  # not "ah! that"
    ("لاتَ", "لوت"): "there is no longer",  # not "when there no longer"
    ("حَسْب", "حسب"): "sufficient",  # not "sufficient for us"
    ("كِلا", "كلو"): "both",  # not "both of them"
    ("أَمام", "أمم"): "before, ahead",  # not "what is before him"
    # Words of two senses, neither of which holds at nearly all places; or two words that
    # the corpus has as one.
    ("آخِر", "أخر"): "last, the hereafter",  # not "the hereafter"
    ("طائِف", "طوف"): "one who goes around, a visitation",  # not "an evil thought"
    ("يَرْغَبُ", "رغب"): "desire, turn away from",  # not "will turn away"
    ("مَنّ", "منن"): "reminders of generosity, manna",  # not "reminders of generosity"
    ("طائِر", "طير"): "a bird, an omen",  # not "their evil omens"
    ("دَأْب", "دأب"): "habit, behavior",  # not "like way"
    ("دُعاء", "دعو"): "supplication, call",  # not "the call"
    ("وَعِيد", "وعد"): "a threat, a warning",  # not "the warning"
    ("رَأْى", "رأي"): "sight, opinion",  # not "with the sight"
    ("رَوْح", "روح"): "mercy, rest",  # not "mercy of allah"
    ("أُكُل", "أكل"): "fruit, food",  # not "producing fruit"
    # The glosses are of the phrase, not of the word, and say something else than it does,
    # or its opposite: غَيْرِ أُو۟لِى ٱلْإِرْبَةِ, "not having physical desire".
    ("مَلْك", "ملك"): "own will",  # not "by our will"
    ("مُنفَكّ", "فكك"): "one who leaves off",  # not "to be abandoned"
    ("بَصطَة", "بسط"): "abundance",  # not "abundantly"
    ("إِسْراف", "سرف"): "excesses",  # not "extravagantly"
    ("إِرْبَة", "أرب"): "desire, need",  # not "having no physical desire"
    ("يَقْتُرُ", "قتر"): "be stingy",  # not "and are not stingy"
    ("أَقْدَم", "قدم"): "most ancient",  # not "and your forefathers"
    ("نُون", "نون"): "a fish",  # not "and dhun-nun"
    ("راعِ", "رعي"): "attend to",  # not "raina"
    ("وَطْء", "وطأ"): "a tread, an impression",  # not "and most potent"
    ("مَوْلُود", "ولد"): "born, a child",  # not "father"
    ("ضارّ", "ضرر"): "one who harms",  # not "at all harm"
    ("تَذْرُو", "ذرو"): "scatter",  # not "it is scattered"
    ("اسْتَهْوَتْ", "هوي"): "enticed",  # not "whom has been enticed"
    ("مُحِلِّي", "حلل"): "one who permits",  # not "being permitted"
    ("يُعْجِزَ", "عجز"): "frustrate",  # not "escape"
    ("مُعْجِز", "عجز"): "one who frustrates",  # not "escape"
    ("مُعاجِز", "عجز"): "one who tries to frustrate",  # not "cause failure"
    ("حالَ", "حول"): "come between",  # not "came"
    ("صَغَتْ", "صغو"): "inclined",  # not "so that incline"
    ("بادِي", "بدو"): "apparent",  # not "immature in opinion"
    ("مِرَّة", "مرر"): "soundness",  # not "possessor of soundness"
    ("رَفِيع", "رفع"): "high, exalted",  # not "possessor of the highest ranks"
    ("أَيْيد", "أيد"): "strength",  # not "the possessor of strength"
    ("بارِئ", "برأ"): "the creator",  # not "the inventor"
    ("إِدْبار", "دبر"): "the retreat",  # not "after"
    ("جَهْد", "جهد"): "utmost effort",  # not "strongest"
    ("مُشْرِك", "شرك"): "a polytheist",  # not "a polytheist man"
    ("وَكَزَ", "وكز"): "struck with his fist",  # not "musa struck him with his fist"
    ("مَعاذ", "عوذ"): "refuge",  # not "i seek refuge in allah"
    ("حاش", "حوش"): "far be it",  # not "forbid"
    ("مَعْشَر", "عشر"): "an assembly",  # not "o assembly"
    ("عَمْر", "عمر"): "life",  # not "by your life"
    ("وَطَر", "وطر"): "a need",  # not "necessary"
    ("ذَرْع", "ذرع"): "length, capacity",  # not "uneasy"
    ("دِينار", "دنر"): "a dinar",  # not "with a single coin"
    ("قَوْسَيْن", "قوس"): "two bows",  # not "two bow"
    ("رابِع", "ربع"): "fourth",  # not "the forth of them"
    ("سادِس", "سدس"): "sixth",  # not "the sixth of them"
    ("ثامِن", "ثمن"): "eighth",  # not "the eight of them"
    ("سُنبُلَة", "سنبل"): "an ear of grain",  # not "ear"
    ("سُنبُل", "سنبل"): "ears of grain",  # not "its ears"
    ("طَلْع", "طلع"): "the spathe of a palm",  # not "layers"
    ("أَحْقاف", "حقف"): "al-ahqaf",  # not "in the al-ahqaf"
    ("خِلال", "خلل"): "the midst",  # not "their midst"
    ("بَعْل", "بعل"): "a husband",  # not "her husband"
    # Shown in the singular, while the glosses are plurals with "their" or "your".
    ("دَعِيّ", "دعو"): "an adopted son",  # not "adopted sons"
    ("بُنَيّ", "بني"): "a little son",  # not "my son"
    ("مُسْتَهْزِء", "هزأ"): "a mocker",  # not "mockers"
    ("خُطُوَة", "خطو"): "a footstep",  # not "footsteps"
    ("حُرُمَة", "حرم"): "a sacred thing",  # not "sacred rites"
    ("هَمَزَة", "همز"): "a suggestion",  # not "suggestions"
    ("حُجُرَة", "حجر"): "a private chamber",  # not "the private chambers"
    ("بِنْت", "بني"): "a daughter",  # not "daughters"
    ("رَبّانِيِّن", "ربب"): "a man of the Lord, a rabbi",  # not "worshippers of the lord"
    ("مُغِيرَة", "غير"): "one that charges",  # not "the chargers"
    ("نَعْلَي", "نعل"): "a shoe",  # not "your shoes"
    ("كَفَّي", "كفف"): "a palm of the hand",  # not "his hands"
    ("أَمانَة", "أمن"): "a trust",  # not "of their trusts"
    ("خَطِيئَة", "خطأ"): "a sin",  # not "your sins"
    ("عَقِب", "عقب"): "a heel",  # not "his heels"
    ("ظَهْر", "ظهر"): "a back",  # not "their backs"
    ("جَنب", "جنب"): "a side",  # not "their sides"
    ("عَمّ", "عمم"): "a paternal uncle",  # not "your paternal uncles"
    ("عَمَّة", "عمم"): "a paternal aunt",  # not "your paternal aunts"
    ("خال", "خول"): "a maternal uncle",  # not "your maternal uncles"
    ("خالَة", "خول"): "a maternal aunt",  # not "your maternal aunts"
    ("فَتاة", "فتي"): "a slave girl",  # not "your slave girls"
    ("سِيما", "سوم"): "a mark",  # not "by their marks"
    ("أَثَر", "أثر"): "a trace, a footstep",  # not "their footsteps"
    # Every gloss is cut, because a word of the English stands in brackets or before the
    # object: "I cause defect (in) it".
    ("إِلْحاف", "لحف"): "importunity",  # not "with importunity"
    ("خُمُس", "خمس"): "one fifth",  # not "one fifth of it"
    ("أَمْثَل", "مثل"): "the best",  # not "best of them"
    ("بَهْجَة", "بهج"): "beauty",  # not "of beauty"
    ("جَبِين", "جبن"): "the forehead",  # not "upon his forehead"
    ("تَحاوُر", "حور"): "dialogue",  # not "dialogue of both of you"
    ("يَسْتَنۢبِطُ", "نبط"): "draw a conclusion",  # not "draw correct conclusion it"
    ("أَعِيبَ", "عيب"): "cause a defect in",  # not "i cause defect it"
    ("كَساد", "كسد"): "a decline",  # not "a decline it"
    ("يَصَّعَّدُ", "صعد"): "climbing",  # not "he climbing"
    ("مُبَدِّل", "بدل"): "one who can change",  # not "one alter"
    ("مَرْفُود", "رفد"): "given",  # not "which be given"
    ("تَمِيدَ", "ميد"): "shake",  # not "it shake"
    ("مُحْى", "حيي"): "the giver of life",  # not "surely he give life"
    ("يَبْحَثُ", "بحث"): "scratching",  # not "it scratching"
    ("مُزْجاة", "زجو"): "of little value",  # not "little value"
    ("مُظْلِم", "ظلم"): "dark",  # not "the darkness night"
    ("عَراء", "عري"): "the open shore",  # not "onto the open shore"
    ("صَرِيم", "صرم"): "reaped",  # not "as if reaped"
    ("حَسِيس", "حسس"): "the slightest sound",  # not "slightest sound of it"
    ("وَرِق", "ورق"): "a silver coin",  # not "with this silver coin of yours"
    ("غُفْران", "غفر"): "forgiveness",  # not "us your forgiveness"
    ("وَجَبَتْ", "وجب"): "fall down",  # not "are down"
    ("بِدْع", "بدع"): "new",  # not "a new"
    ("كُنَّس", "كنس"): "disappearing",  # not "disappear"
    # Verbs whose glosses all have the conjunction or the subject before them.
    ("نَبْتَهِلْ", "بهل"): "pray humbly",  # not "let us pray humbly"
    ("تَسْتَبِينَ", "بين"): "becomes manifest",  # not "that becomes manifest"
    ("يَتَلَطَّفْ", "لطف"): "be cautious",  # not "let him be cautious"
    ("يَرْتَقُ", "رقي"): "ascend",  # not "let them ascend"
    ("يَتَنافَسِ", "نفس"): "aspire",  # not "let aspire"
    ("أَكْمَلْ", "كمل"): "complete",  # not "that you complete"
    ("يُمَحِّصَ", "محص"): "purify",  # not "so that may purify"
    ("يُبْلِيَ", "بلو"): "test",  # not "that he may test"
    ("أَرْدَى", "ردي"): "ruin",  # not "so that they may ruin them"
    ("يَتَفَقَّهُ", "فقه"): "obtain understanding",  # not "that they may obtain understanding"
    ("تَرْدَى", "ردي"): "perish",  # not "lest you perish"
    ("يُسْحِتَ", "سحت"): "destroy",  # not "lest he will destroy you"
    ("يَحْطِمَ", "حطم"): "crush",  # not "lest not crush you"
    ("يَغِيظُ", "غيظ"): "angers",  # not "that angers"
    ("يَتَخَطَّفَ", "خطف"): "snatch away",  # not "might do away with you"
    ("جَزِعْ", "جزع"): "show intolerance",  # not "whether we show intolerance"
    ("زالَ", "زول"): "cease, be moved",  # not "that should be moved"
    ("يُنازِعُ", "نزع"): "dispute with",  # not "so let them not dispute with you"
    ("يَأْتَلِ", "ألو"): "swear",  # not "let swear"
    ("اكْتَتَبَ", "كتب"): "he has had written",  # not "which he has had written"
    ("اسْتَيْقَنَتْ", "يقن"): "were convinced",  # not "though were convinced with them"
    ("بَطِرَتْ", "بطر"): "exulted",  # not "which exulted"
    ("تَعْتَدُّ", "عدد"): "count",  # not "count concerning them"
    ("تَسْتَرْضِعُ", "رضع"): "ask to suckle",  # not "ask another women to suckle"
    ("تُشْمِتْ", "شمت"): "make rejoice",  # not "rejoice"
    ("يَتَكَبَّرُ", "كبر"): "be arrogant",  # not "you be arrogant"
    ("عَجَزْ", "عجز"): "be unable",  # not "am i unable"
    # Verbs of being something. The glosses lack the "is", or have an auxiliary.
    ("صابِرُ", "صبر"): "be patient",  # not "patient"
    ("رابِطُ", "ربط"): "be constant",  # not "constant"
    ("كَثُرَ", "كثر"): "is much",  # not "much"
    ("كَبُرَ", "كبر"): "is great",  # not "great"
    ("حَسُنَ", "حسن"): "is good",  # not "good"
    ("ضَعُفَ", "ضعف"): "is weak",  # not "so weak"
    ("حَلَلْ", "حلل"): "is lawful",  # not "lawful"
    ("ساءَ", "سوأ"): "is evil",  # not "evil"
    ("عَيِي", "عيي"): "be tired",  # not "tired"
    ("يُبِينُ", "بين"): "make clear",  # not "clear"
    # Participles whose glosses are verbs, since English has a clause there: مُلَٰقِيكُمْ, "(will)
    # meet you".
    ("مُنِيب", "نوب"): "one who turns",  # not "who turns"
    ("مُطَّلِع", "طلع"): "looking",  # not "be looking"
    ("واجِفَة", "وجف"): "palpitating",  # not "will palpitate"
    ("جاعِل", "جعل"): "one who makes",  # not "makes"
    ("مُلاقُوا", "لقي"): "one who will meet",  # not "will meet"
    ("لاقِي", "لقي"): "one who will meet",  # not "meet it"
    ("راجِع", "رجع"): "one who will return",  # not "will return"
    ("مُنقَلِب", "قلب"): "one who will return",  # not "return"
    ("عائِد", "عود"): "one who will return",  # not "return"
    ("مُزَحْزِح", "زحزح"): "one who can remove",  # not "remove him"
    ("مُوَلِّي", "ولي"): "one who turns towards",  # not "turns towards it"
    ("مُبْتَلِي", "بلو"): "testing",  # not "will test you"
    ("جامِع", "جمع"): "one who will gather",  # not "will gather"
    ("خارِج", "خرج"): "one who will come out",  # not "will come out"
    ("مُتَوَفِّي", "وفي"): "one who will take",  # not "take you"
    ("رافِع", "رفع"): "one who will raise",  # not "raise you"
    ("مُطَهِّر", "طهر"): "one who will purify",  # not "purify you"
    ("خادِع", "خدع"): "one who deceives",  # not "who deceives them"
    ("ذائِقَة", "ذوق"): "one who will taste",  # not "taste"
    ("ذائِقُوا", "ذوق"): "one who will taste",  # not "certainly taste"
    ("مُنَزِّل", "نزل"): "one who will send down",  # not "send it down"
    ("مُنزِل", "نزل"): "one who brings down",  # not "bring down"
    ("واقِع", "وقع"): "going to occur",  # not "surely occur"
    ("مُعَذِّب", "عذب"): "one who punishes",  # not "are to punish"
    ("صامِت", "صمت"): "silent",  # not "remain silent"
    ("دائِبَيْن", "دأب"): "constantly pursuing a course",  # not "both constantly pursuing their courses"
    ("مُمْطِر", "مطر"): "bringing rain",  # not "bringing us rain"
    ("مُمِدّ", "مدد"): "going to reinforce",  # not "going to reinforce you"
    ("مُنَجُّو", "نجو"): "one who will save",  # not "surely will save them"
    ("مُوَفُّو", "وفي"): "one who will pay in full",  # not "will surely pay them in full"
    ("مُتَحَيِّز", "حوز"): "one who joins",  # not "join"
    ("مُتَحَرِّف", "حرف"): "one who turns aside",  # not "a strategy"
    ("مُخْزِي", "خزي"): "one who disgraces",  # not "the one who disgrace"
    ("مُحِيطَة", "حوط"): "surrounding",  # not "surely surround"
    ("راغِب", "رغب"): "one who turns in hope",  # not "turn our hopes"
    ("غارِم", "غرم"): "one in debt",  # not "for those in debt"
    ("هار", "هور"): "collapsing",  # not "collapse"
    ("تارِك", "ترك"): "one who gives up",  # not "give up"
    ("مُصِيب", "صوب"): "going to strike",  # not "will strike her"
    ("وارِد", "ورد"): "one who comes to",  # not "will come"
    ("مُخْلِف", "خلف"): "one who will fail",  # not "will fail"
    ("مُنكِرَة", "نكر"): "refusing",  # not "refuse"
    ("لابِث", "لبث"): "remaining",  # not "be remaining"
    ("مُواقِعُو", "وقع"): "going to fall into",  # not "are to fall in it"
    ("ناسِكُو", "نسك"): "one who performs a rite",  # not "perform it"
    ("خاضِع", "خضع"): "humbled",  # not "humility"
    ("مُجْتَمِع", "جمع"): "assembled",  # not "assemble"
    ("جاز", "جزي"): "one who avails",  # not "avail"
    ("ناكِسُوا", "نكس"): "hanging down",  # not "hang"
    ("مُضْعِف", "ضعف"): "one who gets manifold",  # not "get manifold"
    ("مُنتَقِم", "نقم"): "one who takes retribution",  # not "take retribution"
    ("مُبْدِي", "بدو"): "one who discloses",  # not "disclose"
    ("مُمْسِك", "مسك"): "one who withholds",  # not "withhold"
    ("مُسْمِع", "سمع"): "one who can make hear",  # not "can make hear"
    ("مُسْتَسْلِم", "سلم"): "surrendering",  # not "surrender"
    ("مالِئ", "ملأ"): "one who fills",  # not "fill"
    ("صالُوا", "صلي"): "one who will burn",  # not "burn"
    ("صافّ", "صفف"): "one who stands in rows",  # not "stand in rows"
    ("فاتِن", "فتن"): "one who can tempt away",  # not "can tempt away"
    ("بارِز", "برز"): "coming forth",  # not "come forth"
    ("سامِد", "سمد"): "one who amuses himself",  # not "amuse"
    ("فان", "فني"): "one who will perish",  # not "perish"
    ("مُقَصِّر", "قصر"): "having shortened",  # not "shortened"
    ("مانِعَت", "منع"): "one who defends",  # not "would defend them"
    ("مُتِمّ", "تمم"): "one who will perfect",  # not "will perfect"
    ("صارِم", "صرم"): "one who plucks fruit",  # not "pluck fruit"
    ("راق", "رقي"): "a healer",  # not "cure"
    ("قائِل", "قيل"): "sleeping at noon",  # not "were sleeping at noon"
    ("سارِق", "سرق"): "a thief",  # not "thieves"
    ("كافِرَة", "كفر"): "disbelieving",  # not "disbelievers"
    # The same of passive participles.
    ("مَكْذُوب", "كذب"): "belied",  # not "be belied"
    ("مَجْمُوع", "جمع"): "gathered",  # not "be gathered"
    ("مَوْرُود", "ورد"): "to be led to",  # not "to which led"
    ("مَقْطُوع", "قطع"): "cut off",  # not "would be cut off"
    ("مُفْرَط", "فرط"): "abandoned",  # not "be abandoned"
    ("مَوْقُوف", "وقف"): "made to stand",  # not "will be made to stand"
    ("مَحْجُوب", "حجب"): "partitioned",  # not "surely will be partitioned"
    ("مُغْرَم", "غرم"): "laden with debt",  # not "surely are laden with debt"
    # Verbal nouns, other nouns and adjectives with the gloss of a verb, of an adverb or with
    # the preposition of the sentence.
    ("تَسْرِيح", "سرح"): "releasing",  # not "to release"
    ("دَرَك", "درك"): "being overtaken",  # not "to be overtaken"
    ("رَكُوب", "ركب"): "a riding animal",  # not "they ride them"
    ("تَضَرُّع", "ضرع"): "humility",  # not "humbly"
    ("تَثْبِيت", "ثبت"): "strengthening",  # not "strengthen"
    ("خُرُوج", "خرج"): "going out",  # not "get out"
    ("رَدّ", "ردد"): "taking back",  # not "to take them back"
    ("إِمْساك", "مسك"): "retaining",  # not "to retain"
    ("اسْتِعْجال", "عجل"): "hastening",  # not "he hastens for them"
    ("قَنُوط", "قنط"): "despairing",  # not "despairs"
    ("ثُبُوت", "ثبت"): "being firmly planted",  # not "it is firmly planted"
    ("كَشْف", "كشف"): "removal",  # not "remove"
    ("زَهُوق", "زهق"): "bound to perish",  # not "to perish"
    ("طَلَب", "طلب"): "seeking",  # not "to find it"
    ("صَرْف", "صرف"): "averting",  # not "avert"
    ("زِلْزال", "زلزل"): "an earthquake",  # not "shake"
    ("تَقْتِيل", "قتل"): "complete massacre",  # not "and massacred completely"
    ("تَوْصِيَة", "وصي"): "a will",  # not "make a will"
    ("شُغُل", "شغل"): "occupation",  # not "will be occupied"
    ("مَسْح", "مسح"): "wiping",  # not "pass"
    ("زَجْر", "زجر"): "driving",  # not "strongly"
    ("مَوْر", "مور"): "shaking",  # not "shake"
    ("تَسْمِيَة", "سمو"): "naming",  # not "name"
    ("نَشْر", "نشر"): "scattering",  # not "far and wide"
    ("صَدْع", "صدع"): "a crack",  # not "cracks open"
    ("تَضْلِيل", "ضلل"): "leading astray",  # not "astray"
    ("تَبْذِير", "بذر"): "wastefulness",  # not "wastefully"
    ("مُبْلِس", "بلس"): "in despair",  # not "despair"
    ("ضَرَر", "ضرر"): "being disabled",  # not "disabled"
    ("مَحْيا", "حيي"): "life",  # not "my living"
    ("عَظْم", "عظم"): "a bone",  # not "my bones"
    ("مَعْذِرَة", "عذر"): "an excuse",  # not "to be absolved"
    ("قَمْطَرِير", "قمطر"): "distressful",  # not "and distressful"
    ("مَرْضِيَّة", "رضو"): "pleasing",  # not "and pleasing"
    ("عُسْرَى", "عسر"): "difficulty",  # not "towards difficulty"
    ("هَنِيئ", "هنأ"): "pleasant, wholesome",  # not "satisfaction"
    ("مَرِيئ", "مرأ"): "wholesome, easy",  # not "ease"
    ("كُفْران", "كفر"): "rejection, ingratitude",  # not "rejected"
    # Words of two senses, or whose gloss was of one phrase: وَرَآءَكُمْ ظِهْرِيًّا, "behind your backs".
    ("غُرْفَة", "غرف"): "a high dwelling; a handful scooped up",  # not "a high dwelling"
    ("عَنَت", "عنت"): "hardship, distress",  # not "committing sin"
    ("عالِي", "علو"): "high, upper; haughty",  # not "arrogant"
    # Words that twins.py makes one, where no one gloss says what the places say together.
    ("صاحِب", "صحب"): "a companion",  # not "companions"
    ("ابْن", "بني"): "a son (plural: sons, children)",  # not "son"
    ("أَب", "أبو"): "a father, a forefather",  # not "a father"
    ("مَوْلَى", "ولي"): "a protector, an ally; an heir",  # not "protector"; 4:33, 19:5
    ("فا", "فوه"): "a mouth",  # not "mouths"
    ("حَمْل", "حمل"): "a burden; a pregnancy",  # not "a burden"; 65:4
    ("جارِيَة", "جري"): "flowing; a ship",  # not "flowing"
    ("فاجِر", "فجر"): "wicked",  # not "a wicked"
    ("مَعِيشَة", "عيش"): "livelihood, a life",  # not "a life"
    ("خَبَر", "خبر"): "news, information",  # not "some information"
    ("خازِن", "خزن"): "a keeper, one who stores",  # not "one who stores"
    ("صافَّة", "صفف"): "lined up; with wings outspread",  # not "lined up"
    ("ذَلُول", "ذلل"): "tamed; made easy",  # not "trained"; 16:69, 67:15
    ("راعي", "رعي"): "a shepherd; one who looks after",  # not "one who observes"
    ("أَلَدّ", "لدد"): "fiercely quarrelsome",  # not "the most quarrelsome"; 19:97
    ("زارِع", "زرع"): "a sower, a grower",  # not "one who grows"
    ("رَجِل", "رجل"): "on foot; foot soldiers",  # not "foot"
    ("ساق", "سوق"): "a shin, a leg; a stem",  # not "the shin"; 48:29
    ("والِد", "ولد"): "a father (dual: parents)",  # not "the parents"
    ("يَتَمَنَّ", "مني"): "he wished",  # not "he wishes"
    ("باد", "بدو"): "a desert dweller; a visitor",  # not "living in desert"
    ("أَغْنَتْ", "غني"): "avail; enrich",  # not "availed", which is one of the two
    ("شَهَوَة", "شهو"): "desire, lust",  # not "lustfully"
    ("غَمْرَة", "غمر"): "confusion; agony",  # غَمَرَٰتِ ٱلْمَوْتِ of 6:93
    ("رادّ", "ردد"): "one who gives back; a repeller",  # not "repeller" for all four
    ("فَتَى", "فتي"): "a youth; a young servant",  # not "boy"
    # 53:51, its one perfect, came from بَقِيَ (morphology.MOVED).
    ("تُبْقِي", "بقي"): "spare, let remain",  # not "he spared"
    ("ظِهْرِيّ", "ظهر"): "cast behind the back",  # not "backs"
    ("اسْتَخَفَّ", "خفف"): "found light",  # not "you find light"
    ("جَدَل", "جدل"): "dispute, argument",  # not "quarrelsome"
    ("يُرْهِقَ", "رهق"): "overburdened",  # not "he would overburden them"
    ("سَمِيّ", "سمو"): "a namesake, an equal",  # not "name"
    ("عَصْف", "عصف"): "husk; blowing violently",  # not "husk"
    ("رَيْحان", "روح"): "scented plants; bounty",  # not "bounty"
    ("فَرَغْ", "فرغ"): "finished",  # not "you have finished"
    # Verbs whose meaning kept a person of one verse that `of_no_place` cannot take out by
    # itself, or that would be cut or unclear without him: "made them slip", "put him down".
    ("أَزَلَّ", "زلل"): "caused to slip",  # not "made them slip"
    ("يَسُومُ", "سوم"): "afflict",  # not "afflicting you"
    ("قَفَّيْ", "قفو"): "sent to follow",  # not "we sent"
    ("يُعَمَّرُ", "عمر"): "grant long life",  # not "we grant him long life"
    ("أَنسَى", "نسي"): "made forget",  # not "he made them forget"
    ("يُنظَرُ", "نظر"): "give respite",  # not "give me respite"
    ("تَحاضُّ", "حضض"): "urge one another",  # not "you feel the urge"
    ("أَكْثَرُ", "كثر"): "do much of, increase",  # not "you frequent"
    ("يُطِيقُ", "طوق"): "be able to do",  # not "can afford it"
    ("يُحْدِثُ", "حدث"): "bring about",  # not "I present"
    ("مَتَّعْ", "متع"): "grant enjoyment",  # not "I will grant him enjoyment"
    ("تَقَطَّعَ", "قطع"): "be cut off, split up",  # not "they cut off"
    ("أَعْنَتَ", "عنت"): "put in difficulties",  # not "he put you in difficulties"
    ("يُؤاخِذُ", "أخذ"): "take to task",  # not "he takes you to task"
    ("تَوَفَّى", "وفي"): "take in death",  # not "take them in death"
    ("وَفَّى", "وفي"): "pay in full",  # not "will pay them in full"
    ("حاسَبْ", "حسب"): "call to account",  # not "will call you to account"
    ("حُمِّلَ", "حمل"): "make carry",  # not "lay on us"
    ("كَفَّلَ", "كفل"): "put in the care of",  # not "put her in care"
    ("عَنِ", "عنت"): "suffer hardship",  # not "distresses you"
    ("غَدَ", "غدو"): "set out early",  # not "you left early morning"
    ("تَحُسُّ", "حسس"): "kill",  # not "you were killing them"
    ("تُصْعِدُ", "صعد"): "run uphill",  # not "you were running uphill"
    ("اسْتَزَلَّ", "زلل"): "caused to slip",  # not "made them slip"
    ("يُطْلِعَ", "طلع"): "inform",  # not "to inform you"
    ("أَخْزَيْ", "خزي"): "disgrace",  # not "will be disgraced"
    ("تُقْسِطُ", "قسط"): "do justice",  # not "you will be able to do justice"
    ("أَرْضَعَتْ", "رضع"): "nurse",  # not "she was nursing"
    ("يُحَكِّمُ", "حكم"): "make a judge",  # not "they make you judge"
    ("أَرْكَسَ", "ركس"): "cast back",  # not "cast them back"
    ("فَتَنُ", "فتن"): "put to the test",  # not "we tried"
    ("يُفْتِي", "فتي"): "give a ruling",  # not "gives you the ruling"
    ("واثَقَ", "وثق"): "bound by a covenant",  # not "he bound you"
    ("قَرَّبَ", "قرب"): "brought near",  # not "brought him near"
    ("أُفِكَ", "أفك"): "turn away, falsify",  # not "to turn us away"
    ("يُشْعِرُ", "شعر"): "make perceive",  # not "will make you perceive"
    ("أَغْوَيْ", "غوي"): "lead astray",  # not "you have sent me astray"
    ("قاسَمَ", "قسم"): "he swore to",  # not "he swore both of them"
    ("ادّارَكَ", "درك"): "overtook one another",  # not "they had overtaken one another"
    ("يَطْلُبُ", "طلب"): "seek",  # not "seeking it"
    ("يَجُرُّ", "جرر"): "drag",  # not "dragging him"
    ("يَسْبِتُ", "سبت"): "keep the Sabbath",  # not "they had Sabbath"
    ("نَسْتَدْرِجُ", "درج"): "gradually lead on",  # not "we will gradually lead them"
    ("يُقَلِّلُ", "قلل"): "made seem few",  # not "he made you as few"
    ("اسْتَنصَرَ", "نصر"): "seek help",  # not "they seek your help"
    ("اسْتَجارَ", "جور"): "seek protection",  # not "seek your protection"
    ("ثَبَّطَ", "ثبط"): "held back",  # not "he made them lag behind"
    ("أَدْرَى", "دري"): "make known",  # not "can make you know"
    ("سُيِّرَتْ", "سير"): "make travel, set moving",  # not "enables you to travel"
    ("يَسْتَنۢبِئُ", "نبأ"): "ask for news",  # not "they ask you to inform"
    ("تَلْفِتَ", "لفت"): "turn away",  # not "to turn us away"
    ("أَلْزَمَ", "لزم"): "made adhere, compelled",  # not "made them adhere"
    ("نَكِرَ", "نكر"): "found strange",  # not "he felt unfamiliar of them"
    ("أُتْرِفُ", "ترف"): "gave luxury",  # not "while we had given them luxury"
    ("الْتَقَطَ", "لقط"): "pick up",  # not "will pick him"
    ("تَفْقِدُ", "فقد"): "miss",  # not "we are missing"
    ("خَلَصُ", "خلص"): "withdrew apart",  # not "they secluded themselves"
    ("أَبْرَحَ", "برح"): "leave, cease",  # not "will I leave"
    ("تَفْتَؤُا۟", "فتأ"): "cease",  # not "you will not cease"
    ("تُفَنِّدُ", "فند"): "think weakened in mind",  # not "you think me weakened in mind"
    ("يُسِيغُ", "سوغ"): "swallow",  # not "swallowing it"
    ("اجْنُبْ", "جنب"): "keep away",  # not "keep me away"
    ("أَسْقَيْ", "سقي"): "give to drink",  # not "we gave it to you to drink"
    ("تُرِيحُ", "روح"): "bring in from pasture",  # not "you bring them in"
    ("تَسْرَحُ", "سرح"): "take out to pasture",  # not "you take them out"
    ("تُسِيمُ", "سوم"): "pasture cattle",  # not "you pasture your cattle"
    ("رَبَّيَ", "ربو"): "brought up",  # not "they brought me up"
    ("أَصْفَى", "صفو"): "he has chosen",  # not "he has chosen you"
    ("تَقْرِضُ", "قرض"): "pass away from",  # not "passing away from them"
    ("يُحاوِرُ", "حور"): "talk with",  # not "talking with him"
    ("تُصاحِبْ", "صحب"): "accompany",  # not "keep me as a companion"
    ("يُضَيِّفُ", "ضيف"): "offer hospitality",  # not "offer them hospitality"
    ("يُبْدِلَ", "بدل"): "give in exchange",  # not "would change for them"
    ("تَمَثَّلَ", "مثل"): "he assumed the likeness",  # not "he assumed for her the likeness"
    ("تَؤُزُّ", "أزز"): "incite",  # not "inciting them"
    ("اصْطَنَعْ", "صنع"): "chose",  # not "I have chosen you"
    ("أَعْجَلَ", "عجل"): "made hasten",  # not "made you hasten"
    ("يَتَخافَتُ", "خفت"): "murmur",  # not "they are murmuring"
    ("نَذِلَّ", "ذلل"): "be humiliated",  # not "we were humiliated"
    ("يَسْتَنقِذُ", "نقذ"): "take back",  # not "they take it back"
    ("كاتِبُ", "كتب"): "make a contract of freedom with",  # not "give them writing"
    ("لَقَّى", "لقي"): "make meet, grant",  # not "will cause them to meet"
    ("تَعْبَثُ", "عبث"): "amuse oneself",  # not "amusing yourselves"
    ("أَوْزِعْ", "وزع"): "grant power",  # not "grant me power"
    ("يَسْتَصْرِخُ", "صرخ"): "cry out for help to",  # not "cried out to him for help"
    ("يَمْهَدُ", "مهد"): "prepare",  # not "they are preparing"
    ("زُوِّجَتْ", "زوج"): "pair, give in marriage",  # not "we will marry them"
    ("يُجاوِرُ", "جور"): "be a neighbor of",  # not "they will remain your neighbors"
    ("تَلَّ", "تلل"): "he put down",  # not "he put him down"
    ("أَكْفِلْ", "كفل"): "entrust to",  # not "entrust her to me"
    ("تَسْتَتِرُ", "ستر"): "cover oneself",  # not "covering yourselves"
    ("تَمارَ", "مري"): "doubt",  # not "will you doubt"
    ("يُوبِقْ", "وبق"): "destroy",  # not "he could destroy them"
    ("أَبْرَمُ", "برم"): "determined",  # not "have they determined"
    ("أَصَمَّ", "صمم"): "he made deaf",  # not "he made them deaf"
    ("شَغَلَتْ", "شغل"): "kept busy",  # not "kept us busy"
    ("أَظْفَرَ", "ظفر"): "he gave victory",  # not "he gave you victory"
    ("تَزَيَّلُ", "زيل"): "be apart",  # not "they had been apart"
    ("أَطْغَيْ", "طغي"): "made transgress",  # not "I made him transgress"
    ("صَبَّحَ", "صبح"): "came upon in the morning",  # not "seized them in the morning"
    ("نَبْرَأَ", "برأ"): "bring into existence",  # not "we bring it into existence"
    ("تَشْتَكِي", "شكو"): "complain",  # not "she directs her complaint"
    ("أَوْجَفْ", "وجف"): "make an expedition",  # not "you made expedition"
    ("عادَيْ", "عدو"): "be an enemy of",  # not "you have been enemies"
    ("يُزْلِقُ", "زلق"): "make slip",  # not "make you slip"
    ("مَهِّلِ", "مهل"): "allow respite",  # not "allow them respite"
    ("أَرْسَى", "رسو"): "he made firm",  # not "he made them firm"
    ("انكَدَرَتْ", "كدر"): "lose luster",  # not "fall, losing their luster"
    ("أَمْهِلْ", "مهل"): "give respite to",  # not "give respite to them"
    ("نُقْرِئُ", "قرأ"): "make recite",  # not "we will make you recite"
    ("دَلَّى", "دلو"): "he made fall",  # not "he made both of them fall"
    # Verbs that the Quran has only in the passive. The app shows them in the active, and the
    # meaning says the active too: أَشْرَبَ, "make drink", at its place "they were made to drink".
    ("أُشْرِبُ", "شرب"): "make drink",  # not "they were made to drink"
    ("أُهِلَّ", "هلل"): "dedicate",  # not "has been dedicated"
    ("أُحْصِرُ", "حصر"): "hold back",  # not "you are held back"
    ("زُلْزِلُ", "زلزل"): "shake",  # not "is shaken"
    ("اؤْتُمِنَ", "أمن"): "entrust",  # not "is entrusted"
    ("يُطَوَّقُ", "طوق"): "put around the neck",  # not "their necks will be encircled"
    ("زُحْزِحَ", "زحزح"): "draw away",  # not "is drawn away"
    ("يُحْمَدُ", "حمد"): "praise",  # not "they be praised"
    ("شُبِّهَ", "شبه"): "make appear so",  # not "it was made to appear"
    ("يُنفَ", "نفي"): "exile",  # not "they be exiled"
    ("اسْتُحْفِظُ", "حفظ"): "entrust with",  # not "they were entrusted"
    ("عُثِرَ", "عثر"): "discover",  # not "it is discovered"
    ("أُبْسِلُ", "بسل"): "give up to destruction",  # not "is given up to destruction"
    ("تُفَتَّحُ", "فتح"): "open",  # not "be opened"
    ("تُكْوَى", "كوي"): "brand",  # not "will be branded"
    ("خُلِّفُ", "خلف"): "leave behind",  # not "were left behind"
    ("عُمِّيَتْ", "عمي"): "make obscure",  # not "has been obscured"
    ("اجْتُثَّتْ", "جثث"): "uproot",  # not "uprooted"
    ("سُكِّرَتْ", "سكر"): "dazzle",  # not "have been dazzled"
    ("يُغاثُ", "غوث"): "relieve",  # not "they will be relieved"
    ("حُلُّ", "حلي"): "adorn",  # not "they will be adorned"
    ("يُخَيَّلُ", "خيل"): "make seem",  # not "seemed"
    ("يُصْحَبُ", "صحب"): "protect, accompany",  # not "can be protected"
    ("نُكِسُ", "نكس"): "turn upside down",  # not "they were turned"
    ("يُصْهَرُ", "صهر"): "melt",  # not "will be melted"
    ("هُدِّمَتْ", "هدم"): "demolish",  # not "have been demolished"
    ("بُرِّزَتِ", "برز"): "make manifest",  # not "will be made manifest"
    ("كُبْكِبُ", "كبكب"): "overturn",  # not "they will be overturned"
    ("كُبَّتْ", "كبب"): "cast down",  # not "will be cast down"
    ("يُجْبَى", "جبي"): "bring",  # not "are brought"
    ("تُقْلَبُ", "قلب"): "turn back",  # not "you will be returned"
    ("يُحْبَرُ", "حبر"): "delight",  # not "will be delighted"
    ("فُزِّعَ", "فزع"): "remove fear",  # not "fear is removed"
    ("يُسْحَبُ", "سحب"): "drag",  # not "they will be dragged"
    ("يُسْجَرُ", "سجر"): "burn",  # not "they will be burned"
    ("يُنَشَّؤُا۟", "نشأ"): "bring up",  # not "is brought up"
    ("يُفَتَّرُ", "فتر"): "make subside",  # not "will it subside"
    ("ازْدُجِرَ", "زجر"): "he repelled",  # not "he was repelled"
    ("رُجَّتِ", "رجج"): "shake",  # not "will be shaken"
    ("بُسَّتِ", "بسس"): "crumble",  # not "will be crumbled"
    ("يُصَدَّعُ", "صدع"): "give a headache",  # not "they will get headache"
    ("دُكَّتِ", "دكك"): "level",  # not "is leveled"
    ("يُبَصَّرُ", "بصر"): "make see",  # not "they will be made to see each other"
    ("نُقِرَ", "نقر"): "blow",  # not "is blown"
    ("يُؤْثَرُ", "أثر"): "hand down, imitate",  # not "imitated"
    ("فُرِجَتْ", "فرج"): "cleave asunder",  # not "is cleft asunder"
    ("أُقِّتَتْ", "وقت"): "appoint a time for",  # not "are gathered to their appointed time"
    ("عُطِّلَتْ", "عطل"): "leave untended",  # not "are left untended"
    ("سُجِّرَتْ", "سجر"): "make overflow",  # not "are made to overflow"
    ("كُشِطَتْ", "كشط"): "strip away",  # not "is stripped away"
    ("سُعِّرَتْ", "سعر"): "set ablaze",  # not "is set ablaze"
    ("بُعْثِرَ", "بعثر"): "overturn, scatter",  # not "are overturned"
    ("ثُوِّبَ", "ثوب"): "reward",  # not "been rewarded"
    ("سُطِحَتْ", "سطح"): "spread out",  # not "it is spread out"
    ("يُجَنَّبُ", "جنب"): "keep away from",  # not "will be removed from it"
    ("حُصِّلَ", "حصل"): "make apparent",  # not "is made apparent"
    # Nouns shown in the singular, whose places are all or nearly all plurals or duals. Of a
    # participle it is "one who", as above, and "a woman who" where the place is of women.
    ("عالَم", "علم"): "a world",  # not "the worlds"
    ("مَغْضُوب", "غضب"): "one who earned wrath",  # not "those who earned wrath"
    ("مُفْلِح", "فلح"): "successful",  # not "the successful ones"
    ("مُصْلِح", "صلح"): "a reformer",  # not "reformers"
    ("صالِحَة", "صلح"): "a righteous deed",  # not "righteous deeds"
    ("خاسِر", "خسر"): "a loser",  # not "losers"
    ("خَلِيفَة", "خلف"): "a successor, a vicegerent",  # not "successors"
    ("صابِئ", "صبأ"): "a Sabian",  # not "the Sabians"
    ("لَوْن", "لون"): "a color",  # not "colors"
    ("ناظِر", "نظر"): "an observer",  # not "the observers"
    ("مُمْتَري", "مري"): "a doubter",  # not "the doubters"
    ("لاعِن", "لعن"): "one who curses",  # not "the ones who curse"
    ("بَطْن", "بطن"): "a belly",  # not "the bellies"
    ("مُوفي", "وفي"): "one who fulfills",  # not "those who fulfill"
    ("لِباس", "لبس"): "clothing, a covering",  # not "garments"
    ("مُعْتَدي", "عدو"): "a transgressor",  # not "the transgressors"
    ("مُتَطَهِّر", "طهر"): "one who purifies himself",  # not "those who purify themselves"
    ("مُطَلَّقَة", "طلق"): "a divorced woman",  # not "the women who are divorced"
    ("وارِث", "ورث"): "an inheritor",  # not "the inheritors"
    ("نَفَقَة", "نفق"): "an expenditure",  # not "expenditures"
    ("راسِخ", "رسخ"): "firm",  # not "those firm"
    ("مُنفِق", "نفق"): "one who spends",  # not "those who spend"
    ("مُسْتَغْفِر", "غفر"): "one who seeks forgiveness",  # not "those who seek forgiveness"
    ("رَمْز", "رمز"): "a gesture",  # not "gestures"
    ("قَلَم", "قلم"): "a pen",  # not "pens"
    ("مُقَرَّب", "قرب"): "one brought near",  # not "those brought near"
    ("حَوارِيّ", "حور"): "a disciple",  # not "the disciples"
    ("ماكِر", "مكر"): "a planner",  # not "the planners"
    ("بِطانَة", "بطن"): "an intimate, a lining",  # not "intimates"
    ("عافي", "عفو"): "one who pardons",  # not "those who pardon"
    ("مُكَذِّب", "كذب"): "a denier",  # not "deniers"
    ("رِبِّيّ", "ربب"): "a religious scholar",  # not "religious scholars"
    ("مُتَوَكِّل", "وكل"): "one who puts trust",  # not "the ones who put trust"
    ("مُسافِحَة", "سفح"): "one who commits immorality",  # not "those who commit immorality"
    ("قَوّام", "قوم"): "one who stands firm, a protector",  # not "protectors"
    ("مُنافِق", "نفق"): "a hypocrite",  # not "hypocrites"
    ("حِذْر", "حذر"): "precaution",  # not "precautions"
    ("ثُبَة", "ثبي"): "a group",  # not "groups"
    ("مُجاهِد", "جهد"): "one who strives",  # not "the ones who strive"
    ("مَوْقُوت", "وقت"): "fixed in time",  # not "fixed times"
    ("دَرْك", "درك"): "a depth",  # not "the depths"
    ("مُؤْتي", "أتي"): "one who gives",  # not "the ones who give"
    ("مُكَلِّب", "كلب"): "one who trains animals to hunt",  # not "ones who train animals to hunt"
    ("رِجْل", "رجل"): "a foot",  # not "feet"
    ("نَقِيب", "نقب"): "a leader",  # not "leaders"
    ("داخِل", "دخل"): "one who enters",  # not "those who enter"
    ("سَمّاع", "سمع"): "a listener",  # not "listeners"
    ("أَكّال", "أكل"): "a devourer",  # not "devourers"
    ("مُقْسِط", "قسط"): "one who acts justly",  # not "those who act justly"
    ("قِسِّيس", "قسس"): "a priest",  # not "priests"
    ("مُنتَهي", "نهي"): "one who abstains",  # not "the ones who abstain"
    ("رازِق", "رزق"): "a provider",  # not "the providers"
    ("دابِر", "دبر"): "the root, the last remnant",  # not "the roots"
    ("فاصِل", "فصل"): "one who decides",  # not "the deciders"
    ("حاسِب", "حسب"): "a reckoner",  # not "reckoners"
    ("آفِل", "أفل"): "one that sets",  # not "the ones that set"
    ("ظُفُر", "ظفر"): "a claw",  # not "claws"
    ("مُنتَظِر", "نظر"): "one who waits",  # not "those who wait"
    ("غابِر", "غبر"): "one who remains behind",  # not "those who remain behind"
    ("حاكِم", "حكم"): "a judge",  # not "the judges"
    ("فاتِح", "فتح"): "one who decides",  # not "those who decide"
    ("بَرَكَة", "برك"): "a blessing",  # not "blessings"
    ("حاشِر", "حشر"): "a gatherer",  # not "gatherers"
    ("مُلْقي", "لقي"): "one who throws",  # not "the ones to throw"
    ("مُفْتَري", "فري"): "one who invents lies",  # not "inventors"
    ("مُبْطِل", "بطل"): "a falsifier",  # not "falsifiers"
    ("عُنُق", "عنق"): "a neck",  # not "necks"
    ("وَلِيجَة", "ولج"): "an intimate",  # not "intimates"
    ("فائِز", "فوز"): "successful",  # not "the successful ones"
    ("مَسْكَن", "سكن"): "a dwelling",  # not "the dwellings"
    ("مَغارَة", "غور"): "a cave",  # not "caves"
    ("مُؤَلَّفَة", "ألف"): "inclined",  # not "the ones inclined"
    ("مُنافِقَة", "نفق"): "a hypocrite woman",  # not "the hypocrite women"
    ("مُؤْتَفِكَة", "أفك"): "an overturned city",  # not "the overturned cities"
    ("مُطَّوِّع", "طوع"): "one who gives willingly",  # not "the ones who give willingly"
    ("مُخَلَّف", "خلف"): "one left behind",  # not "those who remained behind"
    ("خالِف", "خلف"): "one who stays behind",  # not "those who stay behind"
    ("قَبْر", "قبر"): "a grave",  # not "the graves"
    ("مُعَذِّر", "عذر"): "one who makes excuses",  # not "the ones who make excuses"
    ("مُطَّهِّر", "طهر"): "one who purifies himself",  # not "the ones who purify themselves"
    ("تائِب", "توب"): "one who turns in repentance",  # not "those who turn in repentance"
    ("حامِد", "حمد"): "one who praises",  # not "those who praise"
    ("سائِح", "سيح"): "one who goes out",  # not "those who go out"
    ("آمِر", "أمر"): "one who enjoins",  # not "those who enjoin"
    ("ناهي", "نهي"): "one who forbids",  # not "those who forbid"
    ("مُنذَر", "نذر"): "one who was warned",  # not "those who were warned"
    ("أَخْسَر", "خسر"): "the greatest loser",  # not "the greatest losers"
    ("مُغْرَق", "غرق"): "one drowned",  # not "the ones drowned"
    ("ضَيْف", "ضيف"): "a guest, guests",  # not "guests"
    ("رَهْط", "رهط"): "a family, a group of men",  # not "family heads"
    ("ذاكِر", "ذكر"): "one who remembers",  # not "those who remember"
    ("زاهِد", "زهد"): "one keen to give up",  # not "those keen to give up"
    ("خاطِئ", "خطأ"): "a sinner",  # not "sinners"
    ("مُنكِر", "نكر"): "one who rejects",  # not "rejecters"
    ("مَثُلَة", "مثل"): "an exemplary punishment",  # not "similar punishments"
    ("حِلْيَة", "حلي"): "an ornament",  # not "ornaments"
    ("فَرْع", "فرع"): "a branch",  # not "branches"
    ("مُسْتَقْدِم", "قدم"): "one who goes before",  # not "the preceding ones"
    ("مُسْتَأْخِر", "أخر"): "one who comes later",  # not "the later ones"
    ("مُتَوَسِّم", "وسم"): "one who discerns",  # not "those who discern"
    ("مُقْتَسِم", "قسم"): "one who divided",  # not "those who divided"
    ("ثَقَل", "ثقل"): "a burden",  # not "burdens"
    ("عَلامَة", "علم"): "a landmark",  # not "landmarks"
    ("شارِب", "شرب"): "a drinker",  # not "the drinkers"
    ("مُتْرَف", "ترف"): "a wealthy person",  # not "wealthy people"
    ("مُبَذِّر", "بذر"): "a spendthrift",  # not "the spendthrifts"
    ("مُكْث", "مكث"): "staying, an interval",  # not "intervals"
    ("ماكِث", "مكث"): "remaining",  # not "abide"
    ("ذِراع", "ذرع"): "a cubit, a foreleg",  # not "cubits"
    ("سُرادِق", "سردق"): "a surrounding wall",  # not "walls"
    ("ضِدّ", "ضدد"): "an opponent",  # not "opponents"
    ("نَسْف", "نسف"): "scattering",  # not "particles"
    ("لَبُوس", "لبس"): "a coat of armor",  # not "coats of armor"
    ("خَصْم", "خصم"): "a litigant",  # not "the litigants"
    ("مُخْبِت", "خبت"): "humble",  # not "the humble ones"
    ("آكِل", "أكل"): "one who eats",  # not "those who eat"
    ("مُهْلَك", "هلك"): "one who was destroyed",  # not "those who were destroyed"
    ("عادّ", "عدد"): "one who keeps count",  # not "those who keep count"
    ("غافِلَة", "غفل"): "an unaware woman",  # not "the unaware women"
    ("سُوق", "سوق"): "a market",  # not "the markets"
    ("مَسْجُون", "سجن"): "one imprisoned",  # not "those imprisoned"
    ("شافِع", "شفع"): "an intercessor",  # not "intercessors"
    ("مَرْجُوم", "رجم"): "one who is stoned",  # not "those who are stoned"
    ("باقي", "بقي"): "remaining",  # not "the remaining ones"
    ("واعِظ", "وعظ"): "an advisor",  # not "the advisors"
    ("مُعَذَّب", "عذب"): "one to be punished",  # not "the ones to be punished"
    ("مُسَحَّر", "سحر"): "one bewitched",  # not "those bewitched"
    ("قالي", "قلي"): "one who detests",  # not "those who detest"
    ("مُخْسِر", "خسر"): "one who causes loss",  # not "those who cause loss"
    ("نادِي", "ندي"): "a meeting, an assembly",  # not "meetings"
    ("مُبَشِّرَة", "بشر"): "a bearer of glad tidings",  # not "bearers of glad tidings"
    ("مُعَوِّق", "عوق"): "one who hinders",  # not "those who hinder"
    ("مُحْسِنَة", "حسن"): "a woman who does good",  # not "the good-doers"
    ("صادِقَة", "صدق"): "a truthful woman",  # not "the truthful women"
    ("مُتَصَدِّقَة", "صدق"): "a woman who gives charity",  # not "the women who give charity"
    ("صائِم", "صوم"): "a man who fasts",  # not "the men who fast"
    ("صائِمَة", "صوم"): "a woman who fasts",  # not "the women who fast"
    ("ذاكِرَة", "ذكر"): "a woman who remembers",  # not "the women who remember"
    ("مُرْجِف", "رجف"): "one who spreads rumors",  # not "those who spread rumors"
    ("سابِغَة", "سبغ"): "a full coat of mail",  # not "full coats of mail"
    ("زاجِرَة", "زجر"): "one who drives",  # not "those who drive"
    ("تالِيَة", "تلو"): "one who recites",  # not "those who recite"
    ("مُشْتَرِك", "شرك"): "a sharer",  # not "sharers"
    ("قاصِرَة", "قصر"): "one of modest gaze",  # not "companions of modest gaze"
    ("عِين", "عين"): "large-eyed",  # not "large eyes"
    ("مُدْحَض", "دحض"): "a loser",  # not "the losers"
    ("مُسَبِّح", "سبح"): "one who glorifies",  # not "those who glorify"
    ("صافِنَة", "صفن"): "an excellent bred steed",  # not "excellent bred steeds"
    ("مُصْطَفَيْن", "صفو"): "a chosen one",  # not "the chosen ones"
    ("مُتَكَلِّف", "كلف"): "one who pretends",  # not "the ones who pretend"
    ("مُمْسِكَة", "مسك"): "one who withholds",  # not "withholders"
    ("ساخِر", "سخر"): "a mocker",  # not "the mockers"
    ("مُعْتَب", "عتب"): "one who receives favor",  # not "those who receive favor"
    ("نَعْمَة", "نعم"): "ease, pleasant things",  # not "pleasant things"
    ("ظانّ", "ظنن"): "one who assumes",  # not "who assume"
    ("راشِد", "رشد"): "rightly guided",  # not "the guided ones"
    ("ذارِيَة", "ذرو"): "one that scatters",  # not "those scattering"
    ("حامِلَة", "حمل"): "one that carries",  # not "those carrying"
    ("مُقَسِّمَة", "قسم"): "one that distributes",  # not "those distributing"
    ("خَرّاص", "خرص"): "a liar",  # not "the liars"
    ("ماهِد", "مهد"): "one who spreads",  # not "the spreaders"
    ("مُنشِئ", "نشأ"): "a producer",  # not "the producers"
    ("مُقْوي", "قوي"): "a wayfarer in the desert",  # not "the wayfarers in the desert"
    ("مُسْتَخْلَف", "خلف"): "a trustee",  # not "trustees"
    ("مُصَّدِّق", "صدق"): "a man who gives charity",  # not "the men who give charity"
    ("مُصَّدِّقَة", "صدق"): "a woman who gives charity",  # not "the women who give charity"
    ("لِينَة", "لين"): "a palm-tree",  # not "palm-trees"
    ("مُهاجِرَة", "هجر"): "a woman who emigrates",  # not "emigrants"
    ("عابِدَة", "عبد"): "a woman who worships",  # not "who worship"
    ("سائِحَة", "سيح"): "a woman who fasts",  # not "who fast"
    ("مُصَلّي", "صلو"): "one who prays",  # not "those who pray"
    ("غُصَّة", "غصص"): "choking",  # not "chokes"
    ("خائِض", "خوض"): "a vain talker",  # not "the vain talkers"
    ("أَسْر", "أسر"): "form, build",  # not "forms"
    ("مُرْسَلَة", "رسل"): "one sent forth",  # not "the ones sent forth"
    ("ناشِرَة", "نشر"): "one that scatters",  # not "the ones that scatter"
    ("فارِقَة", "فرق"): "one that separates",  # not "those who separate"
    ("مُلْقِيَة", "لقي"): "one that brings down",  # not "those who bring down"
    ("مُعْصِرَة", "عصر"): "a rain cloud",  # not "the rain clouds"
    ("نازِعَة", "نزع"): "one that extracts",  # not "those who extract"
    ("ناشِطَة", "نشط"): "one that draws out",  # not "those who draw out"
    ("سابِحَة", "سبح"): "one that glides",  # not "those who glide"
    ("سابِقَة", "سبق"): "one that races",  # not "those who race each other"
    ("مُدَبِّرَة", "دبر"): "one that arranges",  # not "those who arrange"
    ("مُطَفِّف", "طفف"): "one who gives less",  # not "those who give less"
    ("مُتَنافِس", "نفس"): "an aspirer",  # not "the aspirers"
    ("عادِيَة", "عدو"): "a racer",  # not "the racers"
    ("مُورِيَة", "وري"): "a producer of sparks",  # not "the producers of sparks"
    ("نَفّاثَة", "نفث"): "one who blows",  # not "the blowers"
    # Nouns shown in the plural, with a meaning in the singular.
    ("رِهان", "رهن"): "pledges",  # not "pledge"
    ("مَناكِب", "نكب"): "paths",  # not "paths thereof"
    # Not what the word says.
    ("فَرْث", "فرث"): "the contents of the bowels",  # not "bowels"
}


def _by_word(table: dict) -> dict:
    """Marks may be typed in either order; the corpus has one."""
    return {tuple(unicodedata.normalize("NFC", s) for s in k): v for k, v in table.items()}


BY_HAND, IN_OUR_WORDS = _by_word(BY_HAND), _by_word(IN_OUR_WORDS)
assert not BY_HAND.keys() & IN_OUR_WORDS.keys()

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
    t = re.sub(r"\[[^\]]*\]", "", t).replace('"', "")
    return re.sub(r"\s+", " ", t).strip(" ,;:-.'")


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


_EMPHATIC = re.compile(r"^(surely|certainly|indeed),? (?=\w)")
_BEING = re.compile(r"\W*(?:\w+ )??\((?:\w+ )?(is|are|was|were|be)\) (\w+)")
_OF_A_PREFIX = re.compile(r"^(with|by|in|at|to|for|like|as|of|on|from) (?=\w)")
_POSSESSIVE = re.compile(r"^(my|your|his|her|its|our|their) (?=\w)")
_ANY = re.compile(r"^any (?=\w)")


def without_attached(gloss: str, raw: str, segments: list, main: int) -> str:
    """The bare gloss of a noun or a verb without the English of what is attached to
    it: بِعَصَاكَ "with your staff" -> "staff", لَأَمْلَأَنَّ "surely I will fill" -> "I will
    fill". "Any" goes as well, which is of a negative sentence: "any harm". A verb of
    being something gets its "is" back from `raw`, the gloss as the source has it:
    "(are) heavy"."""
    _, pos, feats = segments[main]
    if pos == "P" or "PRON" in feats:
        return gloss
    gloss = _EMPHATIC.sub("", gloss)
    if pos == "V":
        m = _BEING.match(raw.lower())
        being = m and gloss.startswith(m[2]) and not m[2].endswith("ing")
        return f"{m[1]} {gloss}" if being else gloss
    if any(p == "P" and not {"DET", "CONJ", "EMPH"} & set(f) for _, p, f in segments[:main]):
        gloss = _OF_A_PREFIX.sub("", gloss)
    if any({"PRON", "SUFF"} <= set(f) for _, _, f in segments[main + 1:]):
        gloss = _POSSESSIVE.sub("", gloss)
    return _ANY.sub("", gloss)


_SUBJECT = re.compile(r"^(?:you all|you|they|we|i|she) (?=\w)")
_HELPING = re.compile(r"^(?:(?:will|would|shall|should|can|could|may|might|has|have|had) (?=\w))+")
_MODAL = re.compile(r"^(?:will|would|shall|should|can|could|may|might) (?=\w)")
_OBJECT = re.compile(r"(?<=\w)(?: both of)? (?:you|them|him|her|us|me|it)$")
_ONESELF = re.compile(r"\b(?:themselves|yourselves|yourself|myself|ourselves)\b")
_OF_ONE_PLACE = re.compile(
    r"\b(?:you|your|they|them|their|we|us|our|i|me|my|she|her|him|themselves|yourselves|yourself)\b")


def of_no_place(gloss: str) -> str:
    """The meaning of a verb without the persons of the verse it is taken from: "we
    will save" -> "save", "I have conveyed to you" -> "conveyed to", "warns you" ->
    "warns". "He" stays as a subject: a verb is shown in that person. Who does it to
    himself stays too: "humble themselves" -> "humble oneself"."""
    bare = _SUBJECT.sub("", gloss)
    if bare != gloss:
        bare = _HELPING.sub("", bare)
    bare = _ONESELF.sub("oneself", _OBJECT.sub("", bare))
    if bare != gloss:
        bare = _EMPHATIC.sub("", _MODAL.sub("", bare))
        bare = re.sub(r"^(?:am|are) (?=\w)", "be ", bare)
    return bare


@dataclasses.dataclass
class Said:
    """What the gloss of one place says of its word."""

    gloss: str  # bare, in lower case; "" if all of it is in brackets
    rank: int
    verb: bool
    passive: bool  # the form, or the English once its brackets are gone
    alone: str  # `gloss` without the English of what is attached to the word

    @staticmethod
    def of(gloss: str, segments: list, main: int) -> Said:
        _, pos, feats = segments[main]
        raw = gloss
        turned = _passive(gloss) if pos == "V" else None
        if turned:
            # Without its brackets "it (was) extinguished" would say the opposite.
            gloss = f"{gloss[:turned.start()]}{turned[1]} {gloss[turned.start(2):]}"
        bare = without_conjunction(bare_gloss(gloss), segments).lower()
        return Said(
            bare, plainness(segments, main),
            pos == "V", pos == "V" and ("PASS" in feats or turned is not None),
            without_attached(bare, raw, segments, main))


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
        self._left = BY_HAND | IN_OUR_WORDS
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
            own = any(chosen == p.gloss for p in said)
            assert own == (key in BY_HAND), (
                f"{shown}: {chosen} is {'one' if own else 'none'} of its glosses, see the two tables")
        elif said:
            # A verb may have lost its subject on the way, and is no gloss then.
            chosen = next((p.alone for p in speaking if p.gloss == chosen), chosen)
            share = max((senses[x] for x in _senses(chosen)), default=0) / len(said)
            if len(said) >= MANY and share * FEW < 1:
                self.rare.append((share, len(said), shown, chosen, collections.Counter(
                    p.gloss for p in said)))
        if is_verb:
            if key not in IN_OUR_WORDS:
                chosen = of_no_place(chosen)
            assert not _OF_ONE_PLACE.search(chosen), (
                f"{shown}: {chosen} speaks of the persons of one verse, see IN_OUR_WORDS")
        return chosen

    def report(self) -> None:
        assert not self._left, f"no such words: {list(self._left)}"
        print(f"meanings that stand for less than one place in {FEW}: {len(self.rare)}")
        for share, n, shown, chosen, glosses in sorted(self.rare, key=lambda r: r[0]):
            print(f"  {shown} {n} places, {share:.0%}: {chosen} | "
                  + ", ".join(f"{g} {k}" for g, k in glosses.most_common(12)))
