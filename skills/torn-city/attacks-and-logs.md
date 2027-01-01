# Faction attacks, attack logs and chains (v2)

Checked against the live API and the 2026-12-02 spec snapshot in Dec 2026.
Re-verify before you build on any of the numbers.

## Auth and schema reading

- **Send the key in a header** (`Authorization: ApiKey <key>`), so it never
  appears in URLs, logs, or the `_metadata.links` you store. See `api.md`.
- **Follow the response `$ref`; don't pick a schema by name.** Similar
  names differ: `/faction/rankedwars` items are `FactionRankedWarDetails`,
  where the ID field is `id`, not `FactionRankedWar`, which uses `war_id`.
  Resolve `.paths[p].get.responses["200"]...schema["$ref"]` and then the
  item `$ref`. Check field names against one saved live response before
  building on them.
- `end` is `0`, not null, while a ranked war is live.

## Attack lists: `/v2/faction/attacks`

Needs a Limited key with faction API access.

- Returns both directions unless you pass `filters`. Use `limit=100`.
- The `from`/`to` time filter and the sort order both use `ended`, not
  `started`. Paging by timestamp repeats about one row per page at the
  boundaries.
- Page by ID instead. Attack IDs follow `started` exactly. With
  `filters=idFilter`, `from`/`to` are attack IDs and `from` is inclusive,
  so remove duplicates by `id`. ID-filtered pages come back sorted by ID.
- Spec 6.28.0 (2026-12-17) deprecates `filters=idFilter`, to be removed on
  1 June 2027, and replaces it with `sortby=id` (default `timestamp`),
  which also makes `from`/`to` IDs. The ID-paging behavior above was
  observed with `idFilter`; `sortby=id` hasn't been checked live here.
- **Edge case:** ID-filtered pages can omit a few attacks that ended in a
  ranked war's first ~10 minutes (both directions). Time-filtered pages
  over the same window return them.
- Old lists stay available: lists from more than 11 months back were
  still served.
- `attacker` is `null` for stealthed incoming attackers. In the attack
  log, the faction's own stealthed hits also show `attacker: null`.
- `chain` is the faction's own chain count, set only on its counted
  outgoing hits (Attacked, Hospitalized, Mugged). It's `0` otherwise,
  including on every incoming attack, so the opponent's count isn't
  exposed. The spec says `null` from 2027.
- `is_interrupted` is marked experimental in the spec.
- `respect_gain` is the **attacker's** gain and `respect_loss` the
  defender's faction's loss (about a quarter of it). So the score an
  incoming hit gave the enemy is its `respect_gain`. A ranked war score is
  the sum of `respect_gain` over hits with `modifiers.war` above 1. It
  matches `rankedwarreport` per faction and per member, and the report's
  per-member `attacks` counts the same hits (not assists, losses and the
  like). Read from attack lists in Dec 2026; no Torn page confirming it was
  found.
- **`is_ranked_war` isn't the same test.** In ordinary wars, it gives the
  same hits when `respect_gain > 0`. In a war with a weapon rule (such as
  frying pans only), a hit that breaks the rule still pays respect, but its
  `modifiers.war` is 1 and the report leaves it out. Such hits kept the
  `is_ranked_war` mark in one war and lost it in another.
- **`fair_fight` is 1.0 on losses and stalemates**, so it only reflects the
  matchup on wins. It's rounded to 2 decimals and bounded at 1.00 and
  3.00.
- **Respect formula:** `respect_gain` = base(defender) × FF × the `modifiers`
  (war, retaliation, group, overseas, chain, warlord), with the base fixed
  per defender. `mod_warlord` comes from a weapon bonus and mostly keeps
  one value per attacker.
- **Chain-bonus hits** (the 10th, 25th, 50th, ... hit of a chain) pay a
  flat bonus instead: their `respect_gain` equals their `modifiers.chain`
  exactly (10, 20, 40, ...), so the normal chain modifier is the one piece
  missing. The hit's normal respect is the defender's base (from other hits
  on them) × the hit's other modifiers × the chain modifier of the
  faction's previous non-bonus hit.
- **The chain modifier is a function of the hit number** `n`: `1.0` below
  10, else `round(1 + log10(n / 10) / 4, 2)` (1.25 at 100, 1.5 at 1,000);
  it matched every hit checked against its `chain` count (Dec 2026). The
  bonus amount gives a bonus hit's number: `10 × 2^k` at hits
  10, 25, 50, 100, 250, 500, 1,000, 2,500, ... 100,000, so even the
  opponent's bonus hits (whose `chain` reads 0) have a known modifier.
  Bonus hits still carry their fair fight and other modifiers.

## Attack logs: `/v2/torn/attacklog?log=<code>`

A public key is enough.

- About 100 entries per page; follow `_metadata.links.next`.
- **Logs are shared between attacks.** Every attack has its own `code`,
  but a log covers the whole connected group of simultaneous fights linked
  by shared players: the finisher, the assists, and the defender's own
  attacks started mid-fight, in both directions. Several codes return the
  same log.
  - Remove duplicates by content.
  - Map attacks to logs through the `startfight`/`joinfight` entries
    (attacker, defender, timestamp).
  - `/torn?selections=attacklog` doesn't batch: it takes one `log` code per
    request.
