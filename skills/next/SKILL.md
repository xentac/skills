---
name: next
description: >-
  Show what's in flight and what could be next, from GitHub issues, local
  jj/git state and recent chats, as a short pick-list plus a map of epics and
  blockers. Use when the user asks "what's next", "what's in flight", "where
  was I", "what should I work on", or runs /next. "/next all" covers every
  repo with recent open issues.
argument-hint: "[all | OWNER/REPO ...]"
---

# Next

A picker, not a worker. The user opens this in a fresh chat, picks what they
have energy for, and the work starts in its own chat. Change nothing while
listing: no commits, issue edits or closes; point at fixes instead. The
writes allowed come after a pick, on the user's "go" (see After the pick).

## Gather

Run the script. It is read-only and takes a few seconds per repo:

```bash
python3 -I <skill-dir>/scripts/next.py --markdown "$TMPDIR/next.md" [ARGS]
```

(`--html PATH` still writes a standalone page, for when the user asks to
open the map in a browser.)

- No argument: the repo in the current directory.
- `all`: pass `--all` (repos of yours with open issues updated in 30 days).
- `OWNER/REPO`: pass `--repo OWNER/REPO`, once per repo.

It prints a text summary. Status comes from labels and links:

| Status | Means |
| --- | --- |
| In flight | assigned, or named (`#N`) by a local change or recent chat |
| Waiting on you | `ready-for-human` |
| Ready for an agent | `ready-for-agent`, no open blocker |
| Blocked | an open native `blocked-by` issue |
| Needs triage | `needs-triage` / `needs-info` |
| Epic / map | has sub-issues; shown with a done/total bar |

Then list the goal runs, in every profile:

```bash
hermes-chats goals
```

It combines each goal's stored state with what its chat is doing now, and
prints the reason and the next step for the ones that need the user
(`never started`, `stalled`, `waiting`, `stopping`, `paused`). If the
command is missing, use goal-contract's `references/gateway-start.md`,
"Reading goal state".

Size is a rough guess: sub-issue count for parents, body length (S/M/L) for
leaves. Call it that; GitHub has no estimate field here.

## Show

Everything goes in the chat text, where Markdown links work on every
surface. Don't show the map as an inline `::preview{...}` or in the
preview pane: the inline frame is sandboxed and Hermes drops every link
click from it on purpose, and the web app has no preview pane to fall
back on.

1. At most about 15 lines. Write every issue reference as a link,
   `[#N](https://github.com/OWNER/REPO/issues/N)`:
   - **In flight:** one line each, saying what's stuck or stale (assigned
     but nothing local or in a chat for days, an unmerged change, a chat
     with no recent activity). Check before calling one stale: an issue
     "in flight" through a chat may be done there (read the issue's last
     comment, and the chat via session search: one-shot runs finish and
     leave only a comment), and one named by local commits may already be
     on local trunk, just unpushed (say "push, then close"). Read the
     full messages of unmerged commits (`git log <trunk>..HEAD
     --format=%B`) before calling an issue "ready": the script can miss
     a `Closes #N` in the body and list finished work as startable. Run
     the repo's checks on such commits before calling them done.
     Put goal runs that need the user first, with the reason and the next
     step `hermes-chats goals` gives: a chat can look busy while its goal
     is paused and about to stop. Check the run's issue first: when it is
     closed or has its closing comment, the step is `/goal clear`.
   - **Waiting on you:** the decisions or manual steps only the user can do.
     A `ready-for-human` label goes stale: before listing one, check its
     acceptance criteria against what the repo can show read-only (status
     commands, stored data, releases) and say what's already met and the
     single step left ("approve, then this command"), or "looks done:
     close it". Say for each one whether it blocks the next run or can
     happen alongside it, so the user knows if work can start now.
     Count GitHub objects with `gh api --paginate`, never `gh release
     list --limit N` or `gh issue list --limit N`: they truncate silently.
   - **Pick one**, three or four options sorted by energy needed, each with
     the exact first message for a new chat:
     - *Low energy:* a `ready-for-human` decision, closing finished maps,
       cleanup (see Hygiene).
     - *Medium:* a startable S/M `ready-for-agent` leaf.
     - *Big:* the next frontier of an epic, or a `/goal` run.

     Prefer unblocking work: an issue that is blocking others beats one
     that blocks nothing.

     **"What's left until X?"** (a deploy, a release) over a chain of
     specced tickets: say first whether any planning is left, then group
     the tickets into the fewest unattended goal runs, in blocker order.
     Show them as a small table (run, tickets, what the user gets), name
     the earliest run after which X is possible and what is still missing
     then, and list the steps only the user can do.
     Put a ticket before X only when X fails without it. Then compare
     what the product already promises its users (login page, terms,
     disclosure) with the open tickets: a promise that nothing builds yet
     (deletion, retention) sets a deadline of its own, such as "before the
     second user" or "within 30 days". Say which runs can go side by side.
     Take the user's steps from the runbook of the repo that deploys, not
     from memory, because its verbs and their order differ per repo.
