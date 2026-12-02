# torn-city snapshot — 2026-12-02

Taken with `scripts/snapshot.sh torn-city`. The script fetches only the v2 spec.

## Files

| File | Source | Kind | Version | Upstream `Last-Modified` |
|---|---|---|---|---|
| `api-v2-openapi.json` | `https://www.torn.com/swagger/openapi.json` | raw | 6.23.0 | Tue, 01 Dec 2026 15:17:33 GMT |

## Mechanical diff: `api-v2-openapi.json` vs `../2026-11-13/`

Version **6.16.0 → 6.23.0**.

Added paths: `/faction/{crimeId}/ochistory`, `/market/{id}/itemhistory`, `/market/pointshistory`, `/torn/rankedwartemplates`, `/user/auctionhouse`, `/user/bazaar`, `/user/criminalrecord`, `/user/display`, `/user/{id}/criminalrecord`, `/user/{id}/display`

Removed paths: none.

## Diff narrative

### `api-v2-openapi.json`

The file grew from about 1.4MB to about 1.7MB. Most of the growth is typed
error responses.

HTTP status codes:

- The `info.description` adds a new rule. Errors still come back with
  status 200 by default. If you send the header `X-Http-Status-Codes: true`,
  you get the matching status instead: 400, 401, 403, 404, 409, 429, 500,
  or 503. The body is the same either way.
- Each path now lists these eight responses. They point to the new
  `components.responses` entries `Error400` to `Error503`.
- The new schemas `ApiError400` to `ApiError503` group the existing error
  schemas by status. For example, `ApiError429` holds codes 5, 11, and 14.
  Every path lists every group, because a request with several selections
  can fail in any of them.

Caching:

- The `info.description` now says that every response is cached for 29
  seconds. The cache is per key owner for User, Faction, and Company, and
  shared by all keys for Torn, Market, and Property. A different
  `timestamp` value skips the cache.
- Path descriptions now state their cache time: 1 hour for item market,
  properties, rentals, and company lists. 5 minutes for bounties. 15
  minutes for `/user/networth` and for ongoing auction house listings.
- `/user/newmessages` no longer says that it is cached for 1 hour.

New paths, all `Unstable`:

- `/faction/{crimeId}/ochistory` (limited key, faction API access) returns
  the event log of one organized crime of your faction. It holds the
  latest 500 entries, newest first. The `details` object depends on
  `action`, for example `Joined`, `ItemUsed`, or `PayoutReceived`.
- `/market/{id}/itemhistory` and `/market/pointshistory` (public key)
  return the daily average price and circulation. `price` is null on days
  with no sales. They use the new parameter `ApiLimit1000Default100`.
- `/torn/rankedwartemplates` (public key) lists the ranked war modes and
  rules. Ranked war objects add a required `template` with `mode` and
  `rules`.
- `/user/auctionhouse` and `/user/bazaar` need a Limited, Full, or Custom
  key with sensitive data enabled.
- `/user/criminalrecord`, `/user/{id}/criminalrecord`, `/user/display`, and
  `/user/{id}/display` take a public key. The criminal record has a `v1`
  and a `v2` shape. Players who did not migrate to Crimes 2.0 get `v1`.

Before 6.23.0, `bazaar`, `criminalrecord`, `display`, and `networth` fell
back to API v1. That note is gone. `networth` already had a v2 path.

Key level changes:

- `/user/revives`, `/user/revivesFull`, `/faction/revives`, and
  `/faction/revivesFull` go from limited to minimal key.
- `/torn/halloween` goes from minimal to public key.
- `/user/gym`, `/user/itemmods`, and `/user/perks` change their key
  parameter from public to minimal. Their descriptions already said
  minimal key, so this is a spec fix, not an access change.

Other behavior changes:

- `/user/inventory`: `cat` is now required.
- `/user/honors` and `/user/medals` add a `cat` parameter. With a category
  other than `all`, they return every honor or medal in it, with
  `is_unlocked` and `progress`. The `latest` category returns the 36 newest
  honors or the 30 newest medals. Detailed medals need a minimal key.
- `/market/auctionhouse` and `/market/{id}/auctionhouse` add `cat`
  (`complete` or `ongoing`). Ongoing listings are delayed, and the response
  adds `auctionhouse_timestamp` and `auctionhouse_delay` for them.
- `/racing/races`: the `available` category returns only custom races.

Enum and schema fixes:

- `FactionSelectionName` fixes `dirtbombs` to `dirtybombs` and adds
  `inventory`, `ochistory`, and `warfare`. It drops `search`.
- `UserSelectionName` drops `factionbalance`, `itemmod`, and `snapshot`. It
  adds `auctionhouse`, `itemmods`, `organizedcrimes`, and `virus`. The
  schemas `UserFactionBalance` and `UserFactionBalanceResponse` are gone.
  The `search` and `snapshot` paths still exist.
- `CompanySelectionName` drops `snapshot`.
- `FactionTerritoryWarsCategoryEnum` fixes `finsihed` to `finished`.
- `UserCrimeDetailsBootlegging` lists `dvds_copied` as required instead of
  `dvd_copies`. The property was already named `dvds_copied`.
- `TornHeadline` adds `start_at`, `end_at`, and `has_countdown`.
- `UserTrade` and `TornHalloweenUpgrade` no longer list `items` and
  `type` as required. Neither schema had these properties.
- `UserPropertyDetailsExtendedWithRent` removes the `status` property.

Not changed: error codes stay 0 to 33. No path changed its `x-stability`
value. `/faction/warfare` is still deprecated.

### Not stored again

`api-v1-docs.html` and `wiki-api-page.html` need a manual fetch. Nobody
fetched them in this run, so their `last_checked` dates stay the same.
