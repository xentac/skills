# Running a goal

Read this when you are the agent whose chat has the goal set: once before
the first edit, and again before the closing comment.

## If the contract is missing

When the "Goal contract (#N)" comment, the workspace or the bookmark isn't
there, a handover step was skipped; the decisions usually still exist.
Don't stop, and don't invent a contract:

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

## Finishing

When the work is built:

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
