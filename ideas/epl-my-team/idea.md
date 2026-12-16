# Idea: My Team — Premier League

A Trmnl recipe that turns one ePaper screen into a club dashboard: when my team next plays, what the last result was, and where they stand in every competition they're in. Any Premier League fan can install it and pick their club.

## Outcome

The owner stops missing their club's matches. From across the room, without picking up a phone, the screen answers: when do they next play, what happened last time, how is the season going in each competition. The "did I almost miss a match?" moment disappears because the fixture is already where they look every day. Success for the public recipe: any Premier League fan installs it, picks a club, and gets the same answer for their team.

## Customer/s

Device-owning fans of a Premier League club who keep the display somewhere they pass daily; the author (Liverpool fan) is the first customer.

## Problems & needs

- Fixtures live in league-shaped lists. Checking "when does *my* club play" is a deliberate act on an app or website, easy to forget — so matches get missed.
- Existing Trmnl football recipes show the whole Premier League table or upcoming matches for all clubs; none center one club, so the fan re-derives what matters to them from generic screens.
- A club competes in four competitions at once (league, FA Cup, Carabao, Europe). Following standing and progress in each means several sources.
- Before planning a day around a match, the fan needs to gauge its weight: a league clash, a cup tie, a European night? Opponent and competition carry that meaning, when presented together.
- The last result is scattered across news feeds and highlight reels; the fan wants it as immediate context next to the fixture — how the club arrives at the next match shapes how much it matters.

## Solution

One full screen, next match dominant, in the visual language of the PWHL "team's next game" recipe: both crests, opponent name, date and kickoff time in the middle.

Around it:

- Last result as a single score line: opponent, competition, score.
- Where the club stands in every competition it is in: league position with points and goal difference, recent league form, cup progress by round, European league-phase position when applicable.
- During a match, the kickoff details give way to the live score when live data is available; otherwise the screen stays on schedule.

Facts only, no editorial emphasis: opponent and competition labels are enough for the fan to judge importance themselves. Installers pick their club from the recipe's settings, set their own timezone for kickoff times, and the default refresh is hourly. In the off-season the screen keeps showing the last result and the standings rather than going blank.

How customers solve this today: club apps and sports sites with notifications, league-wide Trmnl recipes, occasional memory. All require deliberate checking; none is a passive, always-on answer for one club.

## Challenges

- Data must come from free sources — no paid subscriptions. Free football data imposes rate limits and covers unevenly: live scores, TV broadcast info, and some early cup rounds are often missing or delayed. Live score and broadcaster line are therefore best-effort, not guaranteed.
- One screen must hold next match, result, and four-competition standings while staying legible from a distance — hierarchy has to survive shrinking, not grow a dense table.
- Kickoff times must render in the viewer's timezone though data arrives in a fixed one.
- Season edges: empty calendar in June, cup rounds the club sits out, clubs with and without Europe. The screen must degrade to what exists, never blank out.
- Public recipe for twenty clubs: crests, name lengths, and competition participation differ per club; the screen must look right for every club, not just the author's.

## Why do it

The author is the customer: a Liverpool fan with the device on the wall, tired of checking an app to learn whether there's a match today and whether it's one worth planning around. The club-centric view is the unclaimed gap — generic league screens exist because they're easier, and nobody has built the "my team" version. Goals: build it for ourselves first, publish it as a free public recipe so any Premier League fan picks their club and gets the same. No revenue intended; the return is daily personal utility and a recipe the Trmnl community can use. Now: the season is running and the device is already on the wall.
