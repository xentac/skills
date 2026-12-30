# Finishing a goal

Read this when the last issue is built, before the closing comment, and again
when the user says push, clean up or archive. The rules for the run itself are
in `running-the-goal.md`.

## Finishing

When the work is built:

1. Re-read the contract comment's finish steps and Assumed list, and check
   the result against each one; long runs drift from them.
2. Get the independent review before the final evidence run. With several
   commits, make the last one a review of the whole diff against trunk, even
   if each commit had its own: it covers the fix commits and what the tickets
   do to each other, where new faults hide. Its brief carries the block from
   `right-size` (`references/review-findings.md`) too. It doesn't replace the review of
   a security-relevant commit: a wide review can mention a fault as wording
   that the focused one proves with a probe, so wait for both. Start it as soon as the last
   issue's commit is in, and hold small wording fixes until it reports, so
   that one amend and one gate run cover them all. It can take longer than
   the gates themselves. Fixes after
   it mean rerunning the full gates, and any measurement they affect. If
   the fixed version had no second review, say so in the closing comment.
   If `verify` names several stacked bookmarks, run the full check on each
   tip after the last rebase or fix below it: a green run on the top commit
   says nothing about the lower ones. Switch the workspace only while its
   working copy is empty and no build, test or reviewer is using it, and
   write in the notes which tip it sits on.
   After the fixes, search the spec for every other statement of each
   behaviour you changed: the section you edited is rarely the only one.
   Read the code and the spec behind a reviewer's "by reading only"
   suspicion before reporting or filing it, since the plan may already
   cover part of it.
3. Land it only if the contract says to and the gates passed on the exact
   commit being landed.
4. Draft the comments while reviews and gates run, but post them after both.
   With several, use one small script that fills in commit ids at post time
   (every amend changes them; a jj change id stays) and stops on a leftover
   placeholder or anything the contract bans from comments, such as secrets
   or player IDs. Let it accept commit ids made only of digits. If committed
   docs point at the comments, post before the work lands.
   Post the closing comment last, with its marker as the first words, then
   read it back: `verify` looks at the issue's last comment, so a later
   comment hides it. File problems found as issues first and link them.
   "Fixed or filed" means an issue for everything left over, missing tests
   included: a reason given only in a comment on a ticket that is about to
   close is lost with it. Go through the "not fixed" list and check that each
   line has an issue number.
   Read every review report before posting, because a late one can show that
   a comment is wrong. To correct a posted comment or record a later
   decision in it, fetch the live text and edit it in place
   (`gh api -X PATCH repos/<owner>/<repo>/issues/comments/<id> -F
   body=@<file>`), then tell the user what was wrong and what it says now.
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
   `--dry-run` first. Check the rules on trunk before you draft the landing
   steps (`jj-vcs` skill, `references/landing-and-pushing.md`, "Pushing
   trunk"): a dry run doesn't show them. If a
   rule restricts the push, name it beside the commands, say whether the user
   can bypass it, and give the pull request as the other way.
8. When the user says they pushed or merged, fetch and check the remote
   trunk and the issue states before doing "the rest": they may have landed
   it already, which leaves only the cleanup. If the merge starts a job that
   applies something (a policy, a deploy), wait for that run on the merge
   commit and report its result, because the next step depends on the apply
   and not on the merge.
9. End the chat report with the questions only the user can answer, numbered,
   each understandable without the transcript: a concrete example, your
   recommendation, and what happens if they say nothing. If there are none,
   say so. After a long run the user can't search back for them, and a
   question left inside an issue comment or an earlier turn goes unseen.
   Repeat the open ones when a later automatic turn adds more text.
   When you report a security fault or an exception to a usual protection
   (a route without the cross-site check), say what authorises the request
   instead, what an attacker could and couldn't do, and why the usual
   protection doesn't fit. Without that, the user has to ask whether the
   standard one was forgotten.
   For an app or service, also say how to run it on the user's own machine,
   above all when you ask them to click through it: the first-time setup, the
   start command, the address, and what is real (keys, outside calls, sent
   messages) and what is fake. Run those commands yourself first with
   throwaway data. If the repo has no README or run recipe, offer one: you
   know the start command from the source, and the user doesn't.
10. While the user reviews the branch, leave it alone. Give the command that
   shows the whole diff, the one or two places worth a close look, and which
   files are generated. Their review is not a go for the next step.

## When the user says push, clean up and archive

Each word covers only its own step: "land it" isn't a push, and a push isn't
a publish or deploy. Do them in this order, because each step removes
something the one before it needs:

1. **Push.** Fetch, list `main@origin..main` and check that it holds only this
   run's commits, count secret-like strings in the added lines, then push the
   trunk bookmark and compare the remote's commit id with yours. In a script,
   compare the bookmark and the remote trunk with the ids you checked, and
   stop if either one moved.
   If the user also asks for the new version in a host-config repo, do that
   after the push, because the pin reads the remote. Follow that repo's own
   update steps and the skill for its rollouts, and look up how the last
   update was made (`session_search` for its branch name). Change only this
   service's pin, build the host, and leave the deploy to the user.
2. **Clean up** from the main checkout, since the chat's own folder may be the
   workspace being removed. First check that no process still has its working
   directory there and that its working copy is empty. Remove only the
   workspaces, build copies and bookmarks this run made, named one by one, and
   tell the user which others you left.
3. **Settle the issues.** File each leftover that so far lives only in a
   comment, close the finished issues, and keep open any with an unanswered
   question. Replace the "to land it" steps in the closing comment with what
   happened, or a later reader will run them again.
4. **Archive last**, when everything worth keeping is on the tracker:
   `hermes-chats archive -p <profile> <session id>`, then check that
   `hermes sessions list` no longer shows it. The user asking this chat to
   archive itself is the exception to never archiving an active chat.
5. **Report** in a few lines: the pushed commit, what was removed and what was
   left, what stays open, any step still theirs (publish, deploy), and the
   `hermes-chats unarchive` command with the session id filled in.

The goal can still send a continuation after this, with its old boundaries
("no push"). Don't undo or repeat anything. Check each contract item against
the live state in one read-only call, and report the evidence per item,
including any criterion that is still unticked. Say which steps went past the
boundaries and that the user asked for them later, because the judge may see
only the goal text. If the full check ends in seconds, say that it reused
stored results for the same commit.
