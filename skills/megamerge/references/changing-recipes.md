# Change the branch recipes

`branches.just` in this skill is the source. Change it here, test it, then copy
it to each repo that imports it. `just branches-diff` in a repo shows what its
copy lacks. A change that one repo needs belongs in that repo's justfile.

## Design rules

- **Require paths when filing edits**, and check that each one has an edit in
  `@`. Several chats share the checkout, and a typo would leave a file behind.
- **Move edits in one jj operation.** With several, files vanish from disk in
  between, while other programs read them.
- **Undo on any failure**, but only this recipe's own work. `jj op restore`
  covers every workspace, so stop when `jj op log` shows a snapshot, or an
  operation from another workspace, since the start.
- **Ask before rewriting anything.** After the answer, check that the commit
  ids are still the ones that were shown.
- **Compare conflicts before and after by change id**, and fail only on new
  ones. Include the branches that stay.
- **Refuse a rebuild that makes divergent changes.** A tag or remote branch can
  hold an old copy of a commit, and jj rebases that copy along. Compare before
  and after, because a repo can have harmless ones already.
- **Only `promote` pushes, and last**, so a rejected push can be undone. A repo
  that pushes its branches does that in `_after-refresh`, which runs when
  nothing can be undone any more.
- Read with `jj --ignore-working-copy`, and snapshot once at the start. Use
  `jj --quiet` when changing things: jj's hints suggest `jj new <change>`,
  which moves the checkout off the merge.

## Test on a copy

1. `cp -a` a repo to scratch and point its `origin` at a local bare repo.
   Confirm with `jj git remote list`.
2. Give the bare repo exactly the branches of the real remote. An extra one
   makes its commits immutable, and `promote` fetches, so a missing one
   deletes the copy's branch.
3. Hash the files before and after each recipe that keeps them the same.
4. Cover at least: a mistyped path, an empty message, an edit filed on the
   wrong branch, stacked branches, a declined prompt, a push that a
   `pre-receive` hook rejects, `main` moved on the remote, a branch left
   behind that would conflict, `start` and `add` in a second workspace, a tag on
   an amended commit, and a failure right after another workspace made a commit.
