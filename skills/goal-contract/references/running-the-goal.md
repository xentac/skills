# Running a goal

Read this when you are the agent whose chat has the goal set, before the
first edit. When the last issue is built, read `finishing-the-goal.md`: the
final review, the closing comment, and later push, clean up and archive.

## Keep this chat small

This chat coordinates; subagents read and build. Everything read here is paid
for again on every later call, and once the chat reaches the compaction limit
the contract and your notes drop out of view.

1. **First turn:** save the contract comment and each issue with its comments
   to files in scratch, without printing the issues. Read the contract file,
   start the notes file, and launch the first builder. Aim to get there under
   100,000 tokens.
2. **One builder subagent per issue,** or per group of issues that change the
   same lines. Its brief names the contract file, the issue file, the skills
   and docs the contract lists for building, the workspace, what to leave
   alone, and the notes on what earlier builders learned. It reads the code,
   writes the tests and the change, runs the touched tests, and writes a report
   file. It returns under 300 words: what changed, decisions, test results,
   what is left.
3. **Builders share the run's workspace, so run them one at a time** and don't
   edit there meanwhile. End your turn after launching one: the goal holds, and
   no gate runs, until its result arrives.
4. **This chat then** reads the report and the diff's file list, looks at the
   few places that matter, commits, sends the commit to a reviewer, and updates
   the notes. Send findings back to the same builder
   (`delegate_task(action="continue")`), which still has the code in view.
5. **Load here** only this skill, `commit-messages`, and what committing needs.
   A contract that says "load X, Y and Z" without saying who means the builder.
6. **After a compaction,** reread the contract file and the notes, not the
   sources.

Build an issue here only when it is a few lines in files you already have open.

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
   the contract file before each issue instead of trusting memory. Fetch the
   contract comment and any new issue comments again at the same time, and
   replace the saved copy: the user's later answers are edited into the live
   comment, and an old copy hides them. Write
   the next step into the notes before each long step, and use the folder's
   absolute path everywhere: `$TMPDIR` can differ between `terminal` and
   `execute_code`.
2. In the check-and-commit script, stop on the first failure (`set -e`, or
   `&&` between the checks and the commit). With `;`, the commit runs even
   when lint or tests failed. Also stop when the working copy has no
   changes, and send the script in a later tool batch than the edits it
   commits: calls in one batch don't wait for each other's success, so a
   refused edit still gets "committed", with every check green on the old
   tree. Give the script absolute paths, because `$(dirname "$0")` breaks
   after its own `cd`. Run it with `set -o pipefail` when you pipe it, since
   `| tail` reports success for a script that stopped at line one. Then
   confirm the new commit, the bookmark and the comment URL in the output
   before you report them.
   When the full suite is too long to repeat inside the script, pass it the
   suite's log and let it check three things: the log holds the pass line and
   no failure, no changed file is newer than the start of that run (compare
   with the log's creation time, `stat -c %W`, so delete an old log before the
   run), and trunk hasn't moved. Otherwise a green log from before the last
   edit gets a commit through.
   Before the commit, read `git diff --stat` and the removed lines, and
   explain each one. Two things put wrong lines there while every check
   stays green:
   - *A formatter the project doesn't configure.* Its defaults rewrite whole
     files. Look for its config or a format recipe first. If there is none,
     match the style by hand, or find options that leave the parent commit's
     version of the files unchanged and use only those.
   - *A scripted text replacement that matched nothing.* Plain `replace`
     says nothing when it misses, for example on escaped quotes. Check that
     the old text occurs exactly once, or use `patch`, which reports it. In
     a script that edits several files, check every match first and write the
     files only after all of them passed, so a miss can't leave half the
     edits in place.

   Check the message against the contract at the same moment, above all
   whether it must name the existing tests you changed. Rewording a low
   commit later changes the id of every commit above it, so reviews, notes
   and the final check then point at ids that are gone. If you must reword
   late, compare a hash of the whole trunk-to-tip diff before and after, run
   the full check on the new tip, and say in the closing comment that the
   reviews name the old ids.
   When the full check fails on a test the branch doesn't touch, don't just
   run it again: the next run overwrites the only evidence. Copy the log,
   read the test and the failed line, and check with a diff against trunk
   that the test and the code it covers are unchanged. Repeat that test alone
   many times, in parallel and one at a time. Then rerun the full check, file
   the failure with what is proven and what is only suspected, and name it in
   the closing comment. If the code did change, treat it as your own bug.
