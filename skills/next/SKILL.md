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
have energy for, and starts that work in its own chat. Change nothing here:
no commits, issue edits or closes. Point at fixes instead.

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
     with no recent activity).
   - **Waiting on you:** the decisions or manual steps only the user can do.
   - **Pick one**, three or four options sorted by energy needed, each with
     the exact first message for a new chat:
     - *Low energy:* a `ready-for-human` decision, closing finished maps,
       cleanup (see Hygiene).
     - *Medium:* a startable S/M `ready-for-agent` leaf.
     - *Big:* the next frontier of an epic, or a `/goal` run.

     Prefer unblocking work: an issue that is blocking others beats one
     that blocks nothing.
2. **Map:** always include it. Paste
   `$TMPDIR/next.md` as it is, under a `**Map**` line:
   epics with a done/total bar and their open children, then the open
   issues outside any epic, every reference already a link. It doesn't
   count toward the 15 lines.
3. **Hygiene**, only if found, one line each with the command that fixes it:
   - an epic or map with every child closed (`gh issue close N`);
   - an assignee on work nothing is touching (`gh issue edit N
     --remove-assignee @me`);
   - unmerged local changes that name no issue (bookmark or describe them
     with `(#N)`, or abandon them);
   - idle workspaces: empty, unbookmarked and on trunk
     (`jj workspace forget <name>`, then delete the folder).

## Starter prompts

The new chat must start from the issue alone, so the prompt is just the
issue, plus the workflow when it isn't obvious:

- `#85`: small, ready for an agent.
- `/goal-contract #129`: medium (M/L leaf, or several steps with clear
  acceptance), and anything the user wants left running. Mark these with
  "(runs unattended)" so the option is visible when picking by energy: a big
  job that runs itself can be a low-energy pick.
- `/wayfinder 37`: a foggy map's next ticket.

If the picked issue's body wouldn't let a stranger start (no acceptance
criteria, decisions only in a chat), say so and offer to write the missing
part into the issue first. That's the one write this skill may offer, and
only after the user agrees.

## After the pick: offer to open it

When the user picks, offer two ways to start (open is the default):

1. **Open it for them** (needs `hermes-chats open`; check with
   `hermes-chats open --help`). This creates the chat in the repo's project,
   titled `#N <issue title>`, and sends a starter that orients and then
   waits. It shows up in the Webapp and mobile sidebars, ready for the user.
   The first message is really sent (the gateway has no unsent drafts), so
   it must only read and plan:

   ```bash
   hermes-chats open -p "<profile>" --cwd "<repo root>" \
     --title "#N <issue title>" --message-file "$TMPDIR/starter-N.md"
   ```

   Starter (write it with write_file; the issue number and workflow vary):

   ```text
   #N. Read the issue (with comments), AGENTS.md and what it points to.
   Size it with right-size, then reply with: what you'll do, the Assumed
   list, and anything only I can decide. If it's Medium, end with the
   /goal block from goal-contract. Then stop and wait for me; don't change
   anything yet.
   ```

   For a wayfinder ticket the starter is `/wayfinder <map>` plus "claim
   #N, gather facts, then ask your first round and wait". Profile: the
   current one (`${HERMES_SESSION_PROFILE:-default}`) when it owns the
   repo's project; if `open` prints "no project", find the owning profile
   with `hermes-chats list --plain` and open there. Report the line `open`
   prints (session id and project), then offer to archive this chat.
2. **Start it themselves**: give the starter prompt to paste into a new
   chat in that project.

If `hermes-chats open` isn't available (another machine, not rolled out),
fall back to option 2 and say why.

## Archive this chat

This chat is done once the user has picked. Offer to archive it so it
doesn't clutter the sidebar: in Hermes, `hermes-chats archive -p
"${HERMES_SESSION_PROFILE:-default}" "$HERMES_SESSION_ID"` when it is
installed, otherwise say how (sidebar menu, or Alt+Shift+click).
