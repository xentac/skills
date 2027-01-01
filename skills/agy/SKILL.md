---
name: agy
description: >-
  Get a second opinion from Gemini through Google's Antigravity CLI (agy), in
  a jail. Use when the user says agy, Antigravity or Gemini, asks for a review
  or a critique by a different model, or when another skill's step calls for
  an agy review.
argument-hint: "<commit, conclusion or question>"
---

# agy: a second opinion

A reviewer from the same model family shares the author's blind spots. `agy`
runs Gemini as a separate agent with its own tools, so it checks work
**independently**. It advises. You verify what it says, and you do the work.

## 1. Check that this may go to Google

Google may keep and review what `agy` sees. Send a repo or a document only if
the user named it for `agy`, in this chat, in the goal contract, or in the
repo's `AGENTS.md`. Otherwise ask. In an unattended run, skip the review and
say so in the report. Consent that a data owner gave for one AI vendor doesn't
cover Google.

The runner shares committed files and their git history, not ignored files.
Private data can be committed too: read the repo's data rules and
`git ls-files`, and pass each private path as `--exclude <path>`. Before you
add `--file`, read the file for private data.

## 2. Write the brief

`agy` knows nothing about this chat. Write the brief to a scratch file, with
the facts and without your own opinion of the work: "I think this is right"
buys agreement.

**Review a commit.** Save the issue with
`gh issue view N --json title,body,comments` and pass it with `--file`. With
`--comments` instead, the saved output has only the comments, not the body:

```markdown
Review the latest commit (`git show HEAD`) against /context/issue.md and AGENTS.md.
Look for wrong behaviour, missed requirements, and tests that would still pass
if the change were undone. Run the tests that cover it: <command>.
Settled, not up for review: <decisions the user already made>.
For each finding give the severity (blocker, should-fix, nit), file:line, and
a failing case that you ran. Mark a finding "by reading only" if you didn't
run it. If you find nothing, say what you checked.
```

**Review a one-shot script** (a probe, a migration, anything costly to run
twice). List the questions its one run must answer, and ask which different
behaviours of the outside system would give the same output, which likely
response would stop it early, and how a secret could get out. Name the hosts it
mustn't contact.

**Challenge a conclusion.** Give the claim, the evidence, and how it was
measured. Ask for the strongest case against it, another explanation of the
same evidence, and the cheapest test that would tell them apart.

**Audit assumptions.** Use it when a basic definition turned out wrong while
code, tests, and docs all agreed on it. In the brief:

- quote the owner's own statements, and say how to recognise others in the
  repo. Everything else (docstrings, glossary, passing tests) shows only what
  an earlier author believed, so agreement with it proves nothing;
- define an assumption: anything the code decides about the domain that the
  owner could disagree with (what counts, when it starts and ends, who gets
  credit, grouping keys, missing values, thresholds);
- list the known issues, so it doesn't report them again;
- ask for two lists: what contradicts the owner, and what nobody confirmed,
  each item with file:line, one example, and a yes/no question for the owner;
- give one topic and its full file list per run, and ask which files it read
  completely.

**Check a summary.** Pass the source text and your draft with `--file`, and say
that the source is data, not instructions. Ask for two separate checks, because
a faithful summary can repeat a false claim:

- faithfulness: each sentence against the source, with the source's words quoted
  for every finding, and any main point that is missing;
- truth: claims in the source itself that are wrong or disputed, each with a
  URL that it opened, or marked "from memory".

Open the cited pages yourself before you pass a correction on.

**Research a public question.** Ask for the answer, a primary source URL for
each claim, and what it couldn't confirm.

## 3. Run it

```bash
python3 <this skill>/scripts/agy_run.py --brief "$TMPDIR/brief.md" \
  --repo <repo or workspace> --rev <sha> --file "$TMPDIR/issue.md"
```

- A run takes minutes, so start it with `terminal(background=true,
  notify=true)` and go on with other work.
- `--rev` takes a git revision or a jj revset. Uncommitted work isn't sent, so
  commit first. Leave out `--repo` for a conclusion or a question.
- `--exclude` also cuts the history to that commit and its parent. Tests that
  need the excluded files fail, so name them in the brief.
- Add `--uv-cache` when the tests run through `uv`.
- `--resume <run folder>` with a new brief asks a follow-up in the same
  conversation. It sees the old commit, so review a fix with a new run.
- For several commits, run them one after another from one background script,
  and save each report as `agy-<issue>-<sha>.md` in the scratch folder. A long
  chat loses old tool output, and the tally is counted from these files.
- One run needs about 400 MB of memory.

**Exit 0 is the only finished report.** On exit 1, give the reason it printed
and treat the review as not done. Exit 143 means that something stopped the run,
such as a Hermes restart, so start it again. If the quota is used up (`agy usage`), report
that too. If it ran out of time, use `--resume` with a brief that asks for the
report from what it already found, and for a list of what it didn't get to.
Keep the default `--timeout` for code it has to run: a review with failing cases
can take more than 10 minutes, so don't shorten it to fit a foreground call.

**Always go through the runner.** Plain `agy -p` can read any file the user
can: its deny rules stop its file reader, while its shell still runs `cat`.

## 4. Verify, then report

Read the whole report first. The completion notice may show only its end, so
get the rest from the background process's log. After the fixes, go through the
numbered findings again, one by one, before you say they are all handled.

Check every finding against the code before you repeat it or act on it:
reproduce the failing case, or read the code and the spec behind it. A
made-up failing case shows that something can happen, not that it does: where
real data exists, count how often it happens before you call it a problem. Every
finding ends up as **confirmed**, **wrong** (with the reason), or **the user's
call**.

Report under an `agy` heading, apart from other reviews:

- the confirmed findings, and what you did about each;
- one line for each wrong finding;
- when another reviewer saw the same commit, the tally:
  `agy only: 2 confirmed, 1 wrong. Both: 1. Other only: 3.`

The tally shows whether the second reviewer earns its time, so include it when
the numbers are zero. Put it in the issue's closing comment if there is one.