3. As each commit lands, send it to its own read-only reviewer with one
   shared rules file, and start the next issue while the review and any
   build run. Collect every review before you start the final gates, and run
   only the touched tests until then: a fix low in a stack changes everything
   above it, so a full run started early to save time is thrown away.
   Name a report file in the task and check that it exists: a reviewer can
   end without writing one, and then you have to ask it again. Commits that
   fix findings, add tests or change only wording need a reviewer too: keep a
   list of commit against review in the notes, and clear it before the final
   gates. Have the reviewer check each figure and claim in the commit message
   and docs against the saved output, because a message written from memory
   can be false while the code is right.
   Put the block from `right-size` (`references/review-findings.md`) in the
   shared rules file: a finding needs proof, and an unproven one doesn't block.
   Put three more things in there, since a reviewer knows
   neither this chat nor its limits: run probes as script files by path
   (inline scripts and recursive deletes wait for an approval nobody gives);
   print counts, never raw private rows, because its tool output is saved
   too; and work in its own copy of the commit (`git archive <commit> | tar -x
   -C <new empty folder>`), never in the run's workspace, because gates and
   fixes change the files there while it reads. It keeps its copies in one
   named folder, and lists in the report what it couldn't delete. Pass on leftovers and any private data it
   printed to the user.
   Put each fix in the commit it belongs to, then check every commit above it
   for conflicts and for stored totals (a lint baseline's sum, a generated
   count): a rebase merges the lines without adding them up again. With jj:
   finish and commit the work in hand, `jj edit <change>`, fix, run the full
   check, correct the message where the fix made it false, then `jj new
   <bookmark>` and run the full check on the tip too. Don't touch files while
   a check runs in the background, because jj puts them in the edited commit.
   Commit ids above the fix change, so note the change ids, and tell the last
   reviewer which fixes no reviewer has seen.
   Fix the wrong state that a finding shows, not only the sequence that the
   reviewer happened to use. Before you write the fix, list every other way
   into that state (a restart, a failed or unreadable answer, a second record,
   a deleted one) and every reader of it (scheduler, summary, retry timing,
   page). A fix tied to one trigger comes back from the next review with the
   other triggers, and a new marker that one reader ignores comes back once
   more. Give that list to the reviewer to attack. If the next ticket builds
   on the same new mechanism, settle such a finding before you go further
   with it.
   End the chain of reviews on purpose: a small fix that is the reviewer's own
   tried patch, with each new guard proven by a mutation, needs no further
   reviewer. Check the patch for gaps first, and say in the closing comment
   that no second reviewer saw it. A fix that goes further than the patch gets
   its own review, because the added part is where new faults hide.
   When a finding questions an exception you made to a contract item, read
   the item's exact words again. If it says "everywhere" or the user decided
   it, follow it: your reason for the exception isn't a decision.
   When a finding describes harm and adds "but the contract asks for this",
   don't settle it by softening a sentence in the commit message or the spec.
   Compare the item's rule with the purpose it states. If they can't both
   hold, build what serves the purpose, with a test of the harm (a stranger's
   requests, then a login), and list the changed rule under **Assumed**. If
   that would touch a `stop when` line, ask instead.
   Subagent results arrive only after your turn ends. When nothing is left
   that doesn't depend on them, end the turn with what is done and what is
   still open, without the closing marker.
   A review can reach you twice: first as its report file, later as a
   delegation message, sometimes several in one turn after a compaction.
   Match each message to the notes by commit or delegation id before you act,
   and say in one line which are old. Don't fix handled findings again, and
   don't take an old batch for the review you still wait for.
   If the contract names `agy`, also send each commit to an `agy` review
   (`agy` skill), beside that reviewer and not instead of it. Give neither
   one the other's findings. Verify what `agy` reports, and put its tally in
   the closing comment. If `agy` fails or is out of quota, say so there and
   go on: it never blocks the goal.
