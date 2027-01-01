# Set up a megamerge in a repo

Do this only when the owner agreed: it changes how every agent commits there.
Needs a jj repo colocated with git, jj 0.48 or later, and just 1.51 or later.

## 1. Add the recipes

Copy `branches.just` from this skill to the repo's root and import it:

```just
merge_name := "megamerge"
branches_source := "<path to this skill>/branches.just"

import 'branches.just'

# Runs before promote asks. Gets a revset of every commit that would reach main.
_promote-check range:

# Runs after the branches are in a line, before main moves. Gets the commit id that would be main.
_promote-ready rev:
```

These four are required; a recipe without a body does nothing.

- `_promote-check` suits a scan for secrets or private terms. Check each
  commit and its message, not the net diff: a push publishes a line that one
  commit adds and a later one removes.
- `_promote-ready` suits a build or a test of the final result.

If anything in `_promote-check`, `_promote-ready` or the push fails, `promote`
puts the repo back.

Optional: `_after-refresh` runs after `refresh` rebuilt the merge without
conflicts, and after `promote` pushed `main`. A private repo can back up its
branches there:

```just
set allow-duplicate-recipes

_after-refresh:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    jj git push -b 'glob:feat/*' -b "$merge" || say "refresh: push failed. The next refresh tries again."
    jj git push --deleted || say "refresh: could not delete the remote copies of gone branches."
```

`--deleted` pushes every bookmark deletion, not only those of `feat/` branches.

A repo that needs more, such as pull requests or a release branch, adds its own
recipes next to the import. To replace an imported recipe, give the
justfile's version the same name and add `set allow-duplicate-recipes`. Start
its body with `{{ _branch_lib }}` for the shared helpers. A `promote` can use
`promotion`, `confirm`, `guard` and `line_up`, and then needs no `_promote-`
recipes.

### In a new repo

`just start` and `just add` fail until the merge exists, and `just refresh`
makes it only while `@` is empty. So make the first branch by hand:

1. `jj git init --colocate .`, then `jj commit` the scaffold by path and run
   `jj bookmark create main -r @-`.
2. `jj commit` the first feature, and run
   `jj bookmark create feat/<topic> -r @-`.
3. Run `just refresh`. From here on, use the recipes.

## 2. Sort the existing work into branches

Try it first on a full copy (`cp -a`, so unpushed commits come along). Point
the copy's `origin` at a local bare repo before running anything that pushes.

1. Run `jj st` right before starting. Commit other chats' finished edits as
   their own commits, and name them in the report.
2. Group the unreleased commits by topic. Commits that refer to each other stay
   on one branch, in order.
3. Move each topic onto `main`: `jj rebase -r '<first>::<last>' -o main`.
4. Put a bookmark on each tip: `feat/<topic>` if it goes in the merge,
   `agent/<topic>` if it waits.
5. With `@` empty, run `just refresh`. It makes the merge.
6. Check that no commit has a conflict, and that
   `jj diff --from <old commit id> --to @ --stat` shows only the `agent/`
   branches missing.

## 3. Tell the agents

Add a short section to the repo's AGENTS.md. Other agents may not have this
skill, so it has to stand alone:

- this checkout is a megamerge, and stays on it
- what `feat/` and `agent/` mean
- the `start`, `add` and `squash` lines, with paths
- which recipes only the owner runs
- anything that differs here: the merge name, the checks, who may push

If agents get their own workspace, make it on the merge
(`jj workspace add <dir> -r megamerge`) to see every branch, or on `main` to
see one alone. `just start` makes `agent/` branches on `main` in both.
