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

**Never commit or push without the owner's review.** Agents may edit files here (Hermes loads `skills/` directly),
but leave changes uncommitted. Before publishing, the owner runs `scripts/check-private.sh` (blocks private terms
listed in the git-ignored `.private-terms`, flags strategy-like wording) and reads the whole diff.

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
newest copy and when it was last checked. Run `scripts/snapshot.sh <skill>` to
refresh the sources listed in `snapshots/<skill>/sources.tsv`; use `--record`
for snapshots taken by hand.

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
4. Commit and push — skills.sh auto-indexes from the public GitHub repo.

## Version control

This repo uses [JJ (Jujutsu)](https://github.com/jj-vcs/jj) colocated with git. Use `jj` commands, not `git` directly.

Common workflow:

```bash
jj describe -m "commit message"   # describe the current working copy commit
jj new                            # start a new working copy on top
jj bookmark set main -r @-        # advance main to the described commit
jj git push --remote origin       # push to GitHub
```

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