2. **Map:** always include it. Paste
   `$TMPDIR/next.md` as it is, under a `**Map**` line:
   epics with a done/total bar and their open children, then the open
   issues outside any epic, every reference already a link. It doesn't
   count toward the 15 lines.
3. **Hygiene**, only if found, one line each with the command that fixes it:
   - an epic or map with every child closed (`gh issue close N`);
   - an assignee on work nothing is touching (`gh issue edit N
     --remove-assignee @me`);
   - an open leaf whose work already landed: commits naming it are on
     pushed trunk (`jj --ignore-working-copy log -r
     '::trunk() & description(glob:"*#N*")'`) and the bookmark equals
     trunk. Offer `gh issue close N` after checking its acceptance list;
   - the script's "unmerged changes" count is not the cleanup list: it
     includes commits only release or build-artifact branches reach
     (`release-*` bookmarks, release tags) and the parents of a
     megamerge. Recount with `jj --ignore-working-copy log -r 'mine() ~
     ::trunk() ~ ::beta ~ ::@'` (drop `beta` where the repo has none)
     and leave release commits out of the hygiene lines;
   - unmerged local changes that name no issue (bookmark or describe them
     with `(#N)`, or abandon them). When it is the working copy `@` itself,
     read the full `jj --ignore-working-copy diff --git` (not only
     `--stat`: the topic of nearby commits is often not the topic of the
     edits) and recent commits to name the issue the edits follow, if
     any, and never suggest abandoning it: a parallel chat in the same
     checkout may still be writing them, so
     offer `jj split -m "<area>: ..." <paths>` (with `(#N)` only when
     the edits follow an issue; housekeeping needs none, and never file
     one just to commit) or leaving it be.
     First check a listed bookmark isn't already an ancestor of trunk
     (`jj log -r '<bm> & ::trunk()'`): the script lists every bookmark,
     so a merged one only needs `jj bookmark delete <bm>`;
   - idle workspaces: empty, unbookmarked and on trunk
     (`jj workspace forget <name>`, then delete the folder). Where a
     `jj ws-done` helper exists, `jj ws-done -n --idle` lists exactly the
     removable ones and flags any with a live process inside (leave
     those, but name what holds them: often a finished chat left in a
     tmux session; see `jj-vcs`, "Branch-per-agent work"). If the
     default workspace is stale, read with `jj --ignore-working-copy`
     rather than updating the user's checkout.
   - orphaned workspace folders: `<repo>-*` folders beside the repo or
     in `../.workspaces/` that `jj workspace list` (or `git worktree
     list`) doesn't know (forgotten without deleting, or
     build copies). `ws-done` can't see them; list each with its size
     and whether it holds unsaved edits (hash its newer files against
     the repo's git store: `jj-vcs` skill, "Checking an orphan folder")
     or data copies, and leave deleting to the user.

## After the pick

Plan in this chat, then open one chat that does the work. Never open a
chat that only plans and hands back a block to paste: the user then goes
over the same issue twice.

**Small leaf** (`ready-for-agent`, S): open a chat whose first message is
just `#N` (or `#N` plus the workflow when it isn't obvious). It sizes,
builds and lands on its own.

**Goal-sized** (M/L leaf, several steps, or anything the user wants left
running: "I'm at work", "something big"; mark these "(runs unattended)"
in the pick-list, since a big job that runs itself can be a low-energy
pick):

1. Run `goal-contract` here: gather, size, and reply with the plan, the
   Assumed list, what only the user can decide, and the goal text and gates.
   If the issue already has a "Goal contract (#N)" comment (an earlier
   pick drafted it), start from that comment and show only what changed:
   the user's earlier answers live there, not in the old chat.
   If the picked leaf is S, offer to bundle its siblings that finish the
   same epic into one goal.
   A pick of several runs ("run 1 and 2") gets one reply that plans all
   of them, and one "go" starts them.
2. Go back and forth here until the user says go. Fold their changes into
   the Assumed list. Naming a run from the pick-list picks it for planning;
   it is not the "go" for the writes.
3. On "go", make goal-contract's writes: post the "Goal contract (#N)"
   comment, create the workspace and bookmark.
4. Start it with `hermes-chats goal`, as goal-contract's "Starting the
   goal chat yourself" says. Its exit code decides what you say: 0 means
   the first turn runs with the goal and gates set. On anything else, say
   that the run did not start and what the error was.

**PR review** (the user reviews by hand in parallel): open a chat whose
first message scopes it as a second opinion: findings in that chat only,
no PR comments, pushes or label changes until asked; check the PR out
in its own workspace, never the user's `@`; run the repo's gates; end
with findings by severity (`path:line`) and draft comments. A repo skill
may hold the exact checkout commands.

**Pushing trunk when the user asks:** fetch first, check that the push
holds only the commits you named, and read the remote's output. If it
says `Bypassed rule violations`, tell the user which branch rule was
bypassed (`gh api repos/OWNER/REPO/rulesets`): the push succeeds through
their account's bypass, so a rule meant to stop agents isn't stopping
them.

**Foggy map ticket:** open with `/wayfinder <map>` plus "claim #N, gather
facts, then ask your first round and wait".

If the picked issue's body wouldn't let a stranger start (no acceptance
criteria, decisions only in a chat), say so and offer to write the
missing part into the issue first. The goal-contract comment usually is
that part.

### Opening the chat

```bash
hermes-chats open -p "<profile>" --cwd "<folder>" \
  --title "#N <issue title>" --message-file "$TMPDIR/first-N.md"
```

The first message is really sent (the gateway has no unsent drafts), and
the command exits 0 only when its turn runs. Make it `#N` for a small
leaf. Goals go through `hermes-chats goal` instead; `open` refuses them.
`<folder>` is the repo root, or the work's own workspace when there is
one: the project is found from either. Profile: the current one
(`${HERMES_SESSION_PROFILE:-default}`) when it owns the repo's project; if
`open` prints "no project", find the owning profile with `hermes-chats
list --plain` and open there. Report the line `open` prints (session id
and project).

If `hermes-chats open` isn't available (another machine, not rolled
out), hand the user the first message to paste into a new chat in that
project, and say why.

## Archive this chat

When the user asks "anything else?" before archiving, check instead of
answering from memory: each run started here is still going, answers given
after its start reached its contract (`goal-contract`, "When the user changes
or answers something"), evidence in the scratch folder that an issue relies
on is saved somewhere that isn't pruned, and nothing agreed lives only in
this chat. Then archive, and reply with what continues where, the steps only
the user can do, and what to start next.

This chat is done once `hermes-chats open` or `hermes-chats goal` has
exited 0. Never archive after any other exit code: nobody would be
watching for a run that never started. Offer to
archive it so it doesn't clutter the sidebar: in Hermes, `hermes-chats archive -p
"${HERMES_SESSION_PROFILE:-default}" "$HERMES_SESSION_ID"` when it is
installed, otherwise say how (sidebar menu, or Alt+Shift+click).
