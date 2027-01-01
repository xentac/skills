# Historic personal stats and the user log

## `/user/{id}/personalstats?stat=a,b&timestamp=T` (public key)

- Returns each counter **as it stood at the end of T's TCT day**. Each
  stat's own `timestamp` is the last day that counter changed.
- Uses on day d = read(midnight starting d) - read(midnight starting d-1).
- To cover a period of whole days, read at the midnight before its first
  day and at the midnight starting its last day (available once that day
  ends). Reading at the period's start time misses its first day; reading
  at the first midnight after it ends adds the next day.
- At most 10 stats for each request. A stat that didn't exist yet at T is left
  out of the answer (spec 6.28.0).
- The stat names include the battle stats (`strength`, `defense`, `speed`,
  `dexterity`, `totalstats`), the work stats (`manuallabor`, `intelligence`,
  `endurance`), and `networth` with its parts. Private stats, such as the battle
  stats, come only for the key's owner, with a Limited key or higher (spec
  6.28.0). How far back they go isn't measured.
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
