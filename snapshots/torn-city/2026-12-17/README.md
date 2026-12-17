# torn-city snapshot — 2026-12-17

Taken with `scripts/snapshot.sh torn-city`. The script fetches only the v2 spec.

## Files

| File | Source | Kind | Version | Upstream `Last-Modified` |
|---|---|---|---|---|
| `api-v2-openapi.json` | `https://www.torn.com/swagger/openapi.json` | raw | 6.28.0 | Tue, 15 Dec 2026 14:46:46 GMT |

## Mechanical diff: `api-v2-openapi.json` vs `../2026-12-02/`

Version **6.23.0 → 6.28.0**.

Added paths: `/company/incomechart`, `/forum/search`, `/torn/{ids}/itembonuses`, `/torn/itembonuses`, `/user/bloodtype`, `/user/playerlists`, `/user/referrals`

Removed paths: none.

## Diff narrative

### `api-v2-openapi.json`

The file grew from 1,747,883 to 1,793,275 bytes. `info.description` did
not change. Error codes stay 0 to 33. No path changed its `x-stability`
value; the seven new paths are all `Unstable`.

Deprecations, both removed on 1 June 2027:

- `/user/list` is now `deprecated: true`. It is replaced by
  `/user/playerlists`.
- `filters=idFilter` on attacks and revives is deprecated. It is replaced
  by the new `sortby` parameter (`ApiAttacksRevivesSortBy`, values
  `timestamp` (default) or `id`). With `sortby=id`, `from`/`to` are IDs
  instead of timestamps. The `idFilter` value is still in
  `ApiFiltersAttacksRevivesEnum`. `sortby` is added to `/user/attacks`,
  `/user/attacksfull`, `/user/revives`, `/user/revivesFull`,
  `/faction/attacks`, `/faction/attacksfull`, `/faction/revives`, and
  `/faction/revivesFull`.

New paths:

- `/company/incomechart` (limited key, company director only) returns
  daily income and per-stock income and amount. `cat` is `month`
  (default) or `full`. Totals cover the returned days.
- `/forum/search` (public key) searches the public forum categories, 20
  posts per page, newest first. `name` is the search text (`+word`,
  `-word`, and quoted phrases work), `target` limits it to one player ID,
  `cat` to one forum category ID. `filters` is `all` (default), `titles`,
  `original_posts`, `replies`, or `polls`. Pages use an opaque `cursor`
  through the `_metadata` `prev`/`next` links; `total` is counted on the
  first page. It is standalone and limited to 20 searches per minute per
  player (error 5).
- `/torn/itembonuses` and `/torn/{ids}/itembonuses` (public key) list
  weapon and armor bonuses: `id`, `name`, `description`, `type` (`Weapon`
  or `Armor`), and `items`. For weapons, `items` lists the weapons that can
  roll the bonus or always have it.
- `/user/bloodtype` (minimal key) returns the blood type, its blood bag
  item, and the compatible bags.
- `/user/playerlists` (limited key) returns the friends, enemies, targets,
  ignored, or ignoredby list (`cat` is required). `limit` is at most 50,
  sorted ascending by default. `description` is filled only for Full keys
  and Custom keys with sensitive data, and never for the ignore lists.
- `/user/referrals` (minimal key) lists referred players, highest level
  first, with `signed_up` and `last_action`.

Pagination:

- `/faction/news` adds the `nanostamp` cursor and now returns
  `FactionNewsResponse`, whose `_metadata` carries `nanostamp`. Its
  description says that `from`/`to` have one-second resolution, so page
  with `nanostamp` (sent without `to`) to avoid gaps and repeats. The
  `ApiNanostamp` wording changes from logs to entries in general.

Other behavior changes:

- `/faction/crimes` and the `/faction` root add `sortby`
  (`created_at`, `executed_at`, `ready_at`, `expired_at`). Without it,
  the field still depends on the category.
- `/torn/{stockId}/stocks` adds `cat` (`hour` (default), `day`, `week`,
  `month`, `year`, `full`) for the period of `chart.history`.
- `/user/search` is limited to 20 searches per minute per player (error
  5). Its filters add `isOkay` and `notIsOkay`.
- `/racing/races`: official races are listed only once they have started.

Schema changes:

- `KeyLogResponse` log entries add required `parameters` (a list of
  `{name, value}`, names from the new `KeyLogParameterNameEnum`, which
  includes `log`, `target`, `from`, `to`, `cat` and others) and
  `is_cached` (boolean).
- `FactionCrimeRewardItem` adds required `uids`.
  `FactionCrimeRewardPayout` adds required `amount` (total money split
  between participants, null if the rewards included items).
  `FactionCrimeUser` adds required `name`.
- Selection name enums add `incomechart` (company), `search` (forum),
  `itembonuses` (torn), and `bloodtype`, `playerlists`, `referrals`
  (user).

### Not stored again

`api-v1-docs.html` and `wiki-api-page.html` need a manual fetch. Nobody
fetched them in this run, so their `last_checked` dates stay the same.
