# Races in the API (`/user/races`)

Field names are from the v2 spec 6.28.0 (snapshot 2026-12-17, schemas
`UserRaceDetails` and `RacerDetails`). The behaviour below was observed in
live v2 calls with a Minimal key on 2026-11-15 and 2026-11-16, over a few
races. The spec doesn't describe it, so check again before you rely on it.

## Asking

- Pass `limit` and `sort=desc`. Without a limit the selection returned 100
  races with all their results, about 2.8 MB.
- The parameters also work in a combined call
  (`/user?selections=bars,races&limit=2&sort=desc`).
- Ask for at least two races if you need every result: the next race can
  start before the call that would have shown the end of the last one.

## Before and during a race

- A queued race (joined, not started) isn't in the answer, whatever `from`,
  `to`, `sort` or `cat` you pass.
- A running race has `status` `in_progress` and comes first with `sort=desc`.
  Its `results` list was still empty 18 minutes after the start.
- `schedule.end` of a running race is **not** the user's finish time. It was
  about 2.5 hours later than the finish that the game showed. After the race
  it equals the user's own `time_ended`. So no field gives the finish time in
  advance.
- `skill_gain` is `null` while the race runs (spec).

## The end for one driver

Find the driver's entry in `results` by `driver_id`.

- `time_ended` is that driver's own end. The entry was there at most about
  2.5 minutes after the finish (one observation), while others still raced
  and the race was still `in_progress`. Don't wait for `finished`.
- Drivers who still race can be in the list with `null` in `position`,
  `race_time` and `time_ended`. The parser must accept that.
- **A crash is also an end.** The entry has `has_crashed` true, the time of
  the crash in `time_ended`, and a last-place `position`. It shows while the
  race runs, hours before the first finisher. Code that reads only
  `time_ended` reports a crash as a finish. `has_crashed` can be `null`.
