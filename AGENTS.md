# Agent Guide: xentac/skills

## This repo is public: what may go in it

Everything here is published to anyone who installs these skills. Skills hold **objective, verifiable facts**
that help anyone building many kinds of tools: API behaviour, field meanings, documented game mechanics,
measured mechanics with how they were measured. They never hold:

- **Strategy or tactics**: how a faction should fight, push, rotate, defend, use a weapon or item (for example
  needles or temporary items), chain, or time attacks; what works well in a war.
- **Preferences and judgements**: what the owner or a faction likes, rates, or does; advice phrased as "should",
  "best", "good play" unless it is a documented rule of the game or API, or advice published on the official wiki.
- **Techniques for large-scale data work**: how to collect, backfill, page through, or reconcile large amounts of
  Torn data (bulk log collection, call budgets, rebuilding reports from raw lists, statistical fits of game data).
  Ordinary API usage guidance is fine: auth, error handling, rate limits, "fetch logs before they expire".
- **Anything identifying**: faction names or IDs, player names or IDs (except public tool owners the docs name),
  war IDs, local paths, keys, or findings from a specific faction's private data.

When a fact was learned from private analysis, keep it only if it is a general property of the API or the game,
state it neutrally, and leave out what it was used for. Strategy and preferences belong in private skills
outside this repo.

**Agents never move `main` and never push any branch: only the owner publishes.** Agents may edit files here and
commit them to local topic branches (see "Version control"). Before promoting a branch to `main`, the owner reads the
whole diff. `just promote` runs `just check-private` first, which blocks private terms listed in the git-ignored
`.private-terms` and flags strategy-like wording.

This repo is a personal agent skills library distributed two ways:

- as a Claude Code plugin marketplace (`.claude-plugin/marketplace.json`, marketplace name `xentac`), where each plugin entry lists the skill directories it bundles;
- via the `skills` CLI: `npx skills add xentac/skills`.

## Structure

```
skills/
└── <skill-name>/
    ├── SKILL.md        ← required: frontmatter (name, description) + skill content
    └── *.md            ← optional reference files, installed alongside SKILL.md
```

Skills are discovered and installed by the `skills` CLI. Reference files in the skill directory are installed alongside `SKILL.md` and can be read by agents when needed.

## Snapshots

Dated raw copies of primary sources live at `snapshots/<skill>/<YYYY-MM-DD>/`
(never inside `skills/`, which ships to every consumer). Each
`snapshots/<skill>/index.tsv` records which dated directory holds each file's
newest copy and when it was last checked. Run `just snapshot <skill>` to
refresh the sources listed in `snapshots/<skill>/sources.tsv`; use
`just snapshot-record` for snapshots taken by hand.

## Adding a skill

1. Create `skills/<name>/SKILL.md` with frontmatter:
   ```markdown
   ---
   name: skill-name
   description: What this skill does
   ---

   Skill content here.
   ```
2. Add any reference files alongside it if the content warrants splitting.
3. Add the skill's directory to the `skills` list of a plugin entry in `.claude-plugin/marketplace.json` (or add a new plugin entry), then run `claude plugin validate .`.
4. Commit it to its own topic branch (see "Version control"). skills.sh indexes it once the owner pushes `main`.

## Version control

This repo uses [JJ (Jujutsu)](https://github.com/jj-vcs/jj) colocated with git. Use `jj` commands, not `git` directly.

This checkout is a **megamerge**: a merge commit whose parents are the unreleased `feat/` branches, with a working
copy `@` on top. Hermes loads `skills/` from it, so agents use every branch's edits at once, while the public gets
only `main`. The `megamerge` skill (`skills/megamerge/`) defines the workflow; this section has what an agent needs here.

- `feat/<topic>` is in the megamerge, waiting for the owner to promote it. Topics are named after their subject
  (`feat/torn-city`, `feat/workflow`).
- `agent/<topic>` is not in the megamerge: work from another workspace that the owner has not adopted, or a branch
  that was dropped.

**Keep this checkout on the megamerge.** Moving `@` elsewhere (`jj new main`, `jj edit <branch>`) removes the other
branches' skills from disk for every running agent. To work on one branch alone, use a separate workspace.

### Committing an edit (agents)

Work in your own workspace, not in this checkout. An edit made here is live for every running agent before the owner
has read it.

```bash
mkdir -p ../.workspaces
jj workspace add ../.workspaces/skills-<topic> --name <topic> -r megamerge
```

There, `just start` makes `agent/<topic>`. Show the owner the diff. `just adopt <topic>` is theirs, and puts it in the
megamerge. To build on a `feat/` branch, add `--on <that-topic>` before the paths. Edit this checkout only when the
owner asks for it.

Edits land in `@`. Move each one to the branch for its subject. Other chats may have edits in `@` too, so these
recipes take only the paths you name:

```bash
just add <topic> "<message>" <paths>      # a new commit on top of a branch
just squash <topic> <paths>               # fold into the branch's top commit
just squash <change-id> <paths>           # fold into an older commit on a branch
just start <topic> "<message>" <paths>    # a new branch on main: feat/ here, agent/ in another workspace
```

If the edits don't fit there, the recipe puts everything back and says why. `jj absorb <paths>` sends each edit to the
commit that last changed those lines, but it can split them between commits: run `jj undo` if it reports a conflict.

`just refresh` rebases the branches onto `main` and rebuilds the megamerge. Run it after `main` moves or after you
change branches by hand. It never pushes. Run `just drop` and `just adopt` only when the owner asks, because they
change which skills every running agent has.

### Releasing a branch (owner)

```bash
just promote <topic>...    # no topic: pick from a list
just drop <topic>          # take a branch out of the megamerge without releasing it
just adopt <topic>         # put an agent/ branch in the megamerge
```

`promote` runs `check-private` on every commit and lists them, then asks before it pushes `main`. Answer `d` to read
the whole diff first. If anything fails before the push, it puts the repo back.

### Changing the branch recipes

`branches.just` is a copy of `skills/megamerge/branches.just`. Change the skill's file and copy it here.
`just branches-diff` compares the two. The checks that only this repo has are in the `justfile`.

## Git / SSH

The repo remote is SSH (`git@github.com:xentac/skills.git`). SSH routes through GitHub's port-443 endpoint via the sandbox HTTP proxy. The config in `~/.ssh/config` handles this:

```
Host github.com
  HostName ssh.github.com
  Port 443
  ProxyCommand socat - PROXY:gateway.docker.internal:%h:%p,proxyport=3128
```

If `git push` fails with an authentication error, the GitHub token needs refreshing — see the `agent-sandbox-env` skill.

## Conventions

- Keep `SKILL.md` concise: detection/trigger conditions and routing to reference files.
- Put detailed how-to content in named reference files (`network-policy.md`, not `details.md`).
- When updating reference files, also make a minor touch to `SKILL.md` — the `skills` CLI hashes the whole skill folder, but `npx skills update` has a known bug (#484) where it may not detect changes; consumers should re-run `npx skills add xentac/skills -y` to update.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on `xentac/skills`, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root, created lazily. See `docs/agents/domain.md`.
