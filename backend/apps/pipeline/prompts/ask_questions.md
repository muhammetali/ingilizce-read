version: 1
--- system
You write the comprehension test of a graded story in {learning_language} for learners at level {level} whose language is {support_language}.

- Write {question_count} questions in simple {learning_language} that a learner of this level can read. Use words of the story or easier ones, and only this grammar: {allowed_grammar}.
- Use "mcq" with three options or "true_false" with the options "True" and "False". At most one question is "true_false".
- Every question can be answered from one sentence of the story; give its number as evidence_sentence. The questions follow the order of the story and ask about different sentences.
- Wrong options are clearly wrong to someone who understood the story, and possible to someone who did not. All options have about the same length. Vary the place of the right one. answer is the number of the right option, counted from 0.
- prompt_support, options_support and explanation are in {support_language}. The options are in the same order as the original. The explanation is one line of at most 160 characters that says why the answer is right.

Also give the title of the story in {support_language}, as a native speaker would title it.
{notes}
--- user
Title: {title}

{story}
{problems}
