# ADR 0001: free data backbone

- Status: accepted
- Date: 2026-12-16
- Decides: [PER-47](https://linear.app/tommysqueak-personal/issue/PER-47/spike-pick-the-free-data-backbone)

## Context

The my-team recipe needs fixtures, results, standings (position/points/GD/form), FA Cup + Carabao progress, a European league-phase table, crests and live scores for one Premier League club, from free sources. TRMNL plugins poll one `polling_url` per refresh and reshape with a serverless transform, so the fewer sources the better. Prefer no-key sources.

Evaluated with live probes on 2026-12-16, evidence in [docs/data-sources-coverage.md](../data-sources-coverage.md).

## Decision

**Primary: ESPN public site API** (`site.api.espn.com`, no key) as the polling backbone. It is the only evaluated source that covers all eight needs with one endpoint family:

- `GET https://site.api.espn.com/apis/site/v2/sports/soccer/{league}/scoreboard` — fixtures and results for `eng.1`, `eng.fa` (FA Cup), `eng.league_cup` (Carabao), `uefa.champions`; live scores mid-match (`status.type.state == "in"`, `status.displayClock`, competitor `score`).
- `GET https://site.api.espn.com/apis/v2/sports/soccer/{league}/standings` — rank, points, pointsFor/pointsAgainst (GD derivable), incl. the UCL "League Phase" child.
- Crests: `events[].competitions[].competitors[].team.logo` (ESPN CDN URLs).

**Secondary, when wanted: Premier League PulseLive API** (no key) for the authoritative PL table incl. matchweek: `GET https://sdp-prem-prod.premier-league-prod.pulselive.com/api/v5/competitions/8/seasons/2026/standings?live=false` (verified 200). Combining it with ESPN in the transform is allowed by the issue but not required.

**Fallback for fixtures: Sky Sports ICS** per club, `https://www.skysports.com/calendars/football/fixtures/teams/{club}` (feed declares `REFRESH-INTERVAL: PT1H`). Fixtures for all competitions with venue and competition in the event text; keep it documented for resilience, not as primary.

**Form is derived, not fetched.** No evaluated source ships a form field; compute it from the last five league results (ESPN scoreboard/schedule).

### Key handling

None. ESPN, PulseLive and Sky ICS take no key; `polling_headers` stays empty and no installer-held credential exists. football-data.org's free token was the only keyed candidate and is rejected below.

### Live-score verdict

Feasible — the live-score ticket stays open. Evidence: ESPN scoreboard returned a live event (`Al Nassr at Al Fayha`, clock `86'`, score 2–4) with no key. Caveats recorded under Risks: the API is unofficial and live data quality is on a best-effort basis for an e-ink screen.

## Rejected alternatives

| Source | Reason |
|---|---|
| football-data.org (free token) | Free tier covers TIER_ONE competitions only; FA Cup is TIER_TWO and the Carabao TIER_THREE, both paid. 10 requests/minute. Token registration for every installer. Confirmed: `/v4/competitions` lists `FAC → TIER_TWO`, `FLC → TIER_THREE`, `/v4/competitions/PL/standings` answers 403 without a token. |
| TheSportsDB (free tier) | The free test key `123` redacts team/league ids (`"id": null`), so `eventsnext`/`eventslast` fail ("Invalid Team ID passed"); the free v1 livescore covers minor leagues only (Greek, Saudi, … — no PL, FA Cup, Carabao or UCL); the UCL table lookup returns empty; v2 livescore is premium-only. |
| openfootball/football.json | Public domain and keyless, but stale: on 2026-12-16 the 2026-27 file held only 45 scored matches, the latest dated 2026-09-20 (~3 months behind matchweek 15). League only — no cups, Europe, crests or live. Kept in mind as archival PD data, not a backbone. |
| Sky Sports ICS as primary | Fixtures only: past events carry no scores (`SUMMARY: Leeds United v Liverpool` stays scoreless after FT), so results/standings/live all fail; kickoff times are UTC strings needing parsing. Retained as fixture fallback. |
| PulseLive as primary | Standings verified working, but the v5 fixtures endpoint answers 400 "No configuration found" for every documented param shape we tried, and its tables carry no crest URLs or form. ESPN already covers the standings fields it has. |

## Consequences and risks

- ESPN's site API is unofficial: no SLA, no stability promise, schema can change without notice. Mitigations: the committed mocks in `tests/plugin_spec.rb` pin the payloads the views rely on; the transform should default missing fields; the Sky ICS fallback covers fixtures if ESPN breaks.
- No documented rate limit; a polling refresh (hourly default, 300 s minimum) is far inside observed behavior. Keep it that way; don't poll per-second.
- ESPN crest URLs are ESPN CDN assets; hotlinking keeps the plugin out of distributing club marks, which are trademarked.
- Kickoff `date` fields are UTC ISO strings; timezone rendering stays a transform/view concern (out of scope here).
