# Ranked war reports and rewards

From the v2 spec 6.28.0 (snapshot of 2026-12-17), except where it names another
source or says that it was measured.

## The report: `/v2/faction/{rankedWarId}/rankedwarreport`

A public key is enough, for the wars of any faction.

- For both factions: `score`, `attacks`, `rank` (`before` and `after`),
  `rewards`, and `members` with each one's level, attacks, and score.
- `rewards` has the bonus `respect`, `points`, and `items` (the caches) with
  their quantities.
- For the war: `start`, `end`, `winner`, `forfeit`, and `template` (war mode and
  special rules). `/v2/torn/rankedwartemplates` lists all modes and rules.
- The lead needed to win isn't in the report. It is `target` in the lists of
  wars.
- Energy used, revives, and time online aren't in it.

What counts as an attack or as score there: see `attacks-and-logs.md`.

## Lists of wars

- `/v2/faction/{id}/rankedwars`: the wars of one faction, with `offset`.
- `/v2/faction/warfareranked`: the wars of all factions, at most 100 for each
  request, with `from`, `to`, and `sort`, but no `offset`. The spec doesn't say
  which time the filter uses.

Measured on `warfareranked` in December 2026, on 28,860 wars since June 2025:

- The filter uses the **start** of a war, and `from` is inclusive.
- `from` and `to` only choose which wars are listed. They don't give the score at
  that time: in 1,765 cases where `to` fell before the end of a finished war, the
  score was the final one of its report.
- While a war goes on, `end` is 0 and `winner` is null.
- Wars start exactly on the hour, so many share one start, and a page can end in
  the middle of them.
- The longest war took 124 hours.
- `target` is the lead needed now. It shrinks during a long war, so for a
  finished war it isn't the one the war began with.

## The score over time

Spec 6.28.0 has no history of a war's score. The lists show each faction's `score`
and `chain` as they are now, or the final score of a finished war, whatever `from`
and `to` are. `timestamp` doesn't change that: on `warfareranked`, a time in the
middle of a finished war still gave its final score (measured on one war, January
2027). On personal stats, it does select a past day.

## How caches are given

A Torn staff member (forum post 28219879, 25 November 2026): each cache
type has a set weight that ignores its market price, last set in May 2025. A
"winning score", a number similar to the bonus respect, decides how many caches
are given. So the bonus respect shows who got the better rewards by the system's
measure, not the market value of the caches. The post doesn't give the weights.
