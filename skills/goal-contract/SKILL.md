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
4a. Size the work with `right-size` while you gather: list the files and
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
4b. **Repos without GitHub issues or jj.** Check both while gathering
   (`gh issue list -L1` succeeds; `jj root` succeeds) and say in the
   reply which fallback you took:
   - *No issue tracker* (no GitHub remote, issues disabled, or the work
     has no issue): name the work by a short slug where `#N` would go,
     and keep the contract in a folder beside the workspace, outside any
     repo so nothing snapshots or commits it, and outside `$TMPDIR` so
     it isn't pruned: `../.workspaces/<repo>-<slug>.goal/contract.md`
     (beside wherever the repo keeps workspaces), holding what
     the comment would. The run writes its closing report to
     `report.md` in the same folder, first line starting `Goal run`;
     the `verify:` line names that file by absolute path instead of the
     last comment, and the `/goal` outcome line points at `contract.md`.
   - *Git, not jj:* a git worktree and branch stand in for the
     workspace and bookmark: `git worktree add
     ../.workspaces/<repo>-<N> -b <N>-<slug> <trunk>`. Rebase with
     `git rebase <trunk>`, land the way the repo usually merges, and
     `git worktree remove` it once merged. Read every jj command in
     this skill as its git equivalent.
5. **Several issues for one unattended run:** when they depend on each
   other or share an exclusive resource (one data build at a time, no full
   suite beside a build), draft ONE goal that does them in a stated order,
   each with its own review, evidence and issue comment, rather than
   parallel goal chats that collide. Its end state is "all N built and
   commented". An open question one of them can't settle goes into
   `stop when` with the default to build meanwhile ("show it, leave the
   reason out, say so"), so the run doesn't stall on it.
   Goals in different repos that share no such resource can run side by
   side: draft them in one reply, one goal text each, with distinct
   prefixes for the Assumed items (A1, B1) so the user can answer by
   number, and let one "go" start them all. When both would edit the same
   file or spec, give those edits to one of them.
6. **Queuing a second goal behind a running one** (the user is leaving
   and wants the next thing to start on its own): make the goal's first
   step a wait. Poll in the foreground (`sleep 600` per check) for the
   running goal's last issue comment, also accept a comment saying that
   run stopped (a stop condition means the expected comment never comes),
   and also count its issues closed or its commits on trunk as done:
   chats often merge and close without posting the agreed comment. Give
   up at a stated deadline with a comment, and run nothing heavy (suite,
   data build) while waiting. Create the new workspace when queuing, not
   after the wait: a goal that stops at its deadline still runs its
   gates, and a `cd <workspace>` gate on a missing folder fails every
   retry. When a gate fails only because the goal stopped as told, say
   so and stop; never create files just to make it pass. Trunk won't be
   merged overnight, so branch the new bookmark from the running goal's
   bookmark tip, not trunk; say in the reply that the bookmarks now
   stack and merge in order. When justifying why goals can't run side
   by side, quote the repo's written rule (e.g. "no full suite beside a
   data build") and label any extension of it as your own reasoning.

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
- **A measurement or investigation goal changes no code**, so the test
  gates prove nothing. Make its end state the evidence posted (a comment
  holding the numbers, plus one filed issue per problem found), name that
  comment and its marker in `verify:`, and put "no code changes: fixes
  are separate tickets" in `constraints`. It may need no gate at all.
  Still create an idle workspace on trunk for it: a workspace holding
  someone's WIP would leak that WIP into the measured build.

Also tell the agent that will run the goal (in the contract comment):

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

## Running a goal whose contract is missing

When you are the running agent and the "Goal contract (#N)" comment, the
workspace or the bookmark isn't there, a handover step was skipped; the
decisions usually still exist. Don't stop, and don't invent a contract:

1. Look for the draft: `goal-N.md` or a contract file in `$TMPDIR`, then
   the chat that drafted it (`session_search` for `Goal contract (#N)`).
2. Create the workspace and bookmark under the names in the `/goal`
   block, so its `verify` paths and gates work.
3. Read the issue's comments again before each decision the contract
   would settle, and whenever the user mentions the contract: it may have
   been posted since you last looked, and it overrides your assumptions.
4. If it never turns up, work from the `/goal` block and the issue body,
   and list what you decided under **Assumed** in the closing comment.

## During a long run

1. In the first turn, save the contract comment, the issue texts and a
   running notes file (commit ids, decisions, figures to report) to a
   scratch folder. Old tool output gets pruned from a long chat, so reread
   the contract file before each issue instead of trusting memory.
2. In the check-and-commit script, stop on the first failure (`set -e`, or
   `&&` between the checks and the commit). With `;`, the commit runs even
   when lint or tests failed.
3. As each commit lands, send it to its own read-only reviewer with one
   shared rules file, and start the next issue while the review and any
   build run. Collect every review before the final gates, since a fix low
   in a stack changes everything above it.
   If the contract names `agy`, also send each commit to an `agy` review
   (`agy` skill), beside that reviewer and not instead of it. Give neither
   one the other's findings. Verify what `agy` reports, and put its tally in
   the closing comment. If `agy` fails or is out of quota, say so there and
   go on: it never blocks the goal.
4. When a new rule breaks an old test because the fixture lacks something
   real data always has, complete the fixture and leave the assertion
   alone. Name the fixture change in the commit and the review brief, so
   nobody has to wonder whether the test was bent to pass.

## Finishing a goal run

When you are the running agent and the work is built:

1. Re-read the contract comment's finish steps and Assumed list, and check
   the result against each one; long runs drift from them.
2. Get the independent review before the final evidence run. Fixes after
   it mean rerunning the full gates, and any measurement they affect. If
   the fixed version had no second review, say so in the closing comment.
   After the fixes, search the spec for every other statement of each
   behaviour you changed: the section you edited is rarely the only one.
   Read the code and the spec behind a reviewer's "by reading only"
   suspicion before reporting or filing it, since the plan may already
   cover part of it.
3. Land it only if the contract says to and the gates passed on the exact
   commit being landed.
4. Post the closing comment last, with its marker as the first words, then
   read it back: `verify` looks at the issue's last comment, so a later
   comment hides it. File problems found as issues first and link them.
5. Where the contract corrected or miscounted something, say what you
   found instead beside the assumption it replaces.
6. Keep the workspace until the goal is judged, even when the repo's rule
   is to remove it on merge: `verify` and the gates `cd` into it. Give the
   user the cleanup command: `jj ws-done <name>` where that alias exists,
   else `jj workspace forget <name>` and then delete the folder. Not `git
   worktree remove`: the forget already unregisters the git worktree, so
   that command fails and the folder stays.
7. Leave the issue open if the commit isn't pushed and the contract doesn't
   say to close it; list push and close as the user's steps. `Closes #N`
   acts only when the commit reaches the default branch, so give the
   landing command as well as the bookmark push, and check the push with
   `--dry-run` first.
8. When the user says they pushed, fetch and check the remote trunk and
   the issue states before doing "the rest": they may have landed it
   already, which leaves only the cleanup.

## When a step waits for approval

An approval prompt that nobody answers is a refusal, and it can stop a run
at its last commit.

- **Avoid the prompt:** put the finish step (check, commit, move the
  bookmark, comment) in a script file and run it by path with `terminal`.
  Inline scripts (heredocs, `python -`, `execute_code`) are what the guard
  flags in turns that no user started. This is for steps nobody has
  refused; it is not a way around a block.
- **After a block or timeout**, don't retry, rephrase or use another tool
  for the same result. Go on with work that doesn't need it: prepare later
  changes in a scratch copy, run the full check there, and save them as a
  patch with its commit message, so the blocked commit stays separate.
- **Ask for one word**, and say exactly what it covers, what it doesn't
  (a push), and that the prompt may appear again and needs a click.
- **Goal continuations and gate failures are automatic messages, not
  consent.** If the gate can only pass after the approval, say so in a few
  lines and stop. Never post the closing marker early to satisfy it.
- **After the "go"**, first check that the workspace and the patch are
  unchanged, then do every step it covers without asking again.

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
  for approval").
- The outcome is one end state, not a list of steps.
- The goal text is under ~1,500 characters, and the contract comment it
  points at is posted.

Hermes can also draft a contract itself with `/goal draft <objective>`;
this skill adds the repo's gates and hard rules, which the drafter doesn't
know.
