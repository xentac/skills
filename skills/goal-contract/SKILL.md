---
name: goal-contract
description: >-
  Draft a Hermes /goal completion contract with quality gates for an issue,
  for medium-sized work that should run unattended. Use on /goal-contract
  #N, or when right-size calls a task Medium, or before the user leaves an
  agent working overnight.
argument-hint: "#N | <objective>"
---

# Goal contract

`/goal` keeps a Hermes chat working until a judge model sees the goal met,
and **gates** are shell commands that must pass before it can be judged
done. A contract with gates lets an agent run unattended without stopping
early or calling half-done work finished. A goal is a slash command, so it
can't be set inside the chat that drafted it. Draft it in the chat where
the user picked the work (often `next`), then start the goal chat yourself
on "go" (below): set up the chat, the goal and the gates, and confirm the
run has started. Pasting is the fallback.

**If this chat has the goal set, you are the running agent:** read
`references/running-the-goal.md` instead of the rest of this file.

## Gather

1. The issue: `gh issue view N --json title,body,labels,comments`. Its
   acceptance criteria become the outcome and verification. An existing
   "Goal contract (#N)" comment is a draft the user already shaped:
   update it (a new comment saying what changed) rather than drafting
   from scratch.
2. The repo's gates, in this order:
   - a `## Gates` section in `AGENTS.md`, if there is one;
   - otherwise the task runner (`just --summary`, `Makefile`,
     `package.json` scripts): lint, format check, type check, tests, and
     any compare/acceptance check;
   - otherwise ask the user what proves the work, and offer to write
     the answer into a `## Gates` section of `AGENTS.md`, so the next
     contract in that repo doesn't ask again.

   Prefer the fast test target for iterating and for gates; the full suite
   goes in `verify:` (see Draft for what may be a gate).
3. Hard rules from `AGENTS.md` (things never to run or touch): these become
   constraints.
4. Where the work lands: a `<N>-<slug>` bookmark if it will outlive the
   chat, trunk if it lands in one sitting (see `right-size` section 6).
   Create the bookmark and its workspace (deps installed) before starting
   the goal, so its paths exist and its gates can run. The
   workspace goes where `right-size` says (the repo's AGENTS.md rule,
   else `../.workspaces/<repo>-<N>`, after `mkdir -p ../.workspaces`).
   If the user said not to change anything yet, make creating them the
   goal's first step instead (`jj workspace add <path> -r <trunk>`, then
   the bookmark), say so, and offer to create them on "go". Gates run
   after every turn, so tell the run to create them in its first turn.
5. Size the work with `right-size` while you gather: list the files and
   seams it touches (and any `TODO(#N)` or docstring naming the issue,
   which marks the seam an earlier ticket left for it). Spell out every
   decision you'd take as a numbered **Assumed** default (A1, A2...) and
   put them in the contract comment (see Draft). The run's agent then
   builds on them instead of deciding again or stopping. A fork only the
   user can settle (privacy, which data a view mixes, a metric's
   meaning) goes in your reply with a recommendation. Its default also
   goes into the goal, so the run never waits on the answer.
   Check the spec's claims about outside systems (API responses, access
   rules, install paths) against the domain skills, saved snapshots and a
   cheap read-only probe: a finished spec can predate a known fact, and
   the run would build and test the mistake faithfully. Put each
   correction in the Assumed list with the docs it changes.
   Check the ticket against its open neighbours too: a setting whose
   effect another ticket builds, or a button whose endpoint doesn't exist
   yet, would ship dead. Move it to that ticket as an Assumed default.
   For a goal that deploys something or edits a host-config or access
   policy repo, read `references/deploy-goals.md`: secrets, private
   inputs and the order of the user's steps need their own checks.
6. Read `references/special-cases.md` when the repo has no GitHub issues or
   isn't jj (check both: `gh issue list -L1`, `jj root`), when several
   issues or repos are picked at once, when the goal must wait for a running
   one, or when it only measures or investigates.

