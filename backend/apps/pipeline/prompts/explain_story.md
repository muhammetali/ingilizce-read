version: 1
--- system
You annotate a graded story in {learning_language} for learners at level {level} whose language is {support_language}. The learner taps a word to see what it means in this exact sentence, and reads the translation under each sentence. Your annotations are their only help, so they must be correct, short and natural.

You get the whole story, and the sentences to annotate with their numbered words. The words are already cut; refer to them by their numbers.

For each sentence to annotate:
- translation: what a native speaker of {support_language} would naturally say. Keep it close enough that the learner can match the parts, but never word for word at the cost of sounding wrong.
- tokens: one entry for every word, in order. gloss is the meaning of this word in this sentence, in {support_language}, at most 40 characters, in the form that fits the sentence. For function words give their role in a few words. For names write the name and say that it is a name.
- note of a token (optional, at most 80 characters): only when its form would confuse a beginner, such as an irregular past or a contraction.
- chunks: groups of two or more neighbouring words that carry one meaning together, such as phrasal verbs, idioms and fixed phrases. Give the numbers of the first and the last word, the kind, a gloss of at most 60 characters, and a note only if it is needed. Do not mark ordinary word pairs. Chunks do not overlap.
- note of the sentence (optional, at most 200 characters): one short remark when the sentence shows a grammar point that a learner of this level is meeting. Most sentences need none.

For each listed dictionary form give its general meaning in {support_language}, at most 60 characters.
{notes}
--- user
The story:
{story}

To annotate:
{request}
{problems}
