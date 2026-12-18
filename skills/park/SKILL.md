---
name: park
description: Close out the current session. Resolves what it can on its own (issue comments, closing finished issues, the Obsidian Now note), then lists what is still open with options for each (file an issue, record it, patch a skill, ignore). "/park done" finishes the project and archives the chat; plain "/park" keeps it for /pickup.
argument-hint: "[done | a note about where your head is]"
disable-model-invocation: true
---

# Park

The user is leaving this session, often tired. When you finish, nothing in the
transcript should still matter: everything is either recorded where it belongs
or deliberately dropped, so the chat can be archived without losing anything.

Work in three passes: **resolve** what needs no decision, **ask** about what
does, **finish**. Ask nothing until the resolve pass is done, so walking away
mid-question loses nothing.

## Modes

- **`/park`** or **`/park <note>`**: stepping away. The work continues later.
  Write this project's section of the Now note and keep the chat.
- **`/park done`**: the work is finished. Remove this project's section from
  the Now note, and archive the chat at the end.

Fold a note passed in `$ARGUMENTS` into Next or Open, as the user said it.

## Gather

- **Repo root:** `jj root`, else `git rev-parse --show-toplevel`, else `$PWD`.
  The project name is the root's basename (e.g. `ffscouter`), which is also
  what `tmux-project` names its session.
- **VCS state:** with a `.jj` directory at the root, use `jj st` and
  `jj log --limit 5`. Otherwise use `git status --short`,
  `git branch --show-current` and `git log --oneline -5`. Note what is
  uncommitted and what is unpushed.
- **Issues:** the issues this session worked on, from the conversation, the
  branch or bookmark name and recent commit messages. Leave out any you are
  unsure of. Read each one with its comments and acceptance criteria.
- **Session:**
  - Hermes: the ID is `$HERMES_SESSION_ID` and the profile is
    `$HERMES_SESSION_PROFILE` (empty means `default`). The resume command is
    `hermes [-p <profile>] --resume <id>`.
  - Claude Code: the ID is `${CLAUDE_SESSION_ID}`. Its transcript is
    `~/.claude/projects/*/${CLAUDE_SESSION_ID}.jsonl`, and the title is the
    last `custom-title` entry there (set by `/rename`), else the last
    `ai-title`. The resume command is `claude --resume <id>`.
- **Loose ends:** scan the conversation for things raised and not settled:
  questions that got no answer, "later" or "out of scope" items, failing or
  skipped tests, claims nobody verified, workarounds, and things you learned
  that a future session would need.

## Pass 1: resolve without asking

These are records, not changes to the work, so do them without asking.

1. **Comment on each issue worked on**: what was done (point to commits), what
   was verified and how, and what remains. If the repo's tracker doc (for
   example `docs/agents/issue-tracker.md`) says how to comment or close,
   follow it. Point to commits instead of restating them. Skip an issue the
   session produced nothing durable for.
2. **Close an issue only when all of these hold:** every acceptance criterion
   is met with evidence (a test, a command's output), the work is pushed where
   the repo lands work (main, or a merged PR), and nothing in the conversation
   says otherwise. Otherwise leave it open, and say in the comment what is
   missing. If a parent or map tracks the issue (for example wayfinder's
   Decisions so far), update it the way that skill says.
3. **Update the Now note** (below): write this project's section, or remove it
   with `done`.

Never do any of these in this pass: commit, push, merge, delete, or edit code,
skills, `AGENTS.md`, ADRs or docs. Those are pass 2 options.

## Pass 2: ask about what is still open

Collect the open items: the loose ends, plus uncommitted or unpushed work and
any issues left open. Give each one a recommended option and the other
options that fit. Usually:

- **File an issue**: work someone has to do, in the repo it belongs to.
- **Record it**: in the Now note's Open line, a comment on an existing issue,
  or the vault.
- **Patch a skill or doc**: a lesson for future sessions. Name the file and
  show the exact change.
- **Commit** or **push**: for VCS state.
- **Ignore**: no longer matters.

Ask with the agent's question tool: one question per item, the recommended
option first, several items in each form. Hermes `clarify` takes 5 questions
with 4 choices each, and Claude Code `AskUserQuestion` takes 4 questions. Use
more forms if there are more items. Without a question tool, number the items
and options in one message and accept short answers like "1a 2c".

If nothing is open, skip this pass and say so.

## Pass 3: finish

1. Do what the user chose. Report what each step produced: an issue URL, a
   commit ID or a file path.
2. Anything skipped or unanswered goes into the Now note's Open line. Never
   drop an item silently.
3. **Archive the chat**, only with `done`, only in Hermes, and only after
   everything above is finished:
   `hermes-chats archive -p <profile> "$HERMES_SESSION_ID"`. If `hermes-chats`
   isn't installed, give the session ID and tell the user to archive it.
   Never archive on a plain `/park`.

## The Now note

`$HOME/Documents/Obsidian Vault/004 Now.md` holds one `## <project>` section
for each parked project. Create it with a `# Now` heading if it is missing. It
is working memory, not a log: replace this project's section wholesale, never
append history, and leave other sections untouched.

```markdown
## ffscouter

- **Goal:** <what the user set out to do, in their words>
- **Done:** <what this session finished>
- **Next:** <the very next concrete action>
- **Open:** <blockers, undecided questions, skipped items; drop the line if none>
- **Repo:** `~/coding/torn/ffscouter` · branch `x` · #42
- **Session:** `<id>` "<title>" (`<resume command>`)
- **Parked:** 2026-10-17 14:30
```

- **Write the Goal in the user's words.** Quote or closely paraphrase what
  they asked for in this conversation. Never use the session title or your own
  summary of the work; those are what they can't interpret later.
- Next must be startable without rereading anything.
- Don't state beliefs as facts. If tests weren't run or a deploy wasn't
  checked, say so.
- Point to issues, ADRs, commits and files instead of restating them.
- No secrets. Keep the section to about eight lines.

If the vault isn't on this machine (a remote agent), skip the note and put its
content in the report instead.

## Report

Keep it to a few lines:

- **Resolved:** each comment, close and note change, with links.
- **Chosen:** what was done for each open item.
- **Left open:** what went into the Now note.
- The resume command, or that the chat was archived. In Claude Code, if the
  session has no `custom-title`, suggest `/rename <name>` (the ID in the note
  stays valid).
