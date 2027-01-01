# Chain timer and ranked war score

Both facts were read from attack lists in Dec 2026. They replace two lines in
`attacks-and-logs.md`: the flat 5:00 timer under "Chains", and the war score
as a sum over `is_ranked_war` attacks. No Torn page confirming either was
found, so re-check them before you build on them.

## The 5:00 chain timer restarts only from hit 10 on

- Hit 1 starts the timer. Hits 2 to 9 don't restart it.
- The chain must reach 10 within 5:00 of hit 1. If it doesn't, the next
  counted hit is number 1 again, even seconds after the last one.
- From hit 10 on, each counted hit restarts a flat 5:00.
- Evidence: all 570 chains that reached 10 did so within 299 s of hit 1.
  Chains that stopped below 10 restarted at 1 with gaps as short as 3 to 5 s.

To work out the time left at a hit, measure hit 10 from hit 1, and each later
hit from the one before it. Use `ended`.

## The war score counts hits with the war modifier

- A ranked war score is the sum of `respect_gain` over hits with
  `modifiers.war` above 1. The report's per-member `attacks` counts the same
  hits.
- In ordinary wars, `is_ranked_war` with `respect_gain > 0` gives the same
  hits.
- In a war with a weapon rule (such as frying pans only), it may not. A hit
  that breaks the rule still pays respect, but its `modifiers.war` is 1 and
  the report leaves it out. Such hits kept the `is_ranked_war` mark in one war
  and lost it in another.
