# Explore, and how work leaves it

Exploring means asking data or an idea a question: "does X go with Y?", "what
would this look like?". Speed matters more than quality here. The danger is
that nobody notices when an experiment becomes something people rely on.

## While exploring

- No spec, tests, linters, or review. Keep the code in the repo's folder for
  research or prototypes, and import none of it from product code.
- The repo's rules on keys, private data, and outside services still apply.
- Publish nothing, and feed no result into another figure.
- Call each result an idea, not a finding. With enough questions, some
  patterns appear by chance, so say how many you tried, and name the simplest
  other explanation.
- Write down what would show that the idea is wrong. That is the first test if
  the user wants to keep it.

## When it leaves

It leaves as soon as one of these is about to happen: someone other than the
user will see it, other code will read it, or a decision will rest on it. Say
so in one line before you go on:

> **Leaving Explore:** this is about to go on the page. First I need the
> expected answers for about five real cases. OK?

## What leaving takes

1. **The purpose, in one sentence:** which question does it answer, for whom?
2. **Expected answers before code.** Pick about five real cases, odd ones
   included, and show them to the user with the raw facts and without your
   result. The user says what each answer should be. These become tests. If
   the repo may not hold real data, rebuild them as made-up cases.
3. **A blind recount.** An agent that has seen neither the code nor its tests
   counts it from the agreed rule and the raw data. Explain every difference.
   Compare with an outside source too, where one exists.
4. **For a score with no right answer:** write down what it should predict,
   test that on data it wasn't built from, and compare it with something
   simple. If the simple one does as well, drop the score.
5. **The code quality gates:** formatter, linter, type checker, and tests, run
   by one command and in CI. Freeze the existing violations in a baseline that
   may only shrink, instead of fixing them all first.

Then size the remaining work as usual. Rewriting is often cheaper than
cleaning up, because the expected answers now say what the code must do.

If the user wants to show it earlier, label it "experimental" where the reader
sees the figure, and file an issue for the steps that are missing.
