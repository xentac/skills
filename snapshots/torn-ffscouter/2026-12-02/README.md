# torn-ffscouter snapshot — 2026-12-02

Taken with `scripts/snapshot.sh torn-ffscouter`.

## Files

| File | Source | Kind | Version | Upstream `Last-Modified` |
|---|---|---|---|---|
| `spec.yaml` | `https://ffscouter.com/openapi/spec.yaml` | raw | 1.24.0 | - |
| `spec.json` | `https://ffscouter.com/openapi/spec.yaml` | yaml-to-json | 1.24.0 | - |
| `changelog.txt` | `https://ffscouter.com/api-docs/changelog` | html-text | - | - |
| `ff-scouter-v2.meta.js` | `https://raw.githubusercontent.com/xentac/ffscouter/release-standard/base.user.js` | userscript-header | 3.5 | - |

## Checked and unchanged

- `guidance.txt` — still the copy in `../2026-10-12/`
- `guide-api-keys.txt` — still the copy in `../2026-10-12/`
- `guide-fair-fight-explained.txt` — still the copy in `../2026-11-13/`
- `guide-battle-stats.txt` — still the copy in `../2026-10-12/`
- `guide-bounty-board.txt` — still the copy in `../2026-10-12/`
- `faq.txt` — still the copy in `../2026-10-12/`

## Mechanical diff: `spec.yaml` vs `../2026-11-13/`

Version **1.22.0 → 1.24.0**.

Added paths: `/api/v1/bounties/suggested-reward`

Removed paths: none.

## Mechanical diff: `spec.json` vs `../2026-11-13/`

Version **1.22.0 → 1.24.0**.

Added paths: `/api/v1/bounties/suggested-reward`

Removed paths: none.

## Diff narrative

Spec version 1.22.0 to 1.24.0. No paths were removed. The changelog
entries from 2026-11-29 to 2026-12-02 explain each version:

- 1.23.0 (2026-11-29): `GET /api/v1/bounties/suggested-reward` takes
  `target_player_id` and needs no key. It returns
  `suggested_price_per_hit` in dollars. The value is null when no estimate
  is known or the target is below 10m battle stats. The tiers are $500,000
  at 10m, $800,000 at 1bn, and $1,200,000 at 10bn. The suggestion is
  advisory. The order minimum stays $300,000. Code 84 (422) means that
  the target is missing or invalid. The limit is 120 requests per minute
  per IP address. Faction targets are not supported.
- 1.24.0 (2026-12-01): `GET /api/v1/check-key` adds the required boolean
  `auto_od_insurance_payouts`. It is true when the key owner has a
  registered key with policy version 3 or higher and both the `events` and
  `perks` selections. Then overdoses are confirmed without forwarded
  events. It is false for unregistered and demo keys.
- 2026-12-02: a changelog entry with no version change says that the flag
  reports key eligibility only. It does not report live monitoring,
  cover, or payout timing.

Other files:

- `ff-scouter-v2.meta.js`: `@version` 3.4 to 3.5. No other header lines
  changed.
