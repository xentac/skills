# torn-ffscouter snapshot — 2026-12-17

Taken with `scripts/snapshot.sh torn-ffscouter`.

## Files

| File | Source | Kind | Version | Upstream `Last-Modified` |
|---|---|---|---|---|
| `spec.yaml` | `https://ffscouter.com/openapi/spec.yaml` | raw | 1.26.0 | - |
| `spec.json` | `https://ffscouter.com/openapi/spec.yaml` | yaml-to-json | 1.26.0 | - |
| `changelog.txt` | `https://ffscouter.com/api-docs/changelog` | html-text | - | - |

## Checked and unchanged

- `guidance.txt` — still the copy in `../2026-10-12/`
- `guide-api-keys.txt` — still the copy in `../2026-10-12/`
- `guide-fair-fight-explained.txt` — still the copy in `../2026-11-13/`
- `guide-battle-stats.txt` — still the copy in `../2026-10-12/`
- `guide-bounty-board.txt` — still the copy in `../2026-10-12/`
- `faq.txt` — still the copy in `../2026-10-12/`
- `ff-scouter-v2.meta.js` — still the copy in `../2026-12-02/`

## Mechanical diff: `spec.yaml` vs `../2026-12-02/`

Version **1.24.0 → 1.26.0**.

Added paths: none.

Removed paths: none.

## Mechanical diff: `spec.json` vs `../2026-12-02/`

Version **1.24.0 → 1.26.0**.

Added paths: none.

Removed paths: none.

## Diff narrative

Spec version 1.24.0 to 1.26.0, Bounty Board only. No paths were added or
removed, and `spec.yaml` and `spec.json` hold the same content. The
changelog entries from 2026-12-07 and 2026-12-13 explain each version:

- 1.25.0 (2026-12-07): `GET /api/v1/bounties/orders/{token}` adds five
  required fields to `cancellation`: `cancel_reason` (`manual`,
  `federal`, `abroad_stale`, `buyer`, or null when not cancelled),
  `cancel_label` (a buyer-facing text, for example "Cancelled via Public
  Status Page" or "Not cancelled."), `cancel_detail`, and, for system
  cancels only, `cancel_target_state` and `cancel_target_last_action_at`
  (cached Torn state and last action at cancel time). The cancel endpoint
  returns the same object. No buyer identity is added.
- 1.26.0 (2026-12-13): `GET /api/v1/bounties/suggested-reward` adds
  required `last_action_at` (Unix seconds, or null when FF Scouter has no
  recorded last action) and `activity_state` (`active`, `inactive` when
  the stored last action is older than a configured threshold, default 3
  days, or `unknown`). They never change the suggestion.
  `POST /api/v1/bounties/orders` accepts an optional boolean
  `confirm_inactive_target` (default false) from the place-bounties form.
  When true for an inactive or unknown player target, a confirmation
  snapshot is stored on the order. It is ignored for faction targets, and
  leaving it out never rejects an order.
