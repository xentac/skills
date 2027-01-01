---
name: torn-city
description:
  Reference for Torn City (torn.com), a text-based browser MMO running
  since 2004 — its API, game mechanics, and rules governing third-party
  tools. Use whenever Torn City, torn.com, or the Torn API is mentioned, or
  when writing/debugging code, scripts, or tools that read Torn data.
---

# Torn City

Torn City is a long-running (since Nov 2004), continuously-evolving browser
MMO. Both its game mechanics and its API change over patches, so treat
specific numbers/behaviors as a snapshot in time, not a permanent fact —
this skill records fetch dates and known drift so guidance can be checked
against how current it actually is. Dated raw copies of primary sources are
readable from any install — see Snapshots below. See `research-methods.md`
for how to re-verify anything here.

## Compliance comes first

**Before proposing or writing any script, extension, bot, or automation
that touches Torn**, read `rules-and-compliance.md`. Torn's Scripting Abuse
rule carries a game ban and was recently tightened to explicitly prohibit
tools that watch unfocused pages and generate alerts —a very common pattern
for "helpful" Torn tools (notifiers, background trackers). Flag this risk
proactively any time a design leans toward background polling, scheduled
non-API requests, or cross-window notifications, rather than waiting to be
asked.

**Never drive torn.com with browser automation yourself** (Claude in
Chrome, Playwright, computer-use, etc.) — an agent loading or reading Torn
pages is itself a Scripting Abuse violation against the user's account.
When something can only be learned from the live site, write a console
snippet for the user to run on a page they've loaded themselves and have
them paste the results back — see the AI agents section of
`rules-and-compliance.md`.

## Updating this skill

This skill is published. Before editing it, read the "This repo is public"
policy in the repo's `AGENTS.md`: only objective, sourced facts and
ordinary API usage guidance; no strategy, preferences, identifying data, or
large-scale data techniques (those go in a private skill). It also says how
to commit an edit; only the owner publishes.

## Routing

- **Writing or debugging code against the Torn API** (auth, rate limits,
  v1/v2, error handling) → `api.md`
- **Scripts that read a Torn page or its WebSocket, open Torn pages, or use
  iframes** (what counts as focused, one action per request) →
  `references/focus-sockets-and-iframes.md`
- **Which key tier a selection needs, or what the Faction API Access
  permission unlocks** → `references/key-access.md`
- **Historic personal stats (which day a `timestamp` read covers) or
  paging the user log** → `references/personalstats-and-user-log.md`
- **Faction attack lists, attack logs, chains, group attacks** (shared
  logs, log expiry and error 28, header auth, reading the response `$ref`,
  distraction levels, aggressive actions, the chain timer, which hits count
  for a ranked war score) → `attacks-and-logs.md`
- **Ranked war reports, lists of wars, the score over time, or how rewards
  and caches are given** (what the report has and lacks, which time the list
  filters by, weights instead of market prices) →
  `references/ranked-war-reports.md`
- **Forum threads, posts and forum search** (`from`/`to` and the paging links
  use different times, so the links skip threads; `offset` rules) →
  `references/forum-api.md`
- **Races** (when a driver finished or crashed, why `schedule.end` isn't the
  finish time, response size) → `references/races.md`
- **Fetching wiki.torn.com, rules.php, or other torn.com pages for
  research** (most are Cloudflare-gated) → `research-methods.md`
- **Game mechanics questions** — energy/nerve/happy/life, battle stats,
  gym, attacking, cooldowns, crimes, Organized Crime 2.0, factions, warfare
  (ranked war/raid/territory), jail, hospital → `game-mechanics.md`
- **Userscripts, extensions, or injected CSS that depend on page width**
  — the three fixed layouts (976 / 784 / 386px) and the breakpoints between
  them → `page-layout.md`
- **Torn's rules in general**, not just scripting →
  `rules-and-compliance.md`
- **Third-party tool ecosystem** (what's already out there, described
  neutrally — not tied to any particular developer) → `api.md`. Services
  with their own skill: FF Scouter → `torn-ffscouter`

## Snapshots

Dated raw copies of primary sources (API docs incl. the full v2 OpenAPI
spec, rules text, wiki pages, layout measurements) live in the `xentac/skills`
repo under `snapshots/torn-city/<YYYY-MM-DD>/`, each with a `README.md`
giving source, fetch method, and observed diffs. **Check these before
re-fetching from torn.com**.

Start from `index.tsv`, which has one row per file: `stored_in` (the dated
directory holding its newest copy — unchanged files aren't re-stored, so
don't guess from the newest directory), `last_checked` (when it was last
confirmed unchanged upstream), `version` (spec version, where there is one),
and the upstream `Last-Modified`. Read it, then the file, in this order:

1. **Local:** `../../snapshots/torn-city/index.tsv`, then
   `../../snapshots/torn-city/<stored_in>/<file>`, relative to this skill's
   base directory. Present in the source repo and in Claude Code plugin
   installs (the plugin cache holds the whole repo).
2. **GitHub:** absent in `npx skills add` installs (only this skill folder
   is copied). The repo is public, so read them remotely:
   `curl -s https://raw.githubusercontent.com/xentac/skills/main/snapshots/torn-city/index.tsv`,
   then the same base URL with `/<stored_in>/<file>`.
3. **Live source** only if no snapshot covers it or `last_checked` is too
   stale for the question — see `research-methods.md`.

Cite the `stored_in` date (and `last_checked`, if newer) when citing a
snapshot. `api-v2-openapi.json` is ~1.8MB — query it with `jq` (e.g.
`jq '.paths | keys'`, `jq '.paths["/user/basic"]'`) rather than
reading it whole.

Never put snapshots inside `skills/torn-city/`: the `skills add` CLI copies
skill directories recursively with no size filter, so they'd ship to every
consumer. To add one, see "Snapshotting for change-tracking" in
`research-methods.md`. After `just snapshot` runs (torn-city or
torn-ffscouter), finish it with `references/snapshot-maintenance.md`: jj
file-size limit, data checks, the diff narrative, and skill updates.