- **Entry shape:** `action, text, attacker{id,name,item}, defender{id,name},
  timestamp, icon`, in ascending order.
  - **There's no damage field**: parse damage out of `text`.
  - What `text` carries: weapon, body part and damage on hits ("… with his
    Katana in the Head for 1142"), with the finishing hit logged as `won`;
    respect on `leave`/`hosp`/`mug` ("(+9.00)"); `icon` gives the hit
    type (penetrate, bleeding, ziro-damage, booster-use and so on;
    `ziro-damage` is Torn's own spelling, so match it exactly). A
    stealthed actor is named "Someone" with a null ID. Group attacks
    can't be stealthed, so "Someone" only appears in solo fights.
  - **`action` doesn't reliably say what happened.** Damage-over-time ticks
    ("Poison damaged X for 191", "Molotov Cocktail scorches X") are filed
    under `missed`, `specialTemp`, `specialTempI`, `stunned` or `hit`.
    Status effects ("X is withered", "began bleeding", "disarmed Y's
    Katana", Bloodlust heals) are filed under `hit`, `busy` or `stunned`.
    Grenade damage, reloads, and "fired … missing Y" also turn up as
    `hit`. A finishing miss is `won` with a miss icon, and a Revitalize
    energy refund is `won` with icon `attacking-events-revitalize`.
    Classify entries by text plus icon.
  - `lost` names the **winner** as attacker and the loser as defender.
    `opponenthosp` names the attacker whose opponent was hospitalized by
    someone else.
  - Actions: `startfight`, `joinfight`, `hit`, `critical hit`, `missed`,
    `won`, `lost`, `stalemate`, `leave`, `hosp`, `mug`, `runaway`,
    `escapefail`, `timeout`, `reload`, `noAmmo`, `stunned`, `specialTemp`
    (grenades, sprays and boosters; tell them apart by `icon`),
    `specialTempI` (ineffective temp), `onItemUseEff`, and
    `opponenthosp` (the opponent was hospitalized elsewhere mid-fight).
    `busy` is an effect or damage tick, not a skipped turn. **A defender's
    skipped turns are never logged.**
  - Status effects on the target (withered, disarmed, bleeding, poisoned …)
    are weapon procs. They follow the hitter's successful hit, carry the
    hitter as attacker and the affected player as defender, and are
    attributable. All ~4,800 checked followed a damaging hit; an effect
    line after a miss belongs to a multi-strike turn and is logged at the
    end of the turn.
  - **Multi-strike turns** (Fury, Rage and similar) log several hit/miss
    entries by the same attacker on the same target in the same second. It
    is one turn: the 25-turn limit counts turns, not strikes.
  - Damage-over-time ticks come later, and their attacker field usually
    isn't the applier. Attribute a tick to the latest apply message of that
    type on the target ("began bleeding", "is set alight", "is poisoned",
    "is lacerated"), since re-applying resets the effect.
  - NPC loot raids (defenders with tiny IDs such as 4, 15, 21; result
    `Looted`; around 100 attackers) appear in a faction's attack list when
    members join them, and their logs run to 20–46 pages.
  - A log's `startfight` can be stamped up to 1 s before the attack's
    `started`. Allow that slack when matching attacks to log entries.
  - `summary` gives hits, misses and damage per participant for the whole
    log, not per attack.
- **Logs expire.** Error **28** ("Incorrect log ID") is what an expired
  log returns, for every result type, so treat it as "no log", not as a
  bug. Retention was observed at about 254–266 days (about 8.5 months).
  Expiry is per attack by age, so a war loses its oldest attacks' logs
  first. Fetch logs soon after a war if you'll want them later.

## Distraction (group attacks)

From the wiki's Distraction and Attack pages (checked against Wayback
copies from 2025-03-23 and 2026-03-09, and the live page in Dec 2026);
the cap of 25 dates from patch list 361 (12 Nov 2024):

- The level is **personal to each attacker**. For attacker X, D is the
  number of *other* players who made an aggressive action against the
  defender in the last 30 s. It resets to 0 when X makes an aggressive
  action. It's capped at 25.
- **It carries over between fights:** an attack within 30 s of another
  player's aggressive action on the same defender is treated as a group
  attack.
- **Every action except reloading and injecting temporary booster needles
  is aggressive**, so misses and temporary items count, not just hits. The
  wiki doesn't mention other non-damaging turns (escape attempts, other
  boosters), so check those against attack logs.
- **Aggression:** each time X takes a turn, the defender gets a turn back
  with chance 1/(D+1). **Suppression:** the defender's Defense and
  Dexterity are multiplied by 1/2^D.

Weapon bonuses that cost a turn (wiki Weapon Bonus and Status Effect
pages):

- **Stun** (general bonus, 10–40%): chance to make the opponent miss their
  next turn.
- **Shock** (unique bonus, 75–100% depending on the weapon): the same
  effect at a much higher chance. Needs a damaging hit.
- **Wind-up** (clubbing, piercing, and slashing weapons, 125–221%): the
  attacker spends their own turn winding up the weapon, then hits for that
  much extra damage.

## Chains

- **Chain hits 2 to 9 don't restart the 5:00 chain timer.** It runs from
  hit 1, and the chain must reach hit 10 before it ends; otherwise the next
  counted hit is number 1 again, however recent the last one was. From hit
  10 on, each counted hit restarts it to 5:00. Measured from attack lists
  (Dec 2026): all 570 chains that reached 10 hits did so within 299 s of hit
  1, and chains that stopped below 10 restarted at 1 after gaps as short as
  3 to 5 s. The times are `ended`. The wiki's Chain page fits
  this: it calls the first five minutes a "warm up" in which ten hits must
  be made, but doesn't spell out what hits 2 to 9 do to the timer.
- `/v2/faction/chains` lists the key's faction's chains;
  `/v2/faction/{id}/chains` works for any faction (id, length, start, end).
- `/v2/faction/{chainId}/chainreport` gives totals per attacker, the bonus
  hits (attacker, defender, chain number) and overall details, but **no
  per-hit list**. It works with a public key for other factions' chains
  too.
- `/v2/faction/{rankedWarId}/rankedwarreport` works with a public key.
