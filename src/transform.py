from datetime import datetime, timezone

import requests

BASE_URL = 'https://site.api.espn.com/apis/site/v2/sports/soccer'
STANDINGS_BASE = 'https://site.api.espn.com/apis/v2/sports/soccer'
CREST_URL = 'https://a.espncdn.com/i/teamlogos/soccer/500/{}.png'

LEAGUE_LABELS = {
    'eng.1': 'Premier League',
    'eng.fa': 'FA Cup',
    'eng.league_cup': 'Carabao Cup',
    'uefa.champions': 'Champions League',
    'uefa.europa': 'Europa League',
}
FETCHED_LEAGUES = ['eng.fa', 'eng.league_cup', 'uefa.champions', 'uefa.europa']
CUP_LEAGUES = ('eng.fa', 'eng.league_cup')
EURO_LEAGUES = ('uefa.champions', 'uefa.europa')
ROUND_CODES = {
    'First Round': 'R1',
    'Second Round': 'R2',
    'Third Round': 'R3',
    'Fourth Round': 'R4',
    'Fifth Round': 'R5',
    'Sixth Round': 'R6',
    'Quarterfinal': 'QF',
    'Quarterfinals': 'QF',
    'Semifinal': 'SF',
    'Semifinals': 'SF',
    'Final': 'F',
    'Finals': 'F',
}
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


def round_code(event):
    name = ((event or {}).get('seasonType') or {}).get('name') or ''
    return ROUND_CODES.get(name)


def club_competitor(event, club_id):
    for competitor in competitors_of(event):
        if str((competitor.get('team') or {}).get('id')) == str(club_id):
            return competitor
    return None


def club_advanced(ties, club_id, club_name):
    flags = []
    for tie in ties:
        for competitor in competitors_of(tie):
            if competitor.get('advance') is True:
                flags.append(str((competitor.get('team') or {}).get('id')) == str(club_id))
    if flags:
        return any(flags)
    for tie in ties:
        side = club_competitor(tie, club_id)
        if side and side.get('winner') is True:
            return True
    for tie in ties:
        for competition in (tie or {}).get('competitions') or []:
            for note in competition.get('notes') or []:
                text = (note or {}).get('text') or ''
                if club_name and text.lower().startswith('{0} advances'.format(club_name.lower())):
                    return True
    return False


def ordinal(number):
    suffix = 'th' if 10 <= number % 100 <= 20 else {1: 'st', 2: 'nd', 3: 'rd'}.get(number % 10, 'th')
    return '{}{}'.format(number, suffix)


def league_phase_stats(children, club_id):
    for child in children:
        entries = ((child or {}).get('standings') or {}).get('entries') or []
        for entry in entries:
            if isinstance(entry, dict) and str((entry.get('team') or {}).get('id')) == str(club_id):
                return {stat.get('name'): stat.get('displayValue')
                        for stat in entry.get('stats') or [] if isinstance(stat, dict)}
    return None


def fetch_standings(league):
    response = requests.get('{}/{}/standings'.format(STANDINGS_BASE, league), timeout=2)
    response.raise_for_status()
    children = response.json().get('children')
    return children if isinstance(children, list) else []


def europe_chip(club_id):
    for league in EURO_LEAGUES:
        try:
            children = fetch_standings(league)
        except Exception:
            continue
        stats = league_phase_stats(children, club_id) or {}
        try:
            position = ordinal(int(stats.get('rank')))
        except (TypeError, ValueError):
            continue
        points = stats.get('points')
        if points:
            return {'name': LEAGUE_LABELS[league], 'display': '{} · {} pts'.format(position, points)}
    return None


def result_state(event):
    competitions = (event or {}).get('competitions') or [{}]
    return (((competitions[0] or {}).get('status') or {}).get('type') or {}).get('state')


def league_chip(club_id):
    try:
        children = fetch_standings('eng.1')
    except Exception:
        return None
    stats = league_phase_stats(children, club_id) or {}
    try:
        position = ordinal(int(stats.get('rank')))
    except (TypeError, ValueError):
        return None
    points = stats.get('points')
    if not points:
        return None
    display = '{} · {} pts'.format(position, points)
    goal_difference = stats.get('pointDifferential')
    if goal_difference:
        display += ' · {}'.format(goal_difference)
    return {'name': LEAGUE_LABELS['eng.1'], 'display': display}


