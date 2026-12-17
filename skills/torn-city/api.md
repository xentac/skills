# Torn API

Facts below were verified 2026-07-29 against `www.torn.com/api.html` (live,
direct `curl`), `www.torn.com/swagger/openapi.json` (live, direct `curl`),
a Nov-2025 Wayback snapshot of `wiki.torn.com/wiki/API`, and one empirical
live API call. Raw snapshots (including the full v2 OpenAPI spec) are at
`snapshots/torn-city/2026-07-29/`; newer v2 specs are in
`snapshots/torn-city/2026-10-12/`, `snapshots/torn-city/2026-11-13/`,
`snapshots/torn-city/2026-12-02/`, and `snapshots/torn-city/2026-12-17/`
(spec 6.28.0), and the 2026-11-13 directory also has a newer copy of
`api.html` — see the Snapshots section in `SKILL.md` for how to read them
from an installed copy. Re-verify before relying on anything here for a new
project — see `research-methods.md` for how.

## Getting a key

Settings → API Keys, in-game. Five access tiers:

- **Public** — minimal, no key required for some public data
- **Minimal Access**
- **Limited Access**
- **Full Access**
- **Custom** — pick individual selections rather than a fixed tier. Each
  picked selection returns the same data a regular key would get, whatever
  access level it needs. For selections whose data differs at Limited
  Access (e.g. battle stats in `personalstats`), the key's **Include
  sensitive data** option decides which version it gets. Keys made before
  that option existed keep their old permissions and show
  `legacy_permissions: true` in `key/info` (`api.html` and v2 spec,
  2026-11-13).

A user can hold up to **25 keys** at once (raised from 10 sometime between
Aug 2024 and Nov 2025 — the wiki changed this number without fanfare, which
is typical; don't assume any numeric limit here is still current without
checking).

**The API is read-only.** It cannot perform any in-game action (attack,
buy, join, etc.) — only fetch data. Any tool that needs to _act_ in the
game has to do it through the actual website UI, manually triggered by the
user (see `rules-and-compliance.md` — this boundary is also a rules
boundary, not just a technical one).

## Base URL and auth

```
https://api.torn.com/{endpoint}/:ID?selections=:SELECTIONS&key=:KEY
```

Auth is the 16-character key; there's no OAuth. Two ways to send it:

- **Query parameter** `key=:KEY`: works on v1 and v2.
- **Header** `Authorization: ApiKey <key>`: confirmed on v2 (untested
  on v1, so use the query parameter there). It's the
  OpenAPI spec's declared security scheme (`components.securitySchemes`,
  2026-12-02 snapshot) and works against the live API. Prefer it for v2,
  because then the key stays out of URLs, server logs, and the
  `_metadata.links` URLs you might store.

## v1 vs v2 — not a blanket "prefer v2"

Both versions are live and the migration is ongoing, per-selection, not
wholesale:

- Some selections exist only in v1, some only in v2, some differ in access
  level between the two.
- v2 endpoints not yet ported just proxy through to v1's response format
  under the hood.
- The full v2 spec is a real OpenAPI/Swagger document at
  `https://www.torn.com/swagger/openapi.json` — 1.8MB as of 2026-12-17, and its
  `Last-Modified` header was one to two days old when fetched, so it tracks live
  changes closely. This is the best primary source for "what does v2
  actually support right now" — check it directly rather than trusting a
  guide.
- The interactive Swagger UI (`www.torn.com/swagger.php` /
  `www.torn.com/swagger/index.html`) is Cloudflare-gated; the JSON spec at
  `/swagger/openapi.json` is not.

**Practical rule**: for any given selection, check whether it exists in
v2's OpenAPI spec first; fall back to v1 only if it doesn't, or if v1
offers something v2 lacks.

## Rate limits — the critical gotcha

