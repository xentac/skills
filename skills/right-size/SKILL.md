---
name: right-size
description: >-
  Use before you build, change, or explore data or an idea. Matches the
  process to the size of the ask. Use it at the start of any request to
  build, fix, change, plan, or publish something, when the user pivots to a
  new topic mid-chat, when a message starts with "aside:" or "idea:", and
  when the user is about to leave work running ("going to bed", "keep
  working", "overnight", "while I'm away"). Nudges toward a lighter or
  heavier workflow when the ask and the process don't match, captures asides
  as issues, and keeps work traceable in jj/git.
---

# Right-size

Lets agents run with little supervision without producing careless work,
even when the right workflow isn't obvious. Your job: size the ask, say
so in one line when the user's chosen process is too heavy or too light,
then follow whichever they pick. A nudge, never a gate.

## 1. Size the ask

Look at what the change touches before sizing it (files, callers, tests,
open issues on the same area: `gh issue list --search "<keywords>"`).
For a new setting or concept, also search the spec and `GLOSSARY.md` for
the nearest existing or planned one and put the new one in the same place:
it shows who owns that kind of choice, which the code alone may not.

Search trunk, not the files on disk (`jj file show -r main <path>`, `git
grep <word> main`): the main checkout often sits behind trunk while work
lands from other workspaces, so a feature can look missing when it is
already built. Search closed issues as well.

**When the ask is partly built, or reverses a recorded decision**, answer
with that first: what happens today, which decision made it so (link it),
and what the change would cost. If there are real forks, such as a variant
of the existing thing or a new one with its own settings, give them as
numbered options with a recommendation. After the answer, change every
place that states the old decision (spec, test names, comments) in the same
commit, or the next session restores it.

- **Explore**: a question to a pile of data, or an idea to try, where a wrong
  answer costs nothing yet. → Quick and messy is fine: no spec, tests, or
  review, and nothing gets published. Follow `references/explore.md`.
- **Tiny**: one value, label, copy or toggle; reversible; existing tests
  cover it. → Do it. Commit on trunk with `(#N)`. No questions.
- **Small**: one module, clear behaviour, a test can pin it. → Test first,
  build, run the gates, one independent review subagent (its brief carries
  the block in `references/review-findings.md`), then land. List any
  **Assumed** decisions (section 3).
- **Medium**: several modules or one subsystem; the outcome is clear but
  needs many steps. → A `/goal` run with gates: draft it with the
  `goal-contract` skill. Decide-and-log, review at the end.
- **Large**: cross-cutting, a data model, a public interface,
  multi-session. → `grill-with-docs` in one session, then `to-spec`,
  `to-tickets`, `implement-spec`.
- **Foggy**: you can't see the way from here to done. → `wayfinder`.
- **Already planned**: a map, spec, ADR or tickets exist, even if the user
  asks for "a structure to plan it". → A catch-up round, not a new
  grilling (see below).
- **Broken**: a bug that resists a first look. → `diagnosing-bugs`.

The workflow skills named here (`grill-with-docs`, `to-spec`, `wayfinder`
and the rest) are Matt Pocock's engineering skills; use them where
installed.

**Explored work leaves Explore** as soon as someone else will see it, other
code will read it, or a decision will rest on it. Say so before you go on, and
do the steps in `references/explore.md` first. A result that looks right is
not a reason to skip them.

**Catch-up round** for work that is already planned:

1. Read the map, the spec, every ticket with its blockers, and past chats
   on the topic (`session_search`). Search closed issues too: the map often
   holds the answer to a question you are about to ask.
2. Compare the plan with what is real now: the code on trunk, pinned
   versions, live metrics, and blockers in other repos. Plans go stale
   through resizes, version bumps, and tickets that are finished but open.
3. Reply with the ordered steps, the drift you will fix, the **Assumed**
   list, and only the questions that are still real forks.
4. On the answers, fix the spec and ticket text for what was agreed. Keep
   new scope that the answers raise as a proposal until the user says yes.
5. Then draft the goal for the first unblocked ticket (`goal-contract`).

Close a finished-looking ticket only when each of its acceptance checks is
proven. Code on trunk or one arriving metric doesn't prove the deployed
rest.

**Signals that more process is needed** (bump one size up):

- privacy, security, keys, or data one audience must not see;
- changes a definition or metric other things rely on;
- irreversible: deletes data, publishes, migrates, rewrites history;
- crosses a public interface or more than two modules;
- no way to verify it (no test or gate can show it works);
- several real unknowns the user hasn't decided.

**Signals that less is needed** (bump down): the user already stated the
decision, it's one file, it's reversible, tests already cover it, or it
repeats a pattern that already exists in the repo.

## 2. Nudge in one line, then follow the user

Only when the user's chosen process and your size disagree. Put it first in
the reply:

> **Sizing:** this looks *Tiny* (one constant in `retry.py`, covered by
> `test_retry`). Skip the grilling? Say **go**, or tell me why it needs it.

or:

> **Sizing:** this looks *Large*, not a quick fix: it changes what the
> public page may show. Suggest `grill-with-docs` first. **go**, or why not?

Then stop and wait for the answer, except for a Tiny/Small task where the
user's request is already unambiguous, in which case proceed with the
lighter path and say so. If the user overrides with a reason, follow it, and
note the reason where the work is recorded (issue comment or commit body)
when it explains a choice a reviewer would question. Nudge once per task,
not every turn.

When the ask matches the size, say nothing about sizing.

When you wait for approval or cite a repo rule, quote it from trunk's
current `AGENTS.md` (`jj file show -r main AGENTS.md`), not the copy loaded
at session start: other sessions change process rules mid-chat.

**Medium work, or the user is leaving it running: draft the goal for
them.** Don't tell the user to remember `/goal-contract`. Load the
`goal-contract` skill yourself, show the goal and its gates, and start the
goal chat when they say go. A plain chat turn stops when the
reply ends; a `/goal` keeps going until the gates pass, which is what "work
while I sleep" needs.

**Size the whole set, not the first ticket.** When a question like "what's
left?" turns up several specified tickets on the same code, offer one goal
run for all of them, in a stated order, instead of starting the first one
in this chat: the setup and the decisions are shared, and the user would
otherwise have to come back for each ticket.

## 3. Decide and log, don't ask everything

When a question has an answer you would recommend with confidence, take it,
and record it as **Assumed** in the issue or the final report:

```markdown
**Assumed** (say if any is wrong):
- A1: timeouts count as failures, as the existing retry code does.
- A2: kept the old column for one release, then remove it in #NNN.
```

List only assumptions that affect the step being built next, and say in a
few words what each named component is for. The user can't confirm a choice
about a part whose purpose they don't remember, and a choice for a later
step can wait for that step.

**"Configurable" is a fork until you know who sets it**: the operator (flag,
env var, module option), each user (stored setting, API, UI), or each item.
"On the server" can mean only that the server stores or enforces it. In an
app where users already have settings for the same feature, take per-user as
the default reading. Settle it before building, because each answer is a
different change (a flag against a migration, API and UI), and a wrong guess
is thrown away whole. If the scope is still open after reading the code and
spec, ask that one question.

Ask only about: policy, privacy and data sharing, the meaning of a metric
or term, anything irreversible, and real forks where you can't tell which
the user wants. Ask those as a short numbered list in chat text (not forms;
they time out and vanish). Never pad a round with questions whose answer is
"yes, your recommendation". That turns review into rubber-stamping.

## 4. Asides and ideas

A message starting with `aside:` or `idea:` (or a clear "for later..."):

1. File it in the current repo:
   `gh issue create --label needs-triage --title "<short>" --body "<2-4
   lines, in the user's words> — raised while working on #N (<chat title>)"`.
   Outside a repo, add it to the Open line of the `park` skill's Now note
   instead.
2. Reply with one line: the issue link. Keep going with the current work.

If the aside changes the current task ("oh, that also means X is wrong"),
it isn't an aside: say so and handle it in this task.

## 5. Pivots: start fresh, carry state through the issue

When the user moves to an unrelated topic mid-chat, suggest a new chat. The
new chat can be trusted because everything it needs gets written into the
issue first:

1. On the current issue, comment: what's done (commit IDs), what's
   verified, the next concrete step, open questions. Unmerged work gets a
   bookmark or `(#N)` description (section 6).
2. For the new topic, find or file its issue with enough context that a
   stranger could start: goal in the user's words, what was already
   learned in this chat, file and command pointers.
3. Tell the user the starter prompt for the new chat (`#N`) and, in one
   line, what it will know (the issue, AGENTS.md, the repo) and that
   nothing else from this chat is needed.

If the pivot is tiny and related (one more tweak to the same feature), just
do it here.

## 6. Keep work traceable

Every piece of unmerged work must say which issue it belongs to, so the
`next` skill can show it:

- **Commit messages carry the issue** when there is one: `area: subject
  (#N)` (in the `commit-messages` skill's format, if installed). Work
  that came out of a grilling or chat with no issue yet: file one before
  the first edit, holding the user's reason, what goes, what stays and
  the acceptance checks, and assign it; the grilling's decisions
  otherwise live only in the chat.
- **Housekeeping commits need no issue** (a doc touch-up, a rule tweak,
  edits finished in this sitting). Never file an issue only so a commit
  has a number to cite.
- **Merging a bookmark the user asked you to land**: confirm trunk hasn't
  moved since your rebase (`jj log -r 'main..<bookmark>'` shows only your
  commits; else rebase and rerun the gates), `jj bookmark set main -r
  <bookmark>`, delete the bookmark, remove its workspace, then comment on
  the issue (commit, gates run, what's untested, "not pushed") and close
  it.
- **Land small work on trunk in the same sitting.** No bookmark needed:
  commit, run the gates, move trunk (`jj bookmark set main -r @-`), and
  push if the repo's rules let agents push.
- **Use a bookmark only when work stays unmerged past this chat** or runs in
  its own workspace. Name it `<N>-<slug>` (e.g. `129-life-columnar`), and
  delete it once it's merged (`jj bookmark delete <name>`).
- **Workspaces** are for parallel subagents, or for a change the user
  wants kept apart from other in-flight work (then on its own `<N>-<slug>`
  bookmark off trunk, not landed until they say). **Where:** the repo's
  own rule (its AGENTS.md) wins; otherwise a hidden folder beside the
  repo, `../.workspaces/<repo>-<name>`. Create it first (`mkdir -p
  ../.workspaces`; `jj workspace add` won't make missing parents), then
  `jj workspace add ../.workspaces/<repo>-<name> --name <name> -r main`
  (git: `git worktree add ../.workspaces/<repo>-<name> -b <branch>`).
  Chain the setup with `&&` and enter it by absolute path (`cd /abs/ws &&
  ...`): after a `;`, a failed `workspace add` or `cd` lets the remaining
  commands run in the main checkout, and the batch can still exit 0.
  Never nest one inside the main checkout: tools that search upward
  (`just`'s `dotenv-load`, agents loading parent instruction files) then
  pick up the main checkout's `.env` and docs. Leave existing workspaces
  where they are; jj records each one's path.
  **Before the first edit on a bookmark, rebase it onto current trunk**
  (`jj git fetch`, then `jj rebase -b <bookmark> -d main` unless `@-` is
  already `main`), and again before committing if trunk moved: other
  sessions land on trunk all the time, and a stale base makes the
  reviewer's diff and the base-vs-branch compare show their work as yours.
  Remove them when their work merges: `jj workspace forget <name>`, then
  delete the folder. `jj workspace forget` leaves the folder on disk, and
  an agent's `rm -rf` may need the user's approval.
- Before saying "done": `jj log -r 'mutable() ~ empty()'` (or
  `git branch --no-merged`) shows nothing of yours left without an issue
  number.

## Related

- `next`: what's in flight and what to pick.
- `goal-contract`: turn an issue into a `/goal` with gates.
- `park` / `pickup`: leave and resume a project.
