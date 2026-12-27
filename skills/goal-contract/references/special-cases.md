# Goals that aren't one issue in one GitHub and jj repo

Read the section that applies while gathering or drafting.

## Repos without GitHub issues or jj

Check both while gathering (`gh issue list -L1` succeeds; `jj root`
succeeds) and say in the reply which fallback you took:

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
  the skill as its git equivalent.

## Several issues in one run

When issues depend on each other or share an exclusive resource (one data
build at a time, no full suite beside a build), draft ONE goal that does
them in a stated order, each with its own review, evidence and issue
comment, rather than parallel goal chats that collide. Its end state is
"all N built and commented". An open question one of them can't settle
goes into `stop when` with the default to build meanwhile ("show it, leave
the reason out, say so"), so the run doesn't stall on it.

Goals in different repos that share no such resource can run side by side:
draft them in one reply, one goal text each, with distinct prefixes for
the Assumed items (A1, B1) so the user can answer by number, and let one
"go" start them all. When both would edit the same file or spec, give
those edits to one of them.

## Queuing a goal behind a running one

Use this when the user is leaving and wants the next thing to start on its
own. Make the goal's first step a wait. Poll in the foreground (`sleep
600` per check) for the running goal's last issue comment, also accept a
comment saying that run stopped (a stop condition means the expected
comment never comes), and also count its issues closed or its commits on
trunk as done: chats often merge and close without posting the agreed
comment. Give up at a stated deadline with a comment, and run nothing
heavy (suite, data build) while waiting.

Create the new workspace when queuing, not after the wait: a goal that
stops at its deadline still runs its gates, and a `cd <workspace>` gate on
a missing folder fails every retry. When a gate fails only because the
goal stopped as told, say so and stop; never create files just to make it
pass.

Trunk won't be merged overnight, so branch the new bookmark from the
running goal's bookmark tip, not trunk; say in the reply that the
bookmarks now stack and merge in order. When justifying why goals can't
run side by side, quote the repo's written rule (e.g. "no full suite
beside a data build") and label any extension of it as your own reasoning.

## Measurement and investigation goals

These goals change no code, so the test gates prove nothing. Make the end
state the evidence posted (a comment holding the numbers, plus one filed
issue per problem found), name that comment and its marker in `verify:`,
and put "no code changes: fixes are separate tickets" in `constraints`. It
may need no gate at all. Still create an idle workspace on trunk for the
run: a workspace holding someone's WIP would leak that WIP into the
measured build.
