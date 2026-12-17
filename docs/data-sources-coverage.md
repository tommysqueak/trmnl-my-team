# Data source coverage matrix

Evidence from live probes on 2026-12-16, sample club Liverpool. Companion to [ADR 0001](adr/0001-free-data-backbone.md).

Legend: ✅ verified with probe · ⚠️ partial/derivable · ❌ absent

| Need | ESPN (no key) | PL PulseLive (no key) | football-data.org (token) | TheSportsDB (free) | openfootball (PD) | Sky Sports ICS (no key) |
|---|---|---|---|---|---|---|
| PL fixtures | ✅ `eng.1` scoreboard, UTC ISO dates | ⚠️ v5 fixtures endpoint 400s on all param shapes tried | ✅ v4 matches (token) | ❌ free key redacts team ids → `eventsnext` errors | ✅ 380 matches in 2026-27 file | ✅ all-competition fixtures, venue + competition per event |
| PL results | ✅ scoreboard `state: post` + scores; team `/schedule` carries results with scores and winner flags | ⚠️ same endpoint 400 | ✅ v4 (token) | ❌ ids redacted → `eventslast` errors | ⚠️ stale: last score 2026-09-20 at probe time | ❌ past events keep scoreless summaries |
| Standings pos/pts/GD | ✅ `eng.1` standings: `rank`, `points`, `pointDifferential` | ✅ v5 `tables[0].entries[]` overall/home/away with points, GF, GA, matchweek | ✅ v4 standings (token; TIER_ONE comps) | ✅ `lookuptable` l=4328 s=2026-2027: rank/played/points/GD | ❌ none | ❌ |
| Form (last 5) | ⚠️ derivable from team `/schedule` results (winner flags) | ❌ no form field in v5 tables | ❌ | ❌ | ⚠️ derivable where results exist | ❌ |
| FA Cup | ✅ `eng.fa` scoreboard (probe: Guiseley 2–4 Notts County, FT) | ❌ PL only | ❌ FA Cup = TIER_TWO (paid) | ❌ cup feeds not usable free | ❌ league only | ✅ fixtures (3 Liverpool events) |
| Carabao | ✅ `eng.league_cup` scoreboard (probe: Liverpool QF vs Bournemouth listed) | ❌ | ❌ League Cup = TIER_THREE (paid) | ❌ | ❌ | ✅ fixtures (3 events) |
| European league-phase table | ✅ `{uefa.champions,uefa.europa}` standings child "League Phase": rank/points/GD per team (on `apis/v2`, see ADR 0001) | ❌ | ✅ CL is TIER_ONE (token) | ❌ UCL table lookup returns empty | ❌ | ⚠️ fixtures only |
| Crests | ✅ scoreboard `competitors[].team.logo` (e.g. `https://a.espncdn.com/i/teamlogos/soccer/500/364.png` for Liverpool) | ❌ absent from v5 tables | ✅ `crests.football-data.org` URLs | ✅ `strBadge` URLs | ❌ | ❌ |
| Live scores | ✅ probe: live event `Al Nassr at Al Fayha`, clock `86'`, score 2–4, `state: "in"` | ❓ untested (no documented feed) | ⚠️ v4 updates scores but update cadence unspecified on free tier | ❌ free v1 livescore lacks PL/Europe (minor leagues only); v2 premium | ❌ | ❌ |

## Probe excerpts

ESPN standings (eng.1, truncated):

```json
{"team":{"displayName":"Arsenal","abbreviation":"ARS"},
 "stats":[{"name":"gamesPlayed","value":15},{"name":"points","value":34},
          {"name":"pointDifferential","value":13},{"name":"rank","value":1}]}
```

ESPN scoreboard event (eng.1, 2026-12-19):

```json
{"name":"Newcastle United at Brentford","date":"2026-12-19T12:30Z","status":{"type":{"state":"pre"}}}
```

ESPN live event (ksa.1, probed 2026-12-16 17:45Z):

```json
{"name":"Al Nassr at Al Fayha","clock":"86'",
 "scores":[{"team":"Al Fayha","score":"2"},{"team":"Al Nassr","score":"4"}]}
```

ESPN league result (eng.1 team schedule, `?fixture=false`): `winner` flags settle form — club true → W,
opponent true → L, neither → D (Leeds 0-0 Liverpool):

```json
{"date":"2026-12-12T15:00Z",
 "competitions":[{"status":{"type":{"state":"post"}},
 "competitors":[{"team":{"id":"364"},"winner":false},
                {"team":{"id":"357"},"winner":false}]}]}
```

ESPN FA Cup result (eng.fa):

```json
{"name":"Notts County at Guiseley","detail":"FT",
 "scores":[{"t":"Guiseley","s":"2"},{"t":"Notts County","s":"4"}]}
```

ESPN cup team schedule (eng.league_cup, Liverpool, 2026-12-17):

```json
{"events":[{"date":"2026-10-28T20:00Z","seasonType":{"name":"Fourth Round"},
 "competitions":[{"status":{"type":{"state":"post"}},
 "competitors":[{"team":{"id":"364"},"winner":true},
                {"team":{"id":"363"},"winner":false}]}]}]}
```

`teams/{id}/schedule` lists the club's ties in rounds already underway or earlier;
`?fixture=true` advances to the next round holding one of its ties. Rounds the club
did not play in are absent (e.g. FA Cup R1/R2 for a top-flight club), and a cup the
club has not entered yet returns `events: []`.

PulseLive standings v5 (verified 200, 8.5 KB):

```json
{"matchweek":15,"tables":[{"entries":[{"team":{"name":"Arsenal","id":"3"},
 "overall":{"position":1,"played":15,"points":34,"goalsFor":25,"goalsAgainst":12}}]}]}
```

TheSportsDB free key limitations (v1, key `123`):

```json
{"events":"Invalid Team ID passed"}
```
Livescore leagues probed: Greek Super League 1, Saudi Pro League, … (no Premier League).

openfootball 2026-27 (probed 2026-12-16): 45 matches with `score.ft`, latest `2026-09-20`.

Sky ICS Liverpool: 73 VEVENTs spanning 2026-02-22 → 2027-05-30; 40 PL + 6 UCL + 3 FA Cup + 3 Carabao; `SUMMARY: Nottingham Forest v Liverpool`, `DESCRIPTION: … - Premier League - Live on Sky Sports…`; past events carry no scores.

## Source endpoints

- ESPN: `https://site.api.espn.com/apis/site/v2/sports/soccer/{eng.1|eng.fa|eng.league_cup|uefa.champions}/scoreboard[?dates=YYYYMMDD]`, `https://site.api.espn.com/apis/v2/sports/soccer/{league}/standings`, `https://site.api.espn.com/apis/site/v2/sports/soccer/{eng.1|eng.fa|eng.league_cup|uefa.champions|uefa.europa}/teams/{teamId}/schedule?fixture={true|false}` — one feed serves fixtures (`true`) and results with scores (`false`) per competition
- PulseLive: `https://sdp-prem-prod.premier-league-prod.pulselive.com/api/v5/competitions/8/seasons/2026/standings?live=false`
- Sky ICS: `https://www.skysports.com/calendars/football/fixtures/teams/{club}` (301s to `www.skysports.com`; follow redirects)
- football-data.org: `https://api.football-data.org/v4/...` with `X-Auth-Token`
- TheSportsDB: `https://www.thesportsdb.com/api/v1/json/123/...` (free test key)
- openfootball: `https://raw.githubusercontent.com/openfootball/football.json/refs/heads/master/2026-27/en.1.json`
