#!/usr/bin/env bash
# Fetches the live ESPN payloads for every club in src/settings.yml and trims each to the
# fields the transform reads, one JSON per club under tests/fixtures/clubs/<id>.json.
set -euo pipefail
cd "$(dirname "$0")/../../.."

SITE='https://site.api.espn.com/apis/site/v2/sports/soccer'
V2='https://site.api.espn.com/apis/v2/sports/soccer'
IDS=$(ruby -ryaml -e 'y=YAML.safe_load_file("src/settings.yml", aliases: true); y["custom_fields"].each { |f| next unless f["keyname"]=="club"; f["options"].each { |o| o.each { |k,v| puts "#{v} #{k}" } } }')
mkdir -p tests/fixtures/clubs

ev='def ev: {
  date: .date,
  seasonType: {name: (.seasonType.name // null)},
  competitions: [(.competitions[0] // {}) | {
    notes: [(.notes // [])[] | {headline: (.headline // null), text: (.text // null)}],
    status: {type: {state: (.status.type.state // null)}},
    competitors: [(.competitors // [])[] | {
      homeAway: .homeAway,
      winner: (.winner // null),
      advance: (.advance // null),
      score: {value: (.score.value // null), displayValue: (.score.displayValue // null)},
      team: {id: (.team.id // null), displayName: (.team.displayName // null), abbreviation: (.team.abbreviation // null), logo: (.team.logo // null)}
    }]
  }]
};'

while read -r id name; do
  echo "== $id $name"
  out="tests/fixtures/clubs/${id}.json"
  tmp=$(mktemp)
  echo '{' > "$tmp"
  first=1
  fetch() { # league fixture key
    local league=$1 fx=$2 key=$3
    local url="${SITE}/${league}/teams/${id}/schedule?fixture=${fx}"
    local code
    code=$(curl -sf -o /tmp/fetch.json -w '%{http_code}' "$url") || { echo "  SKIP $key (curl fail)"; return; }
    [ "$code" = 200 ] || { echo "  SKIP $key ($code)"; return; }
    local jq_filter
    if [ "$fx" = true ]; then
      jq_filter="${ev} {team: {id: .team.id, displayName: .team.displayName, abbreviation: .team.abbreviation, logo: .team.logo}, season: {year: .season.year, displayName: .season.displayName}, events: [(.events // []) | sort_by(.date) | .[0] | select(. != null) | ev]}"
    else
      jq_filter="${ev} {team: {id: .team.id, displayName: .team.displayName, abbreviation: .team.abbreviation, logo: .team.logo}, season: {year: .season.year, displayName: .season.displayName}, events: [(.events // []) | map(select((.competitions[0].status.type.state // \"\") == \"post\")) | sort_by(.date) | .[-6:][] | ev]}"
    fi
    local payload
    payload=$(jq -c "$jq_filter" /tmp/fetch.json)
    [ "$first" = 1 ] || echo ',' >> "$tmp"
    first=0
    printf '"%s": %s' "$key" "$payload" >> "$tmp"
    echo "  ok $key ($(echo "$payload" | wc -c) bytes)"
    sleep 0.15
  }
  fetch eng.1 true schedule_pl
  fetch eng.1 false results_pl
  fetch eng.fa true schedule_fa
  fetch eng.fa false results_fa
  fetch eng.league_cup true schedule_carabao
  fetch eng.league_cup false results_carabao
  fetch uefa.champions true schedule_ucl
  fetch uefa.champions false results_ucl
  fetch uefa.europa true schedule_uel
  fetch uefa.europa false results_uel
  echo '}' >> "$tmp"
  jq . "$tmp" > "$out"
  rm -f "$tmp"
done <<< "$IDS"

echo "== standings"
IDS_ONLY=$(echo "$IDS" | cut -d' ' -f1 | jq -R . | jq -sc .)
for league in uefa.champions uefa.europa; do
  key=$(echo "$league" | tr '.' '_')
  curl -sf "${V2}/${league}/standings" -o /tmp/standings.json
  jq --argjson ids "$IDS_ONLY" -c '
    def ev: {team: {id: .team.id, displayName: .team.displayName, abbreviation: .team.abbreviation},
             stats: [.stats[] | select(.name == "rank" or .name == "points" or .name == "gamesPlayed") | {name: .name, value: .value, displayValue: .displayValue}]};
    {children: [{name: (.children[0].name // "League Phase"),
                 standings: {entries: [.children[0].standings.entries[] | select((.team.id // "") as $id | $ids | index($id)) | ev]}}]}' \
    /tmp/standings.json > "tests/fixtures/clubs/standings_${key}.json"
  echo "  ${league}: $(jq '[.children[0].standings.entries[] | .team.id] | join(",")' tests/fixtures/clubs/standings_${key}.json)"
  sleep 0.15
done
