---
name: megamerge
description: >-
  Keep several unreleased branches live in one checkout with a jj megamerge.
  Use before committing in a repo whose `@-` is a merge of topic branches,
  that has `feat/` and `agent/` bookmarks, or whose justfile has `start`,
  `add`, `adopt` and `promote` recipes; when releasing, dropping or adopting
  a branch there; and when setting this workflow up in a repo.
---

# Megamerge

A **megamerge** is one merge commit of `main` and every branch in progress.
The checkout sits on top of it, so all the branches are live together, while
each one still reaches `main` by itself.

```text
@               where edits land
megamerge       merge of main + feat/a + feat/b, no changes of its own
feat/a  feat/b  integrated branches: commits in a line, on main
agent/c         not reviewed: outside the merge
main            released, pushed, never rewritten
```

The merge has a bookmark. It is `megamerge` unless the repo names it
otherwise (`merge_name` in the justfile), such as `beta` where the merge is
what testers get.

## The two prefixes

| Prefix | In the merge | Meaning |
| --- | --- | --- |
| `feat/` | yes | Integrated: live in the main checkout, waiting to be promoted |
| `agent/` | no | Not reviewed, or taken out: kept until someone adopts it |

The prefix is the whole state. `just adopt x` renames `agent/x` to `feat/x`,
and `just drop x` renames it back. Bookmarks with any other name
(`research/...`, `prototype/...`) are outside the workflow.

`just start` picks the prefix from where it runs: `feat/` in the main
checkout, `agent/` in any other jj workspace. So an edit made in the main
checkout is live at once, and work done in a workspace waits for a review.

## Who runs what

| Recipe | Does | Run by |
| --- | --- | --- |
| `just start <topic> "<message>" <paths>` | Moves edits into a new branch | anyone |
| `just add <topic> "<message>" <paths>` | Moves edits into a new commit on a branch | anyone |
| `just squash <topic or change id> <paths>` | Folds edits into an existing commit | anyone |
| `just refresh` | Rebases `feat/` onto `main`, rebuilds the merge | anyone |
| `just branches-diff` | Shows whether the repo's recipes are out of date | anyone |
| `just adopt <topic>` | Puts a branch in the merge | the owner |
| `just drop <topic>` | Takes a branch out of the merge | the owner |
| `just promote [topic...]` | Checks, asks, then moves branches to `main` and pushes | the owner |

An agent runs an owner recipe only when the owner asks for that one.
`adopt` and `drop` change what everything reading the checkout sees, and
`promote` publishes. The repo's AGENTS.md wins where it differs.

## File an edit

1. Run `jj st`. Other chats may have edits in the same `@`: leave theirs.
2. Pick the branch by subject (`jj log -r 'main::@'`). A fix to an unreleased
   commit goes into that commit with `just squash`. An edit that needs another
   branch's code goes on that branch, or on a new one stacked on it.
3. Run the recipe with only your own paths. It undoes itself if the edit
   doesn't fit there, and says why.
4. Done when `jj st` lists none of your paths, and
   `jj log -r 'conflicts() & main..@'` prints nothing. Files that look right
   on disk prove little: a later commit can hide a conflict in an earlier one.

Two options help when an edit doesn't fit as it is: `just start ... --on <topic>`
stacks the new branch on another one, and `-i` picks hunks in jj's diff editor.

`jj absorb <paths>` sends each edit to the commit that last changed those
lines. New files, and lines from `main`, stay in `@`. Run `jj undo` if it
reports a conflict.

Without recipes in the repo, or to change a line that several stacked commits
touch, follow [by-hand.md](references/by-hand.md).

## Rules

- **The main checkout stays on the merge.** `jj new main` or `jj edit <branch>`
  there takes the other branches' files off the disk for everything that reads
  them. Work that needs one branch alone gets its own workspace.
- **Conflicts are fixed where they belong.** Between a branch and `main`: in
  the branch's commit, in a separate workspace. Between two branches: by
  stacking one on the other, or in the merge (`jj squash --into megamerge
  <paths>`).
- **The merge lists every branch as a parent**, with `main` first, even when one
  contains another. `jj simplify-parents` would remove them.
- **Pushing a branch publishes it.** In a public repo, `feat/` and `agent/`
  branches stay local. A private repo can push `feat/` on every refresh, with
  the `_after-refresh` hook ([setup.md](references/setup.md)). There, running
  `refresh` may be the owner's: see the repo's AGENTS.md.
- **After "Not undone"**, another chat worked while a recipe failed. Read
  `jj op log` and repair by hand: `jj op restore` would drop their work.

## Setup and maintenance

- To set this up in a repo, or change its merge name and checks, follow
  [setup.md](references/setup.md).
- [branches.just](branches.just) is the source of the recipes. Each repo has a
  copy, so that it works in a clone without this skill. Before changing it,
  read [changing-recipes.md](references/changing-recipes.md).
