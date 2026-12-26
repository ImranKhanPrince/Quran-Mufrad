"""The English meaning of every dictionary word, chosen from the glosses of its
places in the Quran.

First the sense: the English word that translates the most places, whatever form
the word has there. Then the wording: among the places with that sense the one
that stands closest to the dictionary form, so that أَنفَقَ is "he spent" and not
"they spend". Without the first step a word that stands once in its plain form
and forty times in others would have the meaning of that one place: بَرّ,
"righteous" once, but "land" in twelve of its places.

The gloss of a noun is then rid of what belongs to its neighbours or to the pieces
attached to it (`without_attached`): عَصا is "staff", not "with your staff".

Where this still gives a meaning that misleads, `BY_HAND` says which of the
word's glosses is right, and `IN_OUR_WORDS` what to write where none of them is.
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
    ("عَجِبُ", "عجب"): "they wonder",
    ("سُيِّرَتْ", "سير"): "enables you to travel",
    ("طَلَعَ", "طلع"): "has he looked",
    ("يُعَمَّرُ", "عمر"): "we grant him long life",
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
    ("عَصْف", "عصف"): "husk",  # not "violently"
    ("أَسْكَن", "سكن"): "have settled",  # not "he can cause the wind to become still"
    ("أَلْزَمَ", "لزم"): "made them adhere",  # not "should we compel you it"
    ("يُرْهِقَ", "رهق"): "he would overburden them",  # not "be hard me"
    ("يَذَرَ", "وذر"): "leave",  # not "it left"
    ("مُنكِر", "نكر"): "rejecters",  # not "knew him not"
    ("هَوَى", "هوي"): "it goes down",  # not "desire"
    ("اخْتَلَطَ", "خلط"): "mingles",  # not "absorbs"
    ("كَبِيرَة", "كبر"): "great",  # not "a great"
    ("أَسْرَى", "سري"): "travel by night",  # not "travel"
    ("يُثْبِتُ", "ثبت"): "confirms",  # not "that they restrain you"
    ("فَرَغْ", "فرغ"): "you have finished",  # not "soon we will attend"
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
    ("ظالِمِي", "ظلم"): "wronging",  # not "they wronging"
    ("خَوَّلَ", "خول"): "he bestows on him",  # not "we bestowed you"
    ("حَفِظَ", "حفظ"): "guard",  # not "them to guard"
    ("يَلْحَقُ", "لحق"): "joined",  # not "yet joined"
    ("طَوْل", "طول"): "wealth",  # not "afford"
    ("تَبَّ", "تبب"): "perish",  # not "perish he"
    ("هَيِّن", "هون"): "easy",  # not "easy for me"
    ("أَصْفَى", "صفو"): "he has chosen you",  # not "then has your lord chosen you"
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
    ("مُعَذَّب", "عذب"): "the ones to be punished",  # not "will be punished"
    ("خالِد", "خلد"): "abiding forever",  # not "abide forever"
    ("سَمْع", "سمع"): "the hearing",  # not "hear"
    ("مُعْرِض", "عرض"): "turning away",  # not "turn away"
    ("آخِذ", "أخذ"): "taking",  # not "has grasp"
    ("داخِل", "دخل"): "those who enter",  # not "enter"
    ("باسِط", "بسط"): "stretching out",  # not "stretched"
    ("آتِي", "أتي"): "coming",  # not "come"
    ("مُلْقي", "لقي"): "the ones to throw",  # not "throw"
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
    ("امْرَأ", "مرأ"): "a man",  # not "an evil man"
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
    ("حَسْرَت", "حسر"): "regret",  # not "oh! our regret"
    ("حَسْرَتَى", "حسر"): "regret",  # not "oh! my regret"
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
    ("بُنَىّ", "بني"): "sons, children",  # not "children"
    ("بُنَيّ", "بني"): "a little son",  # not "my son"
    ("مُسْتَهْزِء", "هزأ"): "a mocker",  # not "mockers"
    ("خُطُوَة", "خطو"): "a footstep",  # not "footsteps"
    ("حُرُمَة", "حرم"): "a sacred thing",  # not "sacred rites"
    ("غَمَرَة", "غمر"): "an agony",  # not "agonies"
    ("هَمَزَة", "همز"): "a suggestion",  # not "suggestions"
    ("حُجُرَة", "حجر"): "a private chamber",  # not "the private chambers"
    ("غُرُفَة", "غرف"): "a high dwelling",  # not "the high dwellings"
    ("غُرْفَة", "غرف"): "a high dwelling",  # not "lofty mansions"
    ("بِنْت", "بني"): "a daughter",  # not "daughters"
    ("مُهْتَدي", "هدي"): "a guided one",  # not "guided-ones"
    ("رَبّانِيِّن", "ربب"): "a man of the Lord, a rabbi",  # not "worshippers of the lord"
    ("مُغِيرَة", "غير"): "one that charges",  # not "the chargers"
    ("مُهْلِكِي", "هلك"): "one who destroys",  # not "one to destroy"
    ("والِدَي", "ولد"): "a parent",  # not "my parents"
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
    ("ذارِيَة", "ذرو"): "those scattering",  # not "by those scattering"
    ("تَحاوُر", "حور"): "dialogue",  # not "dialogue of both of you"
    ("يَسْتَنۢبِطُ", "نبط"): "draw a conclusion",  # not "draw correct conclusion it"
    ("أَعِيبَ", "عيب"): "cause a defect in",  # not "i cause defect it"
    ("كَساد", "كسد"): "a decline",  # not "a decline it"
    ("اصْطَنَعْ", "صنع"): "i have chosen you",  # not "i chosen you"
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
    ("اسْتَخَفَّ", "خفف"): "you find light",  # not "which you find light"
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
    ("مُلاقِي", "لقي"): "one who will meet",  # not "meet you"
    ("مُلاق", "لقي"): "one who will meet",  # not "meet"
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
    ("رادِّي", "ردد"): "one who hands over",  # not "would hand over"
    ("باق", "بقي"): "remaining",  # not "be remaining"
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
    ("صال", "صلي"): "one who will burn",  # not "to burn"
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
    ("كِتابِي", "كتب"): "a letter",  # not "with my letter"
    ("سُود", "سود"): "black",  # not "and intensely black"
    ("قَمْطَرِير", "قمطر"): "distressful",  # not "and distressful"
    ("مَرْضِيَّة", "رضو"): "pleasing",  # not "and pleasing"
    ("عُسْرَى", "عسر"): "difficulty",  # not "towards difficulty"
    ("هَنِيئ", "هنأ"): "pleasant, wholesome",  # not "satisfaction"
    ("مَرِيئ", "مرأ"): "wholesome, easy",  # not "ease"
    ("كُفْران", "كفر"): "rejection, ingratitude",  # not "rejected"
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
        return chosen

    def report(self) -> None:
        assert not self._left, f"no such words: {list(self._left)}"
        print(f"meanings that stand for less than one place in {FEW}: {len(self.rare)}")
        for share, n, shown, chosen, glosses in sorted(self.rare, key=lambda r: r[0]):
            print(f"  {shown} {n} places, {share:.0%}: {chosen} | "
                  + ", ".join(f"{g} {k}" for g, k in glosses.most_common(12)))
