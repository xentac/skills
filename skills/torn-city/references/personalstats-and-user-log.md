# Historic personal stats and the user log

## `/user/{id}/personalstats?stat=a,b&timestamp=T` (public key)

- Returns each counter **as it stood at the end of T's TCT day**. Each
  stat's own `timestamp` is the last day that counter changed.
- Uses on day d = read(midnight starting d) - read(midnight starting d-1).
- To cover a period of whole days, read at the midnight before its first
  day and at the midnight starting its last day (available once that day
  ends). Reading at the period's start time misses its first day; reading
  at the first midnight after it ends adds the next day.
- `consumablesused` = candy + alcohol + energy drinks.
- Some stat names that look personal are faction-only
  (`FactionStatEnum`, e.g. `medicalcooldownused`); check
  `PersonalStatsStatName` in the v2 spec before requesting one.

## `/user/log` (full key)

- Pages newest first; follow `_metadata.links.prev` for older entries. It
  is null when the filter is exhausted.
- Fix the first page's `to` and then only follow `prev`: events created
  during the download then can't shift the pages.
- Filter by `cat` (log category). Log types
  (`/torn/logtypes`) carry no category, and categories overlap (the
  consumable category also holds every alcohol and energy-drink entry), so
  dedupe on entry ID when combining categories.
- Item-use entries have no quantity field: one entry per item used.
  `data` holds the item and its effects (e.g. life increased, hospital
  time decreased).
