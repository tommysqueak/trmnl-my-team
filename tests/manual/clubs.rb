# frozen_string_literal: true

# One-off manual checks, excluded from the default run. Render them with:
#   trmnlp test tests/manual/clubs.rb
# Every club the picker offers and every season edge, against one trimmed ESPN payload per club
# (tests/fixtures/clubs/<id>.json, refreshed with fetch.sh in there). PER-55.
RSpec.describe 'My Team — Premier League' do
  espn = 'https://site.api.espn.com/apis/site/v2/sports/soccer'
  espn_v2 = 'https://site.api.espn.com/apis/v2/sports/soccer'
  fixture = ->(name) { JSON.parse(File.read(File.join(__dir__, '..', 'fixtures', "#{name}.json"))) }

  let(:custom_fields) { { 'club' => '364', 'utc_offset' => '0' } }

  describe 'every club, every season edge' do
    clubs_dir = File.join(__dir__, '..', 'fixtures', 'clubs')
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