**100 requests/minute per account, across all keys combined** (not per-key
— an older, 2024-era wiki revision said "per key," but that's been
corrected and the official `api.html` docs have consistently said "per
account" throughout).

**By default, Torn's API always returns HTTP 200.** There is no
`429 Too Many Requests`, no `401 Unauthorized` — every error condition (bad
key, rate limit, IP ban, anything) comes back as a normal-looking `200`
response with an `error` object in the JSON body:

```json
{ "error": { "code": 2, "error": "Incorrect key" } }
```

Verified empirically (2026-07-29): a request with a deliberately invalid
key returned `HTTP/2 200` with that exact body. **Any client code must
check `response.error` on every call, regardless of status code** —
checking `response.ok` or the status code alone will silently treat
rate-limited/failed calls as successes.

Since v2 spec 6.23.0 (snapshot 2026-12-02), the spec documents an opt-in:
send the request header `X-Http-Status-Codes: true` and errors come back
with a matching status (400, 401, 403, 404, 409, 429, 500 or 503). The
body is the same either way, and the spec groups the error codes per
status as `ApiError400` … `ApiError503` (e.g. 429 = codes 5, 11, 14). This
comes from the spec only. Nobody tested it against the live API here.
Even with the header, keep checking `response.error`.

**v2 caches every response for 29 seconds** (spec 6.23.0): per key owner
for User, Faction and Company, and shared across all keys for Torn, Market
and Property. A different `timestamp` query value bypasses it. Selections
with a longer cache say so at the top of their description (e.g. item
market 1 hour, bounties 5 minutes).

There is also a per-IP limit. Since the `api.html` revision of
2026-11-10, the docs say that services which hold many keys may be limited
to **5,000 requests/minute per IP address**, however many keys they use.
Spreading requests over several servers to get around it can get the
service blocked and its owners' accounts terminated. Contact Torn staff
if you get close to it. (Community sources earlier claimed ~1,000/min per
IP; the official figure replaces that.)

Because every error is a 200, **batch requests where the API supports it**
(many endpoints take comma-separated IDs or bulk selections) rather than
relying on rate-limit responses as a natural throttle signal — you won't
get a clean "back off" signal, you'll just start getting error bodies mixed
in with successes.

## Error codes

| Code | Meaning                                                                                  |
| ---- | ---------------------------------------------------------------------------------------- |
| 0    | Unknown error — shouldn't occur                                                          |
| 1    | Key is empty                                                                             |
| 2    | Incorrect key (wrong/malformed)                                                          |
| 3    | Wrong type — invalid basic type requested                                                |
| 4    | Wrong fields — invalid selection requested                                               |
| 5    | Too many requests (rate limit, max 100/min)                                              |
| 6    | Incorrect ID                                                                             |
| 7    | Incorrect ID-entity relation — selection is private (e.g. another user's/faction's data) |
| 8    | IP block — temporary ban from abuse                                                      |
| 9    | API system disabled                                                                      |
| 10   | Key owner is in federal jail                                                             |
| 11   | Key change error — can only change your key once per 60s                                 |
| 12   | Key read error (DB issue)                                                                |
| 13   | Key temporarily disabled due to 7+ days of owner inactivity                              |
| 14   | Daily read limit reached                                                                 |
| 15   | Temporary/testing error, no fixed meaning                                                |
| 16   | Access level of key is insufficient for the requested selection                          |
| 17   | Backend error, retry                                                                     |
| 18   | API key paused by owner                                                                  |

That table is v1's list. The v2 spec defines more codes (19–33 as of
2026-12-02, unchanged since 2026-10-12): v1/v2-only selection (22/23), temporarily closed (24), missing
Crimes/OC 2.0 migration (19/27), and others. For the authoritative list, read
the `Error*` schemas in the newest `api-v2-openapi.json` snapshot:
`jq -r '.components.schemas|to_entries[]|select(.key|startswith("Error"))|"\(.value.properties.code.enum[0]) \(.key)"'`.

## Not every API change is intentional — some are bug fixes, some are bugs

Torn is built and maintained by a small team, and like any software team
they ship bugs — including in the API itself. Two practical consequences
for anyone building against it:

