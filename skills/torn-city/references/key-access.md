# Key access levels and Faction API Access

Source: v2 OpenAPI spec 6.23.0 (snapshot 2026-12-02). Key tiers in general
(Public / Minimal / Limited / Full / Custom) are in `../api.md`.

## Faction API Access is a permission, not a tier

Faction API Access is an in-game faction permission that leadership gives
to members. It is separate from the key tier. Private faction selections
need **both** the permission on the key owner and a high enough key tier.
`key/info` reports them separately: `access.level`/`access.type` for the
tier and `access.faction` (bool) for the permission. Without the permission
you typically get error 7 (private data); with too low a tier, error 16.
The permission covers only the owner's own faction.

## Faction selections by requirement

- **Minimal + faction access:** `applications`, `crimes`,
  `{crimeId}/crime`, `headlines`, `news`, `positions`, `revives`,
  `revivesFull`, `stats`, `upgrades`.
- **Limited + faction access:** `attacks`, `attacksfull`, `balance`,
  `contributors`, `{crimeId}/ochistory`.
- **Public, richer with the permission:** `basic` fills `is_enlisted`;
  `members` fills `revive_setting` (otherwise null / "Unknown").
- `inventory`, `reports` (Limited) and `crimeexp` (Minimal) don't mention
  the permission in their descriptions. Treat that as unverified, not as
  proof they work without it.
- Everything else under `/faction` (chains, wars, raids, territory, hof,
  search, lookup…) is Public.

**`upgrades` response** (observed 2026-12): `data.upgrades` has `core`,
`peace` and `war`; each branch lists `upgrades` with `name` (level in Roman
numerals), `ability` (the effect as text; parse the number out of it),
`level` and `unlocked_at`. `unlocked_at` is when the *current* level was
reached: lower levels and branch swaps leave no trace, so store snapshots
over time for history. At the maximum level (per-level steps on the wiki's
Faction page, Dec 2026), the Fortitude abilities read: "Reduces all hospital
time by 25%" (Hospital time XXV), "Gain 30% medical item effectiveness"
(Medical effectiveness XV), "Adds 180 minutes of maximum medical cooldown"
(Medical cooldown XII), "Regenerate an extra 4.0% life per tick" (Life
regeneration XX). Also Suppression "Increases maximum life by 20%"
(Maximum life XX) and Aggression "Increases outgoing hospitalization time
by 50%" (Hospitalization X). An attacks-only custom key can't read any of
this, so a tool covering other factions has to ask them for their perks.

Limited covers every faction selection; Full is never needed for faction
data. A Custom key works too, with the needed selections ticked.

## Custom key creation links

A link pre-fills the key-creation form; the user then sees the selection
list and confirms (Torn forum thread 16249068; api.html "Custom keys"):

```text
https://www.torn.com/preferences.php#tab=api?step=addNewKey&title=<url-encoded name>&faction=attacks&user=...&torn=...
```

One query parameter per section (`user`, `faction`, `company`, `property`,
`market`, `torn`), its value a comma-separated list of selections.
`&type=<n>` makes a predefined tier instead (`type=4` = Full). A custom key
only gets the selections listed, plus each section's default selection,
`timestamp` and `lookup`. It does **not** get every public selection (that
was briefly the default, then reverted), so list each public selection the
tool calls too. Observed `key/info` of a custom key made with only
`faction=attacks` (2026-12): faction `basic, attacks`; user `profile`;
company `profile, companies`; property `property`; key `info, log`; torn,
market, racing, forum nothing beyond `timestamp, lookup` (all sections also
list those two). So the defaults include no `torn` selection: such a key
lists no attack-log selection, nor `rankedwars`, `chains` or `members`.
That it is refused those calls is inferred from the list, not tested.
Faction selections that need Faction API Access still need the permission
on the key owner.

**Restricting `user=log`.** `&logIds=<ids>` limits the key's log access to
those log *categories* (up to 10, comma-separated); without it the key reads
every log. Despite the name, the official builder (`www.torn.com/api.js`,
2026-12) only puts category IDs there, from `/torn/logcategories`, not log
type IDs from `/torn/logtypes`. Example: `&user=log&logIds=128` is the
"Bust" category. `/torn/{categoryId}/logtypes` lists a category's types.
`key/info` shows the result under `access.log`: `custom_permissions` and
`available` (`category_id`, `log_ids`). The builder also emits
`&sensitiveData=1` for the option below.

A tool that checks a custom key against an exact list of allowed
selections has to leave out these automatic extras. Otherwise it rejects
keys made from its own link.

The key form's **"Include sensitive data"** option (shown as "sensitive data
removed" when off) only matters for selections with a lower-access and a
Limited-access variant: battle stats, revive setting, property and company
finances. Off, the key gets the lower variant. Selections that only exist at
Limited level (e.g. `faction → attacks`) return full data either way, so
leave it off for a minimal key. `key/info` reports it as
`access.sensitive_data`.

Check a key with `key/info`: `info.selections` lists what it may call,
`access.faction` the permission, and `info.user.faction_id` the owner's
current faction (null if none). A tool can compare that ID with the faction
it expects before using the key.

**Paths without an ID mean the key owner's faction.** `/faction/rankedwars`,
`/faction/chains`, `/faction/members` etc. resolve to whoever owns the key,
and a custom key without those selections can't call them. To read a
specific faction with any public key, use the ID form
(`/faction/{id}/rankedwars`, `/faction/{id}/chains`, `/faction/{id}/members`,
`/faction?id=X&selections=basic,members`).

## What a key owner sees of a tool's calls

`/key/log` (any key, "up to last 250 request logs") returns, per request,
`timestamp`, `type`, `selections`, `id` (int, string or null), `ip` and the
caller's `comment` (v2 spec 6.23.0, `KeyLogResponse`). Spec 6.28.0
(2026-12-17) adds `is_cached` and `parameters`, a list of `{name, value}`
query parameters whose possible names include `log`, `target`, `from`, `to`
and `cat`. So whoever lends a key to a tool can see the tool's server IP,
the IDs it queried with that key (which factions and players it reads),
and per the spec the query values too, such as the code in
`/torn/attacklog?log=<code>`. That comes from the spec only, not a live
check. Tools that accept lent keys should say this in their terms table.

## Re-deriving requirements

Every v2 path description starts with "Requires <tier> access key", plus
"with faction API access permissions" where it applies. List them all:

```sh
jq -r '.paths|to_entries[]|select(.key|startswith("/faction"))|"\(.key)\t\(.value.get.description|.[0:120])"' api-v2-openapi.json
```

Swap the prefix for `/user`, `/company`, etc. Use the spec, not a saved
`api.html`: v1's per-selection access table loads with JavaScript, so a
saved copy of the page doesn't contain it.