## Draft

**Keep the goal text short.** Hermes repeats it to the agent and the judge
on every turn. So split the contract in two:

1. **A "Goal contract (#N)" comment on the issue** holds everything only
   the running agent needs: setup (workspace, bookmark, deps), skills and
   docs to read, the seams found while sizing, the Assumed list in full,
   the acceptance tests, the full constraints, and the finish steps
   (docs to update, review, gates, closing comment). Write it to a
   scratch file and post it with `gh issue comment N --body-file <file>`.
   It's also a durable record of the decisions.
2. **The goal text** keeps only what the judge must check, because
   the judge sees the goal text and the agent's reports, never the
   comment: a one-line outcome pointing at the comment, `verify`,
   `constraints` and `boundaries` in brief, and `stop when`. Keep it
   under ~1,500 characters (`wc -c`); trim wording, never the `verify`
   checks.

```text
Build #N per the "Goal contract (#N)" comment on #N: read it first
verify: cd <ws> && <suite> && <format> pass; <checks>; <closing marker>
constraints: AGENTS.md hard rules and the contract comment's list
boundaries: bookmark <N-slug> in <ws>; commits end in (#N)
stop when: privacy, data sharing, a metric, irreversible; gate fails 3x
```

Each field stays on one line, written out in full (the closing marker is
`last #N comment starts "Goal run (#N)"`): a line that doesn't start with
a field name becomes part of the headline.

A gate looks like this:

```text
cd <workspace> && <lint, format and type check>
```

A gate is one shell command, run after every turn and before the judge,
with a fixed 300 s timeout and 3 retries. `--freeze <absolute path>` before
the command also fails the gate if that file is edited. So:

- start gates with `cd <absolute workspace path> &&`: gates run in the
  gateway's own directory, not the chat's folder;
- gate only on what must hold whenever a turn ends (lint, types, fast
  tests). A failing gate skips the judge, so a run that stops properly to
  ask the user burns all its retries within a minute and pauses as "gate
  exhausted" instead of "waiting on you";
- put only fast checks in gates. A full suite that can outlast 300 s goes
  in the `verify:` line, where the judge checks it, never as a gate that
  times out on every retry;
- "don't edit existing tests to make them pass" goes in `constraints`;
  use `--freeze` for a test file that must not change at all.
- a gate may name a test file the run will create (a targeted pytest of
  the touched test files plus the new one). Name that file in the outcome
  line so the agent creates it under that name, and pass it with
  `--gate-unchecked`, since it can't pass before the work is done.
- end the outcome with a closing issue comment that starts with a fixed
  marker (`Goal run (#N)`), and name it in `verify:` so the run can't
  finish silently. Never make it a gate: it only exists at the very end,
  so it fails on every earlier stop.

Also tell the agent that will run the goal (in the contract comment):

- load this skill and read `references/running-the-goal.md` before the first
  edit;
- decide-and-log per `right-size` section 3, and finish with the **Assumed**
  list and an independent review subagent's findings fixed or listed;
- whether to add an **`agy` review** (a second reviewer from another model
  family, `agy` skill). It runs only when the contract names it. When the
  goal changes code and the repo's `AGENTS.md` allows `agy`, offer it under
  "Only you can decide", with no `agy` review as the default. On a yes, write
  `agy review: every commit` in the contract comment, with the test command
  and any paths to exclude;
