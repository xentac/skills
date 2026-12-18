---
name: right-size
description: >-
  Match the process to the size of the ask. Use at the start of any request
  to build, fix, change or plan code, when the user pivots to a new topic
  mid-chat, when a message starts with "aside:" or "idea:", and when the
  user is about to leave work running ("going to bed", "keep working",
  "overnight", "while I'm away"). Nudges
  toward a lighter or heavier workflow when the ask and the process don't
  match, captures asides as issues, and keeps work traceable in jj/git.
---

# Right-size

Lets agents run with little supervision without producing careless work,
even when the right workflow isn't obvious. Your job: size the ask, say
so in one line when the user's chosen process is too heavy or too light,
then follow whichever they pick. A nudge, never a gate.

## 1. Size the ask

Look at what the change touches before sizing it (files, callers, tests,
open issues on the same area: `gh issue list --search "<keywords>"`).

- **Tiny**: one value, label, copy or toggle; reversible; existing tests
  cover it. → Do it. Commit on trunk with `(#N)`. No questions.
- **Small**: one module, clear behaviour, a test can pin it. → Test first,
  build, run the gates, one independent review subagent, then land. List
  any **Assumed** decisions (section 3).
- **Medium**: several modules or one subsystem; the outcome is clear but
  needs many steps. → A `/goal` run with gates: draft it with the
  `goal-contract` skill. Decide-and-log, review at the end.
- **Large**: cross-cutting, a data model, a public interface,
  multi-session. → `grill-with-docs` in one session, then `to-spec`,
  `to-tickets`, `implement-spec`.
- **Foggy**: you can't see the way from here to done. → `wayfinder`.
- **Broken**: a bug that resists a first look. → `diagnosing-bugs`.

The workflow skills named here (`grill-with-docs`, `to-spec`, `wayfinder`
and the rest) are Matt Pocock's engineering skills; use them where
installed.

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
`goal-contract` skill yourself and end the reply with the ready `/goal` block
and its gate lines, so all they do is paste. A plain chat turn stops when the
reply ends; a `/goal` keeps going until the gates pass, which is what "work
while I sleep" needs.

## 3. Decide and log, don't ask everything

When a question has an answer you would recommend with confidence, take it,
and record it as **Assumed** in the issue or the final report:

```markdown
**Assumed** (say if any is wrong):
- A1: timeouts count as failures, as the existing retry code does.
- A2: kept the old column for one release, then remove it in #NNN.
```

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
