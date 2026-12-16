# frozen_string_literal: true

# This plugin's tests, run with `trmnlp test` (add `--report report` for a page of every screen it drew).
# Docs: https://github.com/usetrmnl/trmnlp#testing-plugins
RSpec.describe 'My Plugin' do
  # Canned answers for the requests the plugin makes, its polling urls and its transform's own, e.g.
  #   { 'https://api.example.com/*' => { json: { temperature: 21 } } }
  espn = 'https://site.api.espn.com/apis'
  fixture = ->(name) { JSON.parse(File.read(File.join(__dir__, 'fixtures', "#{name}.json"))) }

  let(:mocks) do
    {
      "#{espn}/site/v2/sports/soccer/eng.1/scoreboard" => { json: fixture.call('espn_eng1_scoreboard_next') },
      "#{espn}/site/v2/sports/soccer/eng.1/scoreboard?dates=20261212" => { json: fixture.call('espn_eng1_scoreboard_last') },
      "#{espn}/v2/sports/soccer/eng.1/standings" => { json: fixture.call('espn_eng1_standings') },
    }
  end

  # The values of the custom fields in src/settings.yml to test with.
  let(:custom_fields) { {} }

  # Every view on TRMNL's devices, a failing API and every select option, checked for page errors and leaked values.
  it_behaves_like 'a publishable recipe'

  # A picture of the full view, compared pixel for pixel on every run. Record it once with
  # `trmnlp test --update` (or the workflow's update_snapshots run) and commit tests/snapshots.
  #
  # it 'looks as it did' do
  #   expect(trmnl.render(mocks:, custom_fields:)).to match_snapshot
  # end

  it 'commits ESPN payloads with the fields the views will need' do
    next_fixture = fixture.call('espn_eng1_scoreboard_next')
    event = next_fixture.fetch('events').first
    expect(event.dig('status', 'type', 'state')).to eq('pre')
    competitors = event.dig('competitions', 0, 'competitors')
    expect(competitors.size).to eq(2)
    expect(competitors).to all(include('score'))
    expect(competitors.map { |c| c.fetch('team') }).to all(include('displayName', 'logo'))

    last_result = fixture.call('espn_eng1_scoreboard_last').fetch('events').first
    expect(last_result.dig('status', 'type', 'state')).to eq('post')
    expect(last_result.dig('competitions', 0, 'competitors').map { |c| c.fetch('score') }).to all(eq('0'))

    entry = fixture.call('espn_eng1_standings').dig('children', 0, 'standings', 'entries', 0)
    names = entry.fetch('stats').map { it.fetch('name') }
    expect(names).to include('rank', 'points', 'pointDifferential')
    expect(entry.fetch('team')).to include('displayName')
  end
end