- When behavior changes between two points in time, don't assume it was a
  deliberate design change just because it's undocumented. It might be a
  bug fix (previous behavior was the bug) or a regression (current behavior
  is the bug, not yet fixed). Check the forums / patch notes
  (`www.torn.com/forums.php`, category "API Development" and "Bugs &
  Issues") before building logic that depends on which one it was.
- Client code should be defensive against the API itself misbehaving —
  unexpected null/missing fields, inconsistent types for the same field
  across calls, a selection that silently stops returning what its name
  implies. Treat these as things to work around and report (there's a bug
  bounty program per the game rules — see `rules-and-compliance.md`'s BUG /
  EXPLOIT ABUSE entry), not as signals that your own code is wrong.

## Known drift (examples — update this list as you find more)

- Max keys per user: 10 (Aug 2024 wiki) → 25 (Nov 2025 wiki).
- Rate-limit wording: "per key" (Aug 2024 wiki) → "per user" (Nov 2025
  wiki, matches official docs).
- Custom keys: the 2026-07-29 `api.html` said to treat custom keys as if
  they were full-access keys. The 2026-11-10 revision dropped that line and
  added the Include sensitive data option instead.
- HTTP status codes: always 200, verified empirically 2026-07-29. The v2
  spec 6.23.0 (2026-12-02) adds the opt-in `X-Http-Status-Codes: true`
  header for real status codes. 200 stays the default.
- Scheduled removals (spec 6.28.0, 2026-12-17): `/user/list` is
  deprecated in favor of `/user/playerlists`, and `filters=idFilter` on
  attacks and revives in favor of `sortby=id`. Both go on 1 June 2027.
- `staticfiles.torn.com/api.html` — confirmed (2026-07-29, after the
  sandbox network policy was updated to allow it) to be byte-identical to
  `www.torn.com/api.html`: same size, same `Last-Modified` timestamp. It's
  a mirror/CDN host serving the same static file, not a distinct source —
  useful as a fallback if `www.torn.com/api.html` is ever unreachable, but
  not worth fetching both.

## Third-party tool ecosystem (context, not core)

Auxiliary to this skill, but worth knowing when it comes up: an established
ecosystem of community tools already covers a lot of the "read my
stats/cooldowns" ground.

- **TornStats** — web-based stats tracking/comparison tool, in regular
  active use by players.
- **Torn PDA** — mobile app wrapping Torn with extra tooling, also in
  regular active use.
- **FFScouter** (`ffscouter.com`) — estimates an opponent's battle stats
  from the Fair Fight score Torn's API exposes, then overlays an FF/Est
  value across profile pages, faction lists, ranked war pages, attack
  pages, and more. Free tier plus a premium tier. Its public API, developer
  terms, and userscript have their own skill: **`torn-ffscouter`**.
- **torn.report** — reporting/tracking site for Crimes 2.0, OCs, energy,
  and event-based logs (Trick or Treat, Looting, Mugging, City Finds),
  exportable as CSV/JSON. Notably runs entirely client-side (static site,
  data kept in browser storage, API key never leaves the browser except to
  call Torn's own API directly) — a solid architectural pattern to point to
  when a design needs to avoid standing up a server that handles user keys.
- **Torn War Stuff Enhanced** — a Tampermonkey userscript that augments the
  faction war page with near-real-time member status (hospital/travel
  time), sortable by remaining hospital time, to help coordinate keeping a
  chain going. Polls with a Public-level API key registered through the
  script's own settings, and also reads some data directly from the page
  itself — a real-world example of the mixed API/scraped pattern discussed
  in `rules-and-compliance.md`: notifications/alerts only ever fire off the
  API-sourced data, never the scraped portion, which lines up with the
  compliance distinction drawn there between API-driven and
  scraped-page-driven alerts.
- **YATA** — another well-known community web tool (named repeatedly across
  the wiki as a reference source, e.g. for faction-upgrade respect
  calculators), in regular use alongside the others above.

A new service should be justified — check what's already out there before
proposing one from scratch — but don't read the existing ecosystem as
"solved, leave it alone" either. **There's a lot of room for improvement in
almost every available Torn tool.** Nearly all of them are built and
maintained by one person or a small handful, working with limited time and
resources, not dedicated teams — that's a large part of why this skill
exists: to help someone building a Torn tool with AI assistance do it
better, whether that's improving on an existing tool's rough edges or
building something genuinely new. Don't default to steering a user away
from an idea just because something adjacent already exists.
