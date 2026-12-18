# frozen_string_literal: true

# This plugin's tests, run with `trmnlp test` (add `--report report` for a page of every screen it drew).
# Docs: https://github.com/usetrmnl/trmnlp#testing-plugins
RSpec.describe 'My Team — Premier League' do
  espn = 'https://site.api.espn.com/apis/site/v2/sports/soccer'
  espn_v2 = 'https://site.api.espn.com/apis/v2/sports/soccer'
  fixture = ->(name) { JSON.parse(File.read(File.join(__dir__, 'fixtures', "#{name}.json"))) }

  # A minimal league-phase table in the ESPN shape, holding just the fields the transform reads.
  standings_entry = lambda do |id, name, abbreviation, rank, points|
    {
      'team' => { 'id' => id, 'displayName' => name, 'abbreviation' => abbreviation },
      'stats' => [
        { 'name' => 'gamesPlayed', 'value' => 6.0, 'displayValue' => '6' },
        { 'name' => 'points', 'value' => points.to_f, 'displayValue' => points.to_s },
        { 'name' => 'rank', 'value' => rank.to_f, 'displayValue' => rank.to_s },
      ],
    }
  end
  league_phase_table = lambda do |entries|
    { 'children' => [{ 'name' => 'League Phase', 'standings' => { 'entries' => entries } }] }
  end

  let(:mocks) do
    {
      "#{espn}/eng.1/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_pl') },
      "#{espn}/eng.1/teams/*/schedule?fixture=false" => { json: fixture.call('espn_liverpool_results_pl') },
      "#{espn}/eng.fa/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_facup') },
      "#{espn}/eng.fa/teams/*/schedule?fixture=false" => { json: fixture.call('espn_liverpool_results_facup') },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_carabao') },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=false" => { json: fixture.call('espn_liverpool_results_carabao') },
      "#{espn}/uefa.champions/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_ucl') },
      "#{espn}/uefa.champions/teams/*/schedule?fixture=false" => { json: fixture.call('espn_liverpool_results_ucl') },
      "#{espn}/uefa.europa/teams/*/schedule?fixture=true" => { json: { events: [] } },
      "#{espn}/uefa.europa/teams/*/schedule?fixture=false" => { json: { events: [] } },
      "#{espn_v2}/eng.1/standings" => { json: fixture.call('espn_eng1_standings') },
      "#{espn_v2}/uefa.champions/standings" => { json: fixture.call('espn_liverpool_ucl_standings') },
      "#{espn_v2}/uefa.europa/standings" => { json: league_phase_table.call([standings_entry.call('362', 'Aston Villa', 'AVL', 8, 10)]) },
    }
  end

  # A minimal cup results payload in the ESPN shape, holding just the fields the transform reads.
  cup_tie = lambda do |date, round, home, home_wins, away, away_wins|
    ids = { 'Liverpool' => '364', 'Tottenham Hotspur' => '367', 'AFC Bournemouth' => '349', 'Chelsea' => '363' }
    competitor = lambda do |name, side, wins|
      {
        'homeAway' => side, 'winner' => wins, 'advance' => nil,
        'team' => { 'id' => ids.fetch(name), 'displayName' => name },
        'score' => { 'value' => wins ? 2.0 : 1.0, 'displayValue' => wins ? '2' : '1' },
      }
    end
    {
      'date' => date,
      'seasonType' => { 'name' => round },
      'competitions' => [{ 'notes' => [], 'competitors' => [competitor.call(home, 'home', home_wins), competitor.call(away, 'away', away_wins)] }],
    }
  end

  # A minimal league result in the ESPN shape, holding just the fields the transform reads.
  league_result = lambda do |date, home, home_wins, away, away_wins|
    ids = { 'Liverpool' => '364', 'AFC Bournemouth' => '349', 'Arsenal' => '359' }
    competitor = lambda do |name, side, wins|
      {
        'homeAway' => side, 'winner' => wins,
        'team' => { 'id' => ids.fetch(name) },
        'score' => { 'value' => wins ? 2.0 : 1.0, 'displayValue' => wins ? '2' : '1' },
      }
    end
    {
      'date' => date,
      'competitions' => [{ 'status' => { 'type' => { 'state' => 'post' } }, 'competitors' => [competitor.call(home, 'home', home_wins), competitor.call(away, 'away', away_wins)] }],
    }
  end

  let(:eliminated_carabao) do
    {
      'season' => { 'year' => 2026, 'name' => 'Quarterfinals', 'displayName' => '2026-27 English Carabao Cup' },
      'team' => { 'id' => '364', 'displayName' => 'Liverpool' },
      'events' => [
        cup_tie.call('2026-09-15T19:00Z', 'Third Round', 'Liverpool', true, 'Tottenham Hotspur', false),
        cup_tie.call('2026-12-16T20:00Z', 'Quarterfinals', 'Liverpool', false, 'AFC Bournemouth', true),
      ],
    }
  end

  # The values of the custom fields in src/settings.yml to test with.
  let(:custom_fields) { { 'club' => '364', 'utc_offset' => '0' } }

  # Every view on TRMNL's devices, a failing API and every select option, checked for page errors and leaked values.
  it_behaves_like 'a publishable recipe'

  it 'shows the round reached in each cup while the club is alive' do
    screen = trmnl.render(view: 'full', mocks:, custom_fields:)
    expect(screen).to have_no_problems.and(have_a_mock_for_every_request)
    expect(screen.text).to include('FA Cup').and include('R3').and include('Carabao Cup').and include('QF')
    expect(screen.text).not_to include('R1')
    expect(screen.text).not_to include('R2')
  end

  it 'shows elimination when the club loses its latest tie' do
    out_mocks = mocks.merge(
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=true" => { json: { events: [] } },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=false" => { json: eliminated_carabao },
    )
    screen = trmnl.render(view: 'full', mocks: out_mocks, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('Carabao Cup').and include('Out · QF')
    expect(screen.text).to include('FA Cup').and include('R3')
  end

  it 'marks a cup won once the final is won' do
    won = { 'events' => [cup_tie.call('2027-02-28T20:00Z', 'Final', 'Liverpool', true, 'Chelsea', false)] }
    won_mocks = mocks.merge("#{espn}/eng.league_cup/teams/*/schedule?fixture=false" => { json: won })
    screen = trmnl.render(view: 'full', mocks: won_mocks, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('Carabao Cup').and include('Won')
  end

  it 'omits a cup the source has no ties for' do
    empty = { json: { events: [] } }
    cupless_mocks = mocks.merge(
      "#{espn}/eng.fa/teams/*/schedule?fixture=true" => empty,
      "#{espn}/eng.fa/teams/*/schedule?fixture=false" => empty,
    )
    screen = trmnl.render(view: 'full', mocks: cupless_mocks, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).not_to include('FA Cup')
    expect(screen.text).to include('Carabao Cup').and include('QF')
  end

  it 'shows the European league-phase position while the club is in Europe' do
    screen = trmnl.render(view: 'full', mocks:, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('Champions League').and include('7th · 12 pts')
  end

  it "reads a Europa League club's position from that table instead" do
    europe_mocks = mocks.merge(
      "#{espn_v2}/uefa.champions/standings" => { json: league_phase_table.call([standings_entry.call('86', 'Real Madrid', 'RMA', 1, 18)]) },
      "#{espn_v2}/uefa.europa/standings" => { json: league_phase_table.call([standings_entry.call('364', 'Liverpool', 'LIV', 3, 11)]) },
    )
    screen = trmnl.render(view: 'full', mocks: europe_mocks, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('Europa League').and include('3rd · 11 pts')
    expect(screen.text).not_to include('Champions League')
  end

  it 'puts the cups on the left and the league on the right on one line' do
    screen = trmnl.render(view: 'full', mocks:, custom_fields:)
    expect(screen).to have_no_problems.and(have_a_mock_for_every_request)
    expect(screen.text).to include('FA Cup').and include('Premier League').and include('4th · 26 pts')
    expect(screen.text).not_to include('+6')
    expect(screen.text).not_to include('Form')
    expect(screen).to have_css('.bg--black', count: 5)
    expect(screen).to have_css('.flex--top > .bg--black', count: 2)
    expect(screen).to have_css('.flex--center-y > .bg--black', count: 2)
    expect(screen).to have_css('.flex--bottom > .bg--black', count: 1)
  end

  it 'keeps the rest of the screen when the standings are unavailable' do
    failed = mocks.merge("#{espn_v2}/eng.1/standings" => { status: 500, body: '' })
    screen = trmnl.render(view: 'full', mocks: failed, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).not_to include('4th')
    expect(screen.text).not_to include('26 pts')
    expect(screen.text).not_to include('Form')
    expect(screen).to have_css('.bg--black', count: 5)
    expect(screen.text).to include('FA Cup').and include('R3')
  end

  it 'shows the last result under the hero' do
    screen = trmnl.render(view: 'full', mocks:, custom_fields:)
    expect(screen).to have_no_problems.and(have_a_mock_for_every_request)
    expect(screen.text).to include('Carabao Cup').and include('AFC Bournemouth').and include('4-2')
    expect(screen.text).not_to include('FC Porto')
  end

  it 'keeps the last result through the off-season' do
    offseason = mocks.merge(
      "#{espn}/eng.1/teams/*/schedule?fixture=true" => { json: { 'team' => { 'id' => '364', 'displayName' => 'Liverpool' }, 'events' => [] } },
      "#{espn}/eng.fa/teams/*/schedule?fixture=true" => { json: { events: [] } },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=true" => { json: { events: [] } },
      "#{espn}/uefa.champions/teams/*/schedule?fixture=true" => { json: { events: [] } },
    )
    screen = trmnl.render(view: 'full', mocks: offseason, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('No upcoming fixture scheduled')
    expect(screen.text).to include('4-2')
    expect(screen.text).not_to include('FC Porto')
  end

  it 'omits the last result when the source has no results' do
    scoreless = mocks.merge(
      "#{espn}/eng.1/teams/*/schedule?fixture=false" => { json: { events: [] } },
      "#{espn}/eng.fa/teams/*/schedule?fixture=false" => { json: { events: [] } },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=false" => { json: { events: [] } },
      "#{espn}/uefa.champions/teams/*/schedule?fixture=false" => { json: { events: [] } },
    )
    screen = trmnl.render(view: 'full', mocks: scoreless, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('AFC Bournemouth')
    expect(screen.text).not_to include('4-2')
  end

  it 'keeps the position when the results are unavailable' do
    failed = mocks.merge("#{espn}/eng.1/teams/*/schedule?fixture=false" => { status: 500, body: '' })
    screen = trmnl.render(view: 'full', mocks: failed, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).to include('4th · 26 pts')
    expect(screen.text).not_to include('+6')
    expect(screen.text).not_to include('Form')
    expect(screen).to have_css('.bg--black', count: 0)
  end

  it 'shows the results it has before five league games are played' do
    early = mocks.merge(
      "#{espn}/eng.1/teams/*/schedule?fixture=false" => { json: {
        'team' => { 'id' => '364' },
        'events' => [
          league_result.call('2026-08-15T14:00Z', 'Liverpool', true, 'AFC Bournemouth', false),
          league_result.call('2026-08-22T14:00Z', 'Liverpool', false, 'Arsenal', true),
        ],
      } },
    )
    screen = trmnl.render(view: 'full', mocks: early, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).not_to include('Form')
    expect(screen).to have_css('.bg--black', count: 2)
    expect(screen).to have_css('.flex--top > .bg--black', count: 1)
    expect(screen).to have_css('.flex--bottom > .bg--black', count: 1)
  end

  it 'omits the European section for a club without European football' do
    domestic_mocks = mocks.merge(
      "#{espn_v2}/uefa.champions/standings" => { json: league_phase_table.call([standings_entry.call('86', 'Real Madrid', 'RMA', 1, 18)]) },
    )
    screen = trmnl.render(view: 'full', mocks: domestic_mocks, custom_fields:)
    expect(screen).to have_no_problems
    expect(screen.text).not_to include('Champions League')
    expect(screen.text).not_to include('Europa League')
  end

  it 'shows an honest empty state when no fixture is scheduled anywhere' do
    screen = trmnl.render(mocks: { '*' => { json: { events: [] } } }, custom_fields:)
    expect(screen).to have_no_problems.and(have_no_leaked_text).and(have_ink)
    expect(screen.text).to include('No upcoming fixture scheduled')
  end

  it 'renders the same fixture for every club the installer can pick' do
    TRMNLP::Testing.option_field_values['club'].each do |club_id|
      screen = trmnl.render(view: 'full', mocks:, custom_fields: custom_fields.merge('club' => club_id))
      expect(screen).to have_no_problems.and(have_a_mock_for_every_request)
    end
  end

  it 'commits ESPN payloads with the fields the views will need' do
    %w[espn_liverpool_schedule_pl espn_liverpool_schedule_facup espn_liverpool_schedule_carabao
       espn_liverpool_schedule_ucl].each do |name|
      payload = fixture.call(name)
      expect(payload.dig('team', 'id')).to eq('364')
      expect(payload.dig('team', 'displayName')).to eq('Liverpool')

      event = payload.fetch('events').first
      competitors = event.dig('competitions', 0, 'competitors')
      expect(competitors.size).to eq(2)
      expect(event).to include('date')
      expect(event.fetch('seasonType')).to include('name')
      expect(competitors.map { |c| c.fetch('team') }).to all(include('displayName', 'abbreviation', 'id'))
    end

    next_fixture = fixture.call('espn_eng1_scoreboard_next')
    event = next_fixture.fetch('events').first
    expect(event.dig('status', 'type', 'state')).to eq('pre')
    expect(event.dig('competitions', 0, 'competitors')).to all(include('score'))
    expect(event.dig('competitions', 0, 'competitors').map { |c| c.fetch('team') }).to all(include('displayName', 'logo'))

    last_result = fixture.call('espn_eng1_scoreboard_last').fetch('events').first
    expect(last_result.dig('status', 'type', 'state')).to eq('post')
    expect(last_result.dig('competitions', 0, 'competitors').map { |c| c.fetch('score') }).to all(eq('0'))

    entry = fixture.call('espn_eng1_standings').dig('children', 0, 'standings', 'entries', 0)
    names = entry.fetch('stats').map { it.fetch('name') }
    expect(names).to include('rank', 'points')
    expect(entry.fetch('team')).to include('displayName', 'id')
    liverpool = fixture.call('espn_eng1_standings').dig('children', 0, 'standings', 'entries')
                                              .find { it.dig('team', 'id') == '364' }
    values = liverpool.fetch('stats').to_h { |stat| [stat.fetch('name'), stat.fetch('displayValue')] }
    expect(values).to include('rank' => '4', 'points' => '26')

    league_results = fixture.call('espn_liverpool_results_pl')
    expect(league_results.dig('team', 'id')).to eq('364')
    expect(league_results.dig('team', 'displayName')).to eq('Liverpool')
    played = league_results.fetch('events')
    expect(played.size).to be >= 5
    played.each do |result|
      expect(result.dig('competitions', 0, 'status', 'type', 'state')).to eq('post')
      expect(result.dig('competitions', 0, 'competitors')).to all(include('winner'))
      expect(result.dig('competitions', 0, 'competitors').map { |c| c.fetch('team') }).to all(include('id'))
      expect(result.dig('competitions', 0, 'competitors').map { |c| c.fetch('score') }).to all(include('displayValue'))
    end

    league_phase = fixture.call('espn_liverpool_ucl_standings').dig('children', 0)
    expect(league_phase.fetch('name')).to eq('League Phase')
    ucl_entry = league_phase.dig('standings', 'entries').find { it.dig('team', 'id') == '364' }
    display_values = ucl_entry.fetch('stats').to_h { |stat| [stat.fetch('name'), stat.fetch('displayValue')] }
    expect(display_values).to include('rank' => '7', 'points' => '12')
    expect(ucl_entry.fetch('team')).to include('displayName')

    %w[espn_liverpool_results_facup espn_liverpool_results_carabao espn_liverpool_results_ucl].each do |name|
      payload = fixture.call(name)
      expect(payload.dig('team', 'id')).to eq('364')
      expect(payload.dig('team', 'displayName')).to eq('Liverpool')
      payload.fetch('events').each do |event|
        competitors = event.dig('competitions', 0, 'competitors')
        expect(competitors).to all(include('winner'))
        expect(competitors.map { |c| c.fetch('score') }).to all(include('displayValue'))
        expect(competitors.map { |c| c.fetch('team') }).to all(include('displayName'))
        expect(event.fetch('seasonType')).to include('name')
      end
    end
    carabao_ties = fixture.call('espn_liverpool_results_carabao').fetch('events')
    expect(carabao_ties.size).to eq(3)
    advances = carabao_ties.flat_map { |tie| tie.dig('competitions', 0, 'competitors').map { it['advance'] } }
    expect(advances).to include(true)
    expect(fixture.call('espn_liverpool_results_facup').fetch('events')).to be_empty
  end

  # Every club the picker offers and every season edge, against one trimmed ESPN payload per club
  # (tests/fixtures/clubs/<id>.json, refreshed with fetch.sh in there). PER-55.
  describe 'every club, every season edge' do
    clubs_dir = File.join(__dir__, 'fixtures', 'clubs')
    league_payloads = {
      'eng.1' => %w[schedule_pl results_pl],
      'eng.fa' => %w[schedule_fa results_fa],
      'eng.league_cup' => %w[schedule_carabao results_carabao],
      'uefa.champions' => %w[schedule_ucl results_ucl],
      'uefa.europa' => %w[schedule_uel results_uel],
    }.freeze
    cup_labels = { 'eng.fa' => 'FA Cup', 'eng.league_cup' => 'Carabao Cup' }.freeze
    europe_labels = { 'uefa.champions' => 'Champions League', 'uefa.europa' => 'Europa League' }.freeze

    club_data = Dir.children(clubs_dir).grep(/\A\d+\.json\z/).sort.to_h do |name|
      [File.basename(name, '.json'), JSON.parse(File.read(File.join(clubs_dir, name)))]
    end
    europe_entries = europe_labels.keys.to_h do |league|
      entries = JSON.parse(File.read(File.join(clubs_dir, "standings_#{league.tr('.', '_')}.json")))
                    .dig('children', 0, 'standings', 'entries') || []
      [league, entries]
    end

    name_of = ->(id) { club_data.fetch(id).dig('schedule_pl', 'team', 'displayName') }
    in_europe = ->(id, league) { europe_entries.fetch(league).any? { it.dig('team', 'id') == id } }
    ties_of = ->(data, league) { league_payloads.fetch(league).flat_map { |key| data.fetch(key).fetch('events') } }
    upcoming = lambda do |data|
      league_payloads.filter_map do |league, (schedule_key, _results_key)|
        event = data.fetch(schedule_key).fetch('events').first
        [league, event] if event
      end.min_by { |_league, event| event.fetch('date') }
    end
    ordinal = ->(number) do
      suffix = (10..20).cover?(number % 100) ? 'th' : { 1 => 'st', 2 => 'nd', 3 => 'rd' }[number % 10] || 'th'
      "#{number}#{suffix}"
    end
    league_position = lambda do |id|
      entry = fixture.call('espn_eng1_standings').dig('children', 0, 'standings', 'entries')
                     .find { it.dig('team', 'id') == id }
      stats = entry.fetch('stats').to_h { |stat| [stat.fetch('name'), stat.fetch('displayValue')] }
      "#{ordinal.(stats.fetch('rank').to_i)} · #{stats.fetch('points')} pts"
    end
    last_result_of = lambda do |data, id|
      finished = league_payloads.flat_map { |_league, (_schedule_key, results_key)| data.fetch(results_key).fetch('events') }
      event = finished.max_by { it.fetch('date') }
      club, opponent = event.dig('competitions', 0, 'competitors')
                            .partition { it.dig('team', 'id') == id }.map(&:first)
      "#{club.dig('score', 'displayValue')}-#{opponent.dig('score', 'displayValue')}"
    end

    let(:all_club_mocks) do
      Hash[club_data.flat_map do |id, data|
        league_payloads.flat_map do |league, (schedule_key, results_key)|
          [["#{espn}/#{league}/teams/#{id}/schedule?fixture=true", { json: data.fetch(schedule_key) }],
           ["#{espn}/#{league}/teams/#{id}/schedule?fixture=false", { json: data.fetch(results_key) }]]
        end
      end].merge(
        "#{espn_v2}/eng.1/standings" => { json: fixture.call('espn_eng1_standings') },
        "#{espn_v2}/uefa.champions/standings" => { json: JSON.parse(File.read(File.join(clubs_dir, 'standings_uefa_champions.json'))) },
        "#{espn_v2}/uefa.europa/standings" => { json: JSON.parse(File.read(File.join(clubs_dir, 'standings_uefa_europa.json'))) },
      )
    end

    def draws_cleanly
      have_no_problems.and(have_no_leaked_text).and(have_ink)
                      .and(have_no_text_clamped_with_room_to_spare)
                      .and(have_no_overlapping_text).and(have_no_cut_text)
    end

    club_data.keys.each do |id|
      it "renders #{name_of.(id)} from its own season data" do
        screen = trmnl.render(view: 'full', mocks: all_club_mocks, custom_fields: custom_fields.merge('club' => id))
        expect(screen).to draws_cleanly.and(have_a_mock_for_every_request)

        expect(screen.text).to include(name_of.(id))
        _league, event = upcoming.(club_data.fetch(id))
        event.dig('competitions', 0, 'competitors').each do |side|
          expect(screen.text).to include(side.dig('team', 'displayName'))
        end

        expect(screen.text).to include(league_position.(id))
        cup_labels.each do |league, label|
          if ties_of.(club_data.fetch(id), league).any?
            expect(screen.text).to include(label)
          else
            expect(screen.text).not_to include(label)
          end
        end
        europe_labels.each do |league, label|
          if in_europe.(id, league) || ties_of.(club_data.fetch(id), league).any?
            expect(screen.text).to include(label)
          else
            expect(screen.text).not_to include(label)
          end
        end
      end
    end

    longest = club_data.keys.max_by { |id| name_of.(id).length }
    shortest = club_data.keys.min_by { |id| name_of.(id).length }
    { longest => 'longest', shortest => 'shortest' }.each do |id, edge|
      %w[full half_horizontal half_vertical quadrant].each do |view|
        it "draws the #{view} view for the #{edge} club name, #{name_of.(id)}" do
          screen = trmnl.render(view:, mocks: all_club_mocks, custom_fields: custom_fields.merge('club' => id))
          expect(screen).to draws_cleanly
        end
      end
    end

    it "keeps the hero legible in portrait for the longest name, #{name_of.(longest)}" do
      screen = trmnl.render(view: 'full', orientation: :portrait, mocks: all_club_mocks,
                            custom_fields: custom_fields.merge('club' => longest))
      expect(screen).to draws_cleanly
    end

    it "keeps the June screen from going blank for #{name_of.(longest)}" do
      data = club_data.fetch(longest)
      empty_schedules = league_payloads.keys.to_h do |league|
        ["#{espn}/#{league}/teams/#{longest}/schedule?fixture=true",
         { json: { 'team' => data.fetch('schedule_pl').fetch('team'), 'events' => [] } }]
      end
      screen = trmnl.render(view: 'full', mocks: all_club_mocks.merge(empty_schedules),
                            custom_fields: custom_fields.merge('club' => longest))
      expect(screen).to draws_cleanly
      expect(screen.text).to include(name_of.(longest))
      expect(screen.text).to include('No upcoming fixture scheduled')
      expect(screen.text).to include(last_result_of.(data, longest))
      expect(screen.text).to include(league_position.(longest))
    end

    without_europe = club_data.keys.find do |id|
      europe_labels.keys.none? { |league| in_europe.(id, league) || ties_of.(club_data.fetch(id), league).any? }
    end
    it "omits the European section for a club without it, #{name_of.(without_europe)}" do
      screen = trmnl.render(view: 'full', mocks: all_club_mocks,
                            custom_fields: custom_fields.merge('club' => without_europe))
      expect(screen).to draws_cleanly
      expect(screen.text).not_to include('Champions League')
      expect(screen.text).not_to include('Europa League')
      expect(screen.text).to include(league_position.(without_europe))
    end

    out_of_carabao = club_data.keys.find do |id|
      data = club_data.fetch(id)
      data.fetch('results_carabao').fetch('events').any? && data.fetch('schedule_carabao').fetch('events').empty?
    end
    it "shows elimination for a club out of the Carabao Cup, #{name_of.(out_of_carabao)}" do
      screen = trmnl.render(view: 'full', mocks: all_club_mocks,
                            custom_fields: custom_fields.merge('club' => out_of_carabao))
      expect(screen).to draws_cleanly
      expect(screen.text).to include('Carabao Cup')
      expect(screen.text).to include('Out · ')
    end

    in_champions = club_data.keys.find { |id| in_europe.(id, 'uefa.champions') }
    it "shows the European league phase for a club in it, #{name_of.(in_champions)}" do
      screen = trmnl.render(view: 'full', mocks: all_club_mocks,
                            custom_fields: custom_fields.merge('club' => in_champions))
      expect(screen).to draws_cleanly
      expect(screen.text).to include('Champions League')
      expect(screen.text).to include(/\d+(?:st|nd|rd|th) · \d+ pts/)
    end
  end
end