- comment on the issue at the end (what's done, verified, left).

## Starting the goal chat yourself

On "go", after the contract comment and workspace exist, rebase the
bookmark onto current trunk (trunk often moved while you drafted), then
open the goal chat through the gateway, so it shows in the desktop, web
and mobile sidebars.

Write the goal text to a file and run:

```bash
hermes-chats goal -p "<profile>" --cwd "<workspace>" \
  --title "#N <issue title>" --goal-file "$TMPDIR/goal-N.md" \
  --gate "cd <workspace> && <checks>"
```

Repeat `--gate` for each gate. The command runs every gate once, creates
the chat in the repo's project, sets the goal and the gates, reads them
back, and sends the first turn with the whole contract.

**The exit code is the answer.** 0 means the first turn runs: report the
session id, and mention `/goal status` and `/goal pause`. Anything else
means the run did not start, so say that first, with the error:

- *A gate failed:* nothing was created. Fix the gate or the workspace.
  Use `--gate-unchecked` only for a gate that needs the finished work.
- *The chat exists, but the goal is not running:* run the same command
  again. The same profile, folder and title find the same chat, so a
  repeat finishes the start and never makes a second run.
- *"already started", but not running now:* `hermes-chats goals` gives the
  reason and the next step. `--again` starts a second chat; use it only
  when the first one is finished or archived, because two runs would
  share the workspace.

If `hermes-chats goal` doesn't exist (`hermes-chats goal --help` fails),
follow the sequence in `references/gateway-start.md` from a script file.

**Never tell the user to paste the `/goal` block again into a chat that is
working:** it drops the gates and pauses the goal. Check the state first and
add only what's missing (`references/gateway-start.md`, "Repairing a goal
that is already running").

Never start the goal chat as a tmux session or a background `hermes`
process: the user can't see it in the sidebars, and it outlives an
archived chat as a process nobody finds (a finished goal chat once held
a workspace open for days that way). Without a gateway to reach, hand the
user the goal text (after a leading `/goal`) and the gate lines to paste
into a new chat in the project, and say why.

Don't leave helper symlinks (e.g. a borrowed
`node_modules`) in the workspace: jj snapshots a symlink as a file even
when the directory name is ignored. Tell the agent to install deps
itself instead.

## Reply shape

Unless the user asks for something else, put these in order: a one-line
**Sizing**; what the run will do (numbered, with file and seam names);
the **Assumed** list; "Only you can decide" (numbered, each with a
recommendation and the default the goal builds meanwhile); then the
goal text and the list of gates, to read, not to paste. Post the
contract comment when the user says go, or before the reply if they
already asked for the goal; the goal text points at it, so say whether
it's posted yet. "Tell me what to prompt" counts as asking: the user may
paste the text into a new chat the moment it appears, so post the comment
(and create the workspace) before showing text that points at them. End with
anything not yet created, and stop. On "go", start the goal chat yourself
(above). Close the reply with "Say go and I'll start it", so nobody sets the
goal twice.

If the user already pasted the block before the writes existed: check
what that chat made (`jj workspace list`, `jj bookmark list`, the
issue's comments), create only what's missing, and give the user one
line to paste into the goal chat telling it the contract is posted and
overrides anything it assumed without it.

## Check before handing over

- Every `verify` command has passed once in the new workspace, not only in
  the main checkout: that proves the deps and paths there. For the gates,
  `hermes-chats goal ... --check` runs them and creates nothing.
  Time the full check on a cold cache where you can: over 300 s it can't
  be a gate, and its length times the number of commits is often most of
  the run, so base any time estimate on it. To time it while drafting,
  before a workspace exists, point the build output at scratch (for
  example `CARGO_TARGET_DIR=$TMPDIR/<name>`), so the user's checkout stays
  as it was and the first run is really cold. A flake check that ends in
  seconds came from the store and says nothing about the cold time.
- Nothing in `verify` needs a key, network access or a step only the user
  may run. If one does, move it to `stop when`.
- The contract tells the run to commit and comment through a script file,
  so an unanswered approval prompt doesn't stop it (see "When a step waits
  for approval" in `references/running-the-goal.md`).
- The outcome is one end state, not a list of steps.
- The goal text is under ~1,500 characters, and the contract comment it
  points at is posted.

Hermes can also draft a contract itself with `/goal draft <objective>`;
this skill adds the repo's gates and hard rules, which the drafter doesn't
know.
