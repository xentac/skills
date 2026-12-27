# Megamerge steps by hand

For a repo without the recipes, and for edits that they can't place. Replace
`megamerge` with the repo's merge name.

After each step, `jj log -r 'conflicts() & main..@'` must print nothing.

## File an edit

One squash does each of these, so the files never leave the disk. Name the
paths, because `@` may hold other chats' edits.

```bash
# into an existing commit, keeping its message
jj squash --into <change> -u -- <paths>

# a new commit on a branch
jj squash --insert-after feat/<topic> -m "<message>" -- <paths>
jj bookmark set feat/<topic> -r <new change>      # bookmarks don't follow

# a new branch
jj squash --insert-after main --insert-before megamerge -m "<message>" -- <paths>
jj bookmark create feat/<topic> -r <new change>
```

## Rebuild the merge

```bash
jj rebase -s 'roots(main..bookmarks(glob:"feat/*"))' -o main
jj rebase -s megamerge -o main -o 'bookmarks(glob:"feat/*")'
```

First check that every parent of the merge has a bookmark
(`jj log -r 'parents(megamerge)'`). One without falls out, and its files go
with it.

## Change a line that several stacked commits touch

Squashing the final wording into an early commit conflicts, because later
commits changed the lines around it. Write each commit's exact file instead,
oldest first:

1. For every commit in the stack that has the old text, export the file
   (`jj file show -r <change> <path>`) and edit that copy.
2. Put each copy in place with a diff editor that only copies a file.
   `<scratch>/put.sh` is `cp "$PUT" "$1/<path>"`:

   ```bash
   PUT=<scratch>/<change>.md jj diffedit -r <change> --restore-descendants \
     --tool put --config 'merge-tools.put.program="<scratch>/put.sh"' \
     --config 'merge-tools.put.edit-args=["$right"]'
   ```

   `--restore-descendants` keeps later commits' files as they are, so any that
   still hold the old text need their own copy.
3. The merge can end up with a diff of its own. Empty it, unless it held a
   conflict fix: `jj restore --changes-in megamerge`.
4. Search each commit's `jj diff --git -r <change>` for the old text, not only
   the final files.
