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

When the issues are fixes to wrong output, measure each one's effect
read-only on existing data before drafting (rows affected, before and
after), and check the neighbouring code for the same defect. The counts
set the order and give the user's questions real numbers, and a sibling
defect found now joins the run instead of needing another. Keep a rename
or refactor of the same code out of the run: it must change nothing,
which can't be shown while the fixes change the output.

When one issue is a wide change that needs the user's judgement and the
others are small, give the run two stacked bookmarks: the wide change
first, the small fixes on top. The user can then merge the first without
the rest. Leave issues that build on the wide change's result for the next
run, and offer "part 1 only" as an answer to the plan.

When an earlier run in the same repo went well, start from its contract
comment, goal text and gate lines, and change only what differs: the hard
rules, the check scripts and the finish steps were already proven there.
Measure the gates again in the new workspace. Order the tickets so that one
that changes shared text or helpers comes before those that build on it, and
post a one-line pointer to the contract on each other ticket in the run, so a
reader of that ticket finds its decisions.

When that earlier run is finished but not on trunk yet, wait for it to land
and branch from trunk, rather than stacking on its bookmark: its review can
still change the code. Fetch and compare the bookmark with trunk before
drafting. Stack only when the user is leaving and nobody will merge (see
"Queuing a goal" below).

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

## Simulation goals, and goals that read another repo's data

A simulation can always produce a winner, so the contract must make it earn
trust first:

- Check the data while drafting: which tables exist, how many usable cases each
  holds, and whether the source repo allows agents to read it. Put the counts and
  the exact read command in the contract, and tell the user about thin data.
- Split what the model holds into the facts the options act on (what was
  available, how attempts turn out) and the behaviour the options would
  replace. Require it to reproduce the facts only, on cases it was not fitted
  on. Copying how people chose is slow, often fails, and says little about a
  rule that chooses for them. If you think the behaviour is needed, ask the
  user while drafting.
- List the mechanisms that drive the real outcome, and have the run mark each
  one modelled, measured and left out, guessed, or unknown. An option can't be
  judged by a model that guesses the mechanism the option works through, even
  when the overall totals match. Look for data to measure it while drafting.
- Write the tolerances down before any option is compared. Say what happens
  on a miss: after a few versions, report it and finish, not tune forever.
- Name the baseline (the product's real default, copied from its code), an
  upper limit (perfect knowledge), and the conditions that should break the
  favourite.
- Ask for the gain of each part both alone and added last, so a new feature
  doesn't get the credit for a plain filter: parts overlap, and the one added
  first takes the gain. Ask for near-ties to be called ties.
- Ask for an independent review of the code and the numbers before the run
  reports gains or advice to the user. Tell the reviewer to attack the
  baseline first: a fault that handicaps it looks like success, so the run
  won't go looking for it. Fixes that go beyond the reviewer's patch need a
  rerun of every script and a second review.
- Have each new measure tested on one case that must score well and one that
  must score badly, before a conclusion rests on it.
- Have the simulation import the same module the product would run, so the
  tested rule is the shipped rule. Require a seed.
- When the user's stated measure and the reason behind it can disagree (even
  spread against fights won), report both. Rank by what a success is worth,
  not only by how many there are: a plain count favours many small ones.
- Leave the product unchanged in this run: the user picks from the results.

For data from another repo, make that repo read-only in `constraints`, naming the
few commands allowed there, and take one snapshot. When the data is private,
commit the ignore rule for its folder before the run starts, because jj records
every file it finds, and say what may appear in commits, comments, and chat. An
ignore rule for version control doesn't hide files from type checkers, linters,
or test runners. Give an old script copied there for reference an extra `.txt`
ending, or it can fail the gates, and copy such files in before running them. When
the needed code is only on a prototype branch, branch the workspace from there
and forbid pushing to that branch.

## Measurement and investigation goals

These goals change no code, so the test gates prove nothing. Make the end
state the evidence posted (a comment holding the numbers, plus one filed
issue per problem found), name that comment and its marker in `verify:`,
and put "no code changes: fixes are separate tickets" in `constraints`. It
may need no gate at all. Still create an idle workspace on trunk for the
run: a workspace holding someone's WIP would leak that WIP into the
measured build.
