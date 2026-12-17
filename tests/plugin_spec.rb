# frozen_string_literal: true

# This plugin's tests, run with `trmnlp test` (add `--report report` for a page of every screen it drew).
# Docs: https://github.com/usetrmnl/trmnlp#testing-plugins
RSpec.describe 'My Team — Premier League' do
  espn = 'https://site.api.espn.com/apis/site/v2/sports/soccer'
  fixture = ->(name) { JSON.parse(File.read(File.join(__dir__, 'fixtures', "#{name}.json"))) }

  let(:mocks) do
    {
      "#{espn}/eng.1/teams/*/schedule*" => { json: fixture.call('espn_liverpool_schedule_pl') },
      "#{espn}/eng.fa/teams/*/schedule*" => { json: fixture.call('espn_liverpool_schedule_facup') },
      "#{espn}/eng.league_cup/teams/*/schedule*" => { json: fixture.call('espn_liverpool_schedule_carabao') },
      "#{espn}/uefa.champions/teams/*/schedule*" => { json: fixture.call('espn_liverpool_schedule_ucl') },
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
  end
end
