# AGENTS.md

Phoenix 1.8 / Ecto / SQLite, server-rendered (no custom LiveViews on `master`). Assets are bundled with esbuild only; there is no npm/Node build.

## Setup and commands

- Toolchain is pinned in `.tool-versions`; run `mise install` before anything else. Keep the versions in `Dockerfile` in sync when upgrading.
- Setup: `mix deps.get && mix ecto.setup`
- Dev server: `iex -S mix phx.server` (http://localhost:4000; esbuild watcher starts automatically)
- Dev data (optional): `mix run priv/repo/dev_seeds.exs` — creates the `username` / `password` login. `mix ecto.setup` only runs `priv/repo/seeds.exs`, which is empty.
- Verify: `mix format --check-formatted` and `mix test`
- Single test: `mix test test/my_personal_space_web/controllers/quotes_controller_test.exs:12`
- Reset database: `mix ecto.reset`; production assets: `mix assets.deploy`

## Testing and database quirks

- `mix test` runs the `test` alias, which creates and migrates the database before running tests.
- Dev and test share `db/my_personal_space.db` (gitignored). Tests use the SQLite sandbox and roll back changes, so keep DB tests synchronous (`async: true` is not used).
- Use existing fixtures in `test/support/fixtures/` and `UserFixtures.authenticated_conn/1` rather than building users/sessions manually.
- There is no CI or pre-commit config; run formatting and tests locally.

## Architecture

- Domain logic lives in `lib/my_personal_space/contexts/`; Ecto schemas and `build/2` changesets live in `lib/my_personal_space/models/`. Do not put business logic in controllers or create conventional Phoenix context modules elsewhere.
- Web code is all under `lib/my_personal_space_web/controllers/`: each resource has `<name>_controller.ex`, `<name>_html.ex`, and `<name>_html/*.heex`. Views use `use MyPersonalSpaceWeb, :html` with `Phoenix.Template.embed_templates/1`; follow that split for new pages.
- Controllers use verified routes (`~p"/..."`); `use MyPersonalSpaceWeb, :controller` wires them plus `LayoutHTML`.
- UI is Bootstrap 4 (e.g. `btn btn-primary`, `form-group`), not the default Phoenix Tailwind setup. Reuse `<.bootstrap_form>`, `<.input>`, and `<.button>` from `components/core_components.ex`.
- Authentication is the session key `:user_id`. Most protected actions use `plug Authenticate when action not in [...]` inside the controller, not a router pipeline.

## Data and config gotchas

- Quote URLs use `permalink` for show; edit/update/delete use the numeric `id`.
- `Quote.build/2` generates the permalink and renders `text` to `text_rendered` with MDEx. Templates render `text_rendered` with `raw/1` when present; do not maintain it by hand.
- Search uses SQLite FTS5 external-content tables (`authors_index`, `quotes_index`) kept current by SQL triggers from `priv/repo/migrations/20240316235017_add_indexed_tables.exs`. Never insert/update index rows from application code, and route search terms through `MyPersonalSpace.Search` (it escapes FTS syntax).
- Env-backed config (notification tokens, `run_migrations`) uses Confex; read it with `Confex.get_env/2`, not `System.get_env/1`.
- Production runs migrations automatically at boot (`run_migrations: true` in `config/prod.exs` + `MyPersonalSpace.Release.migrate/0`) and requires `SECRET_KEY_BASE`.

## Deploying

- `Dockerfile` builds a release with `mix compile && mix assets.deploy && mix release`; it does not run tests.
- Deploy is manual: build/push `ghcr.io/brian-petersen/my-personal-space:latest`, then roll the k8s pod (manifests are not in this repo). See `README.md` for the image login prerequisite and remote `iex` command.