4. When a new rule breaks an old test because the fixture lacks something
   real data always has, complete the fixture and leave the assertion
   alone. Name the fixture change in the commit and the review brief, so
   nobody has to wonder whether the test was bent to pass.
   First prove that it is the fixture and not a fault in the new code: run
   the same test on unchanged trunk with only the suspected data changed, and
   see whether it fails the same way. When a step returns nothing, print each
   of its inputs and read the condition that filters them before you change
   the fixture. Guessing at the data costs a full test run per guess. Then
   rerun every test that shares the fixture, since some may rely on what it
   lacked.
5. **Measure a numeric floor before you commit and send out the change it
   covers,** on every dataset the contract names. Tests and reviewers check
   the rule as written, so they pass a rule that makes the real figures
   worse, and the smaller dataset can hide what the larger one shows. When
   it fails:
   - print a few of the changed cases line by line before you name a cause:
     the ticket's own explanation may describe a different case;
   - if the cause is a question of meaning, take that part out, keep the part
     that holds the floor, and ask on the issue with the count it affects;
   - write in the notes at once that the first version failed and that the
     new one was chosen after seeing it, and say so in the closing comment.
     The floor is then a check on the new version, not independent proof.

   Explain any figure that moves against the expected direction, or misses
   the ticket's number, before you report it, even when it turns out to be
   right. Count the explanation too: split the change by case and by commit,
   and check that the cause you name covers the whole difference. A true
   cause often explains only a part, and it reads as the full answer. Where
   you haven't traced the rest, write "not traced" in the commit, the docs
   and the comment alike.

   When the goal builds on measurements (a model, a tuned rule):
   - before the first run, write into the brief how each check counts, what
     goes in its denominator, and what uses up a version when the contract
     limits them. A sketch already run against the check counts as one;
   - have the measurements reviewed while the next builder works on them, and
     pass the findings on at once with `delegate_task(action="steer")`, so
     the wrong numbers don't get built in;
   - hold the long comparison runs until the model's review is back. The
     builder can write and try the scripts meanwhile, but a fault in the
     model throws away every full run started before it was found;
   - when the allowed versions are used up and a review finds a change that
     would turn a miss into a pass, run it as a labelled sensitivity test and
     keep reporting the miss. Plain bugs outside the checked part are fixed
     in the main run, everything they touch is rerun, and the report says
     which conclusions moved;
   - have the comparisons and their verdicts reviewed before the docs are
     written, and ask that reviewer to look for a sensible option nobody
     ran, not only to recount the ones that were. A recount confirms every
     number and still misses that the best value lay between two tested
     ones. Write down the one new candidate and its bar before running it,
     and report that it came late;
   - put limits on processes and machine load into the job script itself. A
     limit that stands only in the brief gets broken when the load changes
     during a run;
   - until that review is back, call the figures unreviewed in the chat, or
     leave them out. If one you gave turns out wrong, correct it by name in
     the next message, and in the notes file.
6. Before a commit, break the new code on purpose, one place at a time, and
   see a test fail for each. Do it again for the guards that a review fix
   adds. `references/proving-tests.md` has the steps, a script template and
   a way to test races.