def league_form(events, club_id):
    played = sorted((e for e in events if isinstance(e, dict) and result_state(e) == 'post'),
                    key=kickoff_sort_key)[-5:]
    letters = []
    for event in played:
        competitor = club_competitor(event, club_id)
        if not competitor:
            continue
        opponent = next((c for c in competitors_of(event) if c is not competitor), None)
        if competitor.get('winner') is True:
            letters.append('W')
        elif (opponent or {}).get('winner') is True:
            letters.append('L')
        else:
            letters.append('D')
    return ' '.join(letters) if letters else None


def cup_progress(results, upcoming, club_id, club_name):
    played = sorted([e for e in list(results) + list(upcoming) if isinstance(e, dict)],
                    key=kickoff_sort_key)
    codes = []
    for event in played:
        code = round_code(event)
        if code and code not in codes:
            codes.append(code)
    if not codes:
        return None
    latest = codes[-1]
    if any(isinstance(e, dict) and round_code(e) == latest for e in upcoming):
        return latest
    latest_ties = [e for e in results if isinstance(e, dict) and round_code(e) == latest]
    if club_advanced(latest_ties, club_id, club_name):
        return 'Won' if latest == 'F' else latest
    return 'Out · {}'.format(latest)


def last_result(finished, club_id):
    if not finished:
        return None
    event, competition = max(finished, key=lambda pair: kickoff_sort_key(pair[0]))
    competitor = club_competitor(event, club_id)
    opponent = next((c for c in competitors_of(event) if c is not competitor), None)
    scores = [((c or {}).get('score') or {}).get('displayValue') for c in (competitor, opponent)]
    name = ((opponent or {}).get('team') or {}).get('displayName')
    if not all([name, *scores]):
        return None
    return {
        'opponent': name,
        'competition': competition,
        'score': '{}-{}'.format(scores[0], scores[1]),
    }


def fetch_events(league, club_id, fixture):
    url = '{}/{}/teams/{}/schedule?fixture={}'.format(
        BASE_URL, league, club_id, 'true' if fixture else 'false')
    response = requests.get(url, timeout=2)
    response.raise_for_status()
    events = response.json().get('events')
    return [e for e in events if isinstance(e, dict)] if isinstance(events, list) else []


def run(input):
    if not isinstance(input, dict):
        input = {}
    club = compact_team(input.get('team'))
    candidates = []
    primary = first_upcoming(input.get('events'))
    if primary:
        candidates.append((primary, LEAGUE_LABELS['eng.1']))
    chips = []
    strip = []
    upcoming_by_league = {}
    finished = []
    if club.get('name'):
        try:
            league_results = fetch_events('eng.1', club.get('id'), False)
        except Exception:
            league_results = []
        finished.extend((e, LEAGUE_LABELS['eng.1']) for e in league_results if result_state(e) == 'post')
        standing = league_chip(club.get('id'))
        if standing:
            strip.append(standing)
        form = league_form(league_results, club.get('id'))
        if form:
            strip.append({'name': 'Form', 'display': form})
        for league in FETCHED_LEAGUES:
            try:
                upcoming_by_league[league] = fetch_events(league, club.get('id'), True)
            except Exception:
                continue
            event = first_upcoming(upcoming_by_league[league])
            if event:
                candidates.append((event, LEAGUE_LABELS[league]))
        for league in CUP_LEAGUES:
            try:
                results = fetch_events(league, club.get('id'), False)
            except Exception:
                continue
            finished.extend((e, LEAGUE_LABELS[league]) for e in results if result_state(e) == 'post')
            display = cup_progress(results, upcoming_by_league.get(league) or [],
                                   club.get('id'), club.get('name'))
            if display:
                chips.append({'name': LEAGUE_LABELS[league], 'display': display})
        for league in EURO_LEAGUES:
            try:
                results = fetch_events(league, club.get('id'), False)
            except Exception:
                continue
            finished.extend((e, LEAGUE_LABELS[league]) for e in results if result_state(e) == 'post')
        europe = europe_chip(club.get('id'))
        if europe:
            chips.append(europe)
    candidates.sort(key=lambda pair: kickoff_sort_key(pair[0]))
    fixture = build_fixture(*candidates[0]) if candidates else None
    return {
        'has_fixture': fixture is not None,
        'club': club,
        'fixture': fixture,
        'last_result': last_result(finished, club.get('id')),
        'strip': strip,
        'chips': chips,
    }
