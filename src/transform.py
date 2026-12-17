from datetime import datetime, timezone

import requests

BASE_URL = 'https://site.api.espn.com/apis/site/v2/sports/soccer'
CREST_URL = 'https://a.espncdn.com/i/teamlogos/soccer/500/{}.png'

LEAGUE_LABELS = {
    'eng.1': 'Premier League',
    'eng.fa': 'FA Cup',
    'eng.league_cup': 'Carabao Cup',
    'uefa.champions': 'Champions League',
}
FETCHED_LEAGUES = ['eng.fa', 'eng.league_cup', 'uefa.champions']
FAR_FUTURE = datetime.max.replace(tzinfo=timezone.utc)


def crest(team):
    logo = (team or {}).get('logo')
    team_id = (team or {}).get('id', '')
    return logo or (CREST_URL.format(team_id) if team_id else None)


def compact_team(team):
    team = team or {}
    return {
        'id': team.get('id', ''),
        'name': team.get('displayName', ''),
        'code': team.get('abbreviation', ''),
        'crest': crest(team),
    }


def kickoff_utc(event):
    return (event or {}).get('date') or ''


def kickoff_sort_key(event):
    raw = kickoff_utc(event).replace('Z', '+00:00')
    try:
        return datetime.fromisoformat(raw)
    except ValueError:
        return FAR_FUTURE


def competitors_of(event):
    competitions = (event or {}).get('competitions') or [{}]
    return (competitions[0] or {}).get('competitors') or []


def build_fixture(event, competition):
    competitors = competitors_of(event)
    sides = {side: next((c for c in competitors if c.get('homeAway') == side), None)
             for side in ('home', 'away')}
    if not all(sides.values()):
        return None
    return {
        'competition': competition,
        'kickoff_utc': kickoff_utc(event),
        'home': compact_team(sides['home'].get('team')),
        'away': compact_team(sides['away'].get('team')),
    }


def first_upcoming(events):
    events = events if isinstance(events, list) else []
    upcoming = [e for e in events if isinstance(e, dict)]
    return min(upcoming, key=kickoff_sort_key) if upcoming else None


def fetch_first_event(league, club_id):
    url = '{}/{}/teams/{}/schedule?fixture=true'.format(BASE_URL, league, club_id)
    response = requests.get(url, timeout=2)
    response.raise_for_status()
    return first_upcoming(response.json().get('events'))


def run(input):
    if not isinstance(input, dict):
        input = {}
    club = compact_team(input.get('team'))
    candidates = []
    primary = first_upcoming(input.get('events'))
    if primary:
        candidates.append((primary, LEAGUE_LABELS['eng.1']))
    upcoming_by_league = {}
    if club.get('name'):
        for league in FETCHED_LEAGUES:
            try:
                event = fetch_first_event(league, club.get('id'))
            except Exception:
                continue
            if event:
                candidates.append((event, LEAGUE_LABELS[league]))
    candidates.sort(key=lambda pair: kickoff_sort_key(pair[0]))
    fixture = build_fixture(*candidates[0]) if candidates else None
    return {
        'has_fixture': fixture is not None,
        'club': club,
        'fixture': fixture,
    }