7. For a change with a UI, use the reviewers' time to look at it in a real
   browser. If the project has fakes for its outside services, start the
   real app against them from a throwaway program in the scratch folder.
   Let the program stop by itself after a while, walk the main path at
   phone width too, and delete it afterwards. To stop it early, kill its
   background session with `process_manage`: a kill by process name can hit
   your own shell, and is refused in turns that no user started. Build it in a copy of the
   workspace, and give it a control address that moves the fake clock and
   runs the engine once, so you can reach each state without waiting. Say in
   the ticket comment which commit you looked at, and look again at a page
   that a later review fix changed.
8. Before the closing report, compare the test files with trunk: list the
   removed lines and any new skip or ignore marker, to check that no test
   was weakened. A removed line can be a refactor, so read the hunk.
9. **Stay out of the way of other chats' work.** Before a full suite, a
   build or a wide edit, look at what else is active, read-only: the repo's
   workspaces and their uncommitted changes, whether trunk moved, and the
   running processes with their working directories and the data they read.
   Look again before each heavy step, because another chat can start one at
   any time. Then:
   - edit only this run's workspace and scratch folder, and leave the other
     chat's checkout, data copies, files and shared-doc rows alone;
   - hold your heavy run while theirs is using most of the cores, and do
     light work meanwhile. Beside a small job, run with `nice -n 19` and
     fewer workers. A slowed machine also spoils timings they are taking;
   - write what you must avoid into the notes and into every subagent brief;
   - tell the user what you found and what you are leaving alone.

## When a step waits for approval

An approval prompt that nobody answers is a refusal, and it can stop a run
at its last commit.

- **Avoid the prompt:** put the finish step (check, commit, move the
  bookmark, comment) in a script file and run it by path with `terminal`.
  Inline scripts (heredocs, `python -`, `execute_code`) are what the guard
  flags in turns that no user started. A turn that starts from a
  subagent's result or a finished process is one of those, so apply review
  fixes with `patch` or `write_file` from the start. Create helper scripts
  (mutation runs, multi-file edits) with `write_file` too, even if an earlier
  heredoc got through. Keep the required tests and gates in a call of their
  own, because a block refuses everything in the same call. This is for steps
  nobody has refused; it is not a way around a block.
- **After a block or timeout**, don't retry, rephrase or use another tool
  for the same result. The one exception is a block whose own message names
  the tool to use instead: use that tool, for that step only, and say so.
  Otherwise go on with work that doesn't need it: prepare later
  changes in a scratch copy, run the full check there, and save them as a
  patch with its commit message, so the blocked commit stays separate.
  If the blocked step was a check, name in the report and the closing comment
  what stays unproven, down to the tests that never failed.
- **Park the step, not the run.** Add it to a waiting list in the notes file:
  what it does, why, how to undo it, and what depends on it. Then take the
  next item that doesn't depend on it, other issues included. A refusal that
  says to stop the workflow bars that step and further destructive ones, not
  separate work that can be undone. Don't raise a second prompt for a parked
  step.
- **End the turn only when everything left depends on the list.** Then post
  the whole list, numbered, and ask for the numbers to run. When the answer
  comes, check that the files are still as described before each step.
- **When a prompt can't be avoided** (a delete, an edit to a protected file
  such as `AGENTS.md`), collect those steps and do them last. Directly before
  the call, write two or three sentences in the chat: what it does, why, what
  it changes, and how to undo it. The prompt itself shows only the command.
- **Ask for one word**, and say exactly what it covers, what it doesn't
  (a push), and that the prompt may appear again and needs a click.
- **Keep an open question whole at the end of every reply** until it is
  answered: what it is about, what each answer does, your recommendation. The
  text between tool calls gets folded away, so "still waiting on the question
  above" can't be answered. Repeating it costs far less than one more step.
- **Goal continuations and gate failures are automatic messages, not
  consent.** If the gate can only pass after the approval, say so in a few
  lines and stop. Never post the closing marker early to satisfy it.
- **After the "go"**, first check that the workspace and the patch are
  unchanged, then do every step it covers without asking again. If the "go"
  carries a condition ("but don't disturb the other project"), check it
  before the first write, keep to it for the rest of the run, and say in the
  report how it was met.
