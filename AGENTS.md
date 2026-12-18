
## Project Overview

A plugin for Trmnl that shows a Premier League teams stats and next match.

### Structure

| Path | Purpose |
|---|---|
| `src/` | Everything functional: `settings.yml` manifest, `transform.py`, four `*.liquid` views, `shared.liquid` partial |
| `tests/` | `plugin_spec.rb` — the whole suite; |
| `bin/trmnlp` | Bash shim for the CLI: prefers gem-installed `trmnl_preview`, falls back to Docker `trmnl/trmnlp` |
| `.github/workflows/trmnl.yml` | CI: lint, dockerized test, manual push to device |

### Notable Files
- `src/settings.yml` — plugin manifest: polling config, name, refresh cadence, custom fields
- `src/transform.py` — the transform: if we need to transforms data or combine datasets, returns a JSON-serialisable value (`run(input)` receives the `trmnl` namespace).
- `.trmnlp.yml` — local dev config: watch list, custom-field test values, variable overrides


## Development Commands

| Purpose | Command |
|---|---|
| Install deps | `bundle install` |
| Lint | `trmnlp lint` |
| Test | `trmnlp test --report report` (writes `report/`) |
| Live preview | `trmnlp serve` (auto-reload per `.trmnlp.yml` `watch:` list) |
| Deploy | `trmnlp push --force` (needs `TRMNL_API_KEY`) |
| Sync hosted recipe | `trmnlp pull` (regenerates `src/settings.yml`) |

CI (`.github/workflows/trmnl.yml`) runs lint + dockerized tests on every PR/push to `main` (manual dispatch runs them on any branch); `trmnlp push --force` runs only on manual `workflow_dispatch` from `main`.

## Code Conventions & Common Patterns

- **View filenames are framework defined** (`full`, `half_horizontal`, `half_vertical`, `quadrant`): they map to device screen sizes. Never rename or delete one — the size→view mapping and the publishable-recipe test break.
- **Use TRMNL design-system classes** in views (`layout--col`, `layout--center`, `title--large`, `title_bar`); see existing placeholders in `src/full.liquid`.
- **`Naming` is a rename chain**: `settings.yml` `name:`, the `title_bar` `<span class="title">` in all four views, and `RSpec.describe 'xyz'` in `tests/plugin_spec.rb` must change together.
- **Custom fields** declared in `settings.yml` need values in two places: `.trmnlp.yml` `custom_fields:` and the `custom_fields` let in `tests/plugin_spec.rb`.
- `settings.yml` booleans are quoted strings (`dark_mode: 'no'`), not YAML bools.
- `transform.py` must define `def run(input)`; the transform runs automatically whenever the file exists (`transform_runtime: disabled` in `.trmnlp.yml` turns it off).
- `.trmnlp.yml` `{{ env.VARIABLE }}` interpolation is the only environment mechanism.
- Ruby files start with `# frozen_string_literal: true`.


## Testing & QA

- Single spec `tests/plugin_spec.rb`: `it_behaves_like 'a publishable recipe'` renders every view at all device sizes, simulates a failing API, iterates select options, and asserts no page errors or leaked values.
- HTTP stubbing is in-memory via the `mocks` let: URL glob → response, and a transform's own requests need `mocks:` passed to `trmnl.transform` / `trmnl.render` directly.
- Do not create snapshot tests (`expect(trmnl.render(mocks:, custom_fields:)).to match_snapshot`). They're fragile and prone to failing on every change.

### running tests

Use this command to run tests:

```bash
MOZ_DISABLE_CONTENT_SANDBOX=1 MOZ_DISABLE_GPU_SANDBOX=1 MOZ_DISABLE_RDD_SANDBOX=1 \
MOZ_DISABLE_SOCKET_SANDBOX=1 MOZ_DISABLE_UTILITY_SANDBOX=1 \
./bin/trmnlp test --report report
```

## Work tracker
Tool: Linear
Project: trmnl-my-team
Backlog: Backlog
