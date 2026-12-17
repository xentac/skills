# Finishing a scripted snapshot run

For maintainers of the `xentac/skills` repo. `scripts/snapshot.sh <skill>`
fetches, stores changed files, and writes a README skeleton. Covers both
`torn-city` and `torn-ffscouter`. Finish the run in this order.

1. **Check that jj tracks the new files.** Run `jj status`. jj won't
   track a new file larger than the repo's `snapshot.max-new-file-size`:
   it prints a warning and lists the file as untracked. The v2 spec gets
   bigger with each release, so raise the limit with headroom
   (`jj config set --repo snapshot.max-new-file-size <bytes>`). If you set
   it to the exact size jj suggests, the next snapshot fails the same way.
2. **Verify the data.**
   - Each new spec parses, and its `.info.version` matches `index.tsv`.
   - For FF Scouter, `yq -o=json . spec.yaml | jq -S .` equals
     `jq -S . spec.json`.
   - Each changed `html-text` file diffs cleanly against its previous
     copy.
   - Unchanged sources got today's `last_checked`. Manual sources (v1
     docs, wiki) keep their old dates.
3. **Write the narrative from a component-level diff.** The skeleton only
   lists added and removed paths. Load both specs in Python. For each
   path, compare `parameters`, `deprecated`, `x-stability`, the
   description, and the 200 response. Then compare `components.schemas`
   and `components.parameters`: new or removed entries, changed enums,
   and changed `required` lists. Also compare the `Error*` code list. For
   FF Scouter, the changelog entries since the last snapshot explain each
   version. Follow the layout of the previous README: deprecations, new
   paths, behavior changes, then schema changes. Write "none." for empty
   lists.
4. **Update the skills.**
   - Grep `skills/` for the old spec version and the old file size, and
     fix each sentence that cites them.
   - Check claims that the new spec settles or contradicts, such as a
     sentence that says "the spec doesn't say...". Mark facts that come
     only from the spec as not tested live.
   - Touch `SKILL.md` too, because of the skills CLI update bug.
5. **Run the checks.**
   - Run `scripts/check-private.sh`.
   - Run `markdownlint-cli2` on the files you touched. Lint the parent
     revision's copies too (`jj file show -r @- <file>` into a scratch
     directory) and compare: only new errors count.
   - Generated README tables and path lists already fail MD013 and MD060,
     so ignore those.

Specs over 1 MiB can trip the agent's large-file guards in shell
commands. Diff them from a Python script that opens the files, not by
putting their paths in a terminal command.
