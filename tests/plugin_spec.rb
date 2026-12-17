# frozen_string_literal: true

# This plugin's tests, run with `trmnlp test` (add `--report report` for a page of every screen it drew).
# Docs: https://github.com/usetrmnl/trmnlp#testing-plugins
RSpec.describe 'My Team — Premier League' do
  espn = 'https://site.api.espn.com/apis/site/v2/sports/soccer'
  fixture = ->(name) { JSON.parse(File.read(File.join(__dir__, 'fixtures', "#{name}.json"))) }

  let(:mocks) do
    {
      "#{espn}/eng.1/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_pl') },
      "#{espn}/eng.fa/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_facup') },
      "#{espn}/eng.fa/teams/*/schedule?fixture=false" => { json: fixture.call('espn_liverpool_results_facup') },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_carabao') },
      "#{espn}/eng.league_cup/teams/*/schedule?fixture=false" => { json: fixture.call('espn_liverpool_results_carabao') },
      "#{espn}/uefa.champions/teams/*/schedule?fixture=true" => { json: fixture.call('espn_liverpool_schedule_ucl') },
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

  # A picture of the full view, compared pixel for pixel on every run. Record it once with
  # `trmnlp test --update` (or the workflow's update_snapshots run) and commit tests/snapshots.
  it 'looks as it did' do
    expect(trmnl.render(mocks:, custom_fields:)).to match_snapshot
  end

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
    expect(names).to include('rank', 'points', 'pointDifferential')
    expect(entry.fetch('team')).to include('displayName')

    %w[espn_liverpool_results_facup espn_liverpool_results_carabao].each do |name|
      payload = fixture.call(name)
      expect(payload.dig('team', 'id')).to eq('364')
      payload.fetch('events').each do |event|
        competitors = event.dig('competitions', 0, 'competitors')
        expect(competitors).to all(include('winner'))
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
end
