# The Bound God: agent TODO

Updated 16 November 2026. Only outstanding work an agent can do alone belongs
here: bug fixes, required improvements and next steps. Hand playtests,
listening, the closed beta, lower-spec machines and publishing are left out
on purpose (they are under Next in [PROGRESS](docs/PROGRESS.md)). Remove a task
when it is done and record it in PROGRESS.

Review basis (16 November): `sim_checks` default suite passes 190 of 190 in
209 s with Godot 4.7.2; the headless editor import exits 0 in 6 s. The
`--long` suite, the soak and the captures were not run, and nothing was
looked at or played.

## 1. Failing long checks

- [ ] **`long_check_the_sect_raises_its_halls`** (five of ten halls in 40
  days, seed 11) has failed since couples began sharing homes. The choice
  between a retune and a longer window is the owner's, so prepare it:
  measure both (food or children's help against a 50 or 60 day window)
  over several seeds, and write the numbers under Known issues so the
  decision is one line.
- [ ] **`long_check_the_key_test`** fails on time alone: fifty meditated
  years take about 85 s against a 60 s budget. Work the listed levers in
  order and re-profile after each: the per-person hourly step (25 s), then
  alchemy wants computed once a day, then crafts and builds per settlement
  (17 s). Coarser steps beyond 25 years change outcomes, so they need the
  20-day consistency check to stay green.
- [ ] **Run `--long` and `tools/soak.gd` once** on 4.7.2 and record every
  result, so the list above is known to be complete.

## 2. Simulation bugs and tuning

- [ ] **The abstract valley starves past 30 people.** Migrants keep arriving
  while food is thin, and fifty silent years now end with 32 present (45
  before weather). Look at the director's migrant score against stores and
  the abstract field count per person; judge by 50-year runs on several
  seeds, not one stream.
- [ ] **Cultivators fill the valley.** Six meditated years on the user's
  save end at the birth cap (60) with 41 in Core Formation and no children.
  Give turnover a lever (departures to branches, a cap share kept for
  births) and check it over generations.
- [ ] **Three homeless at the largest radius.** Tree Hollow at radius 40
  finds no site for its last homeless. Let the site finder fall back to a
  smaller design or a second storey, or let them join another settlement.
- [ ] **Mental breaks run high** in large settlements (over 100 in 45 days,
  mostly hunger and insults). Find the dominant cause with a probe and tune
  it in `data/`, keeping breaks visible but rare.
## 3. Performance

- [ ] **Sim cost is 14.8 ms a tick at 60 people** (4 ms budget; 10x runs at
  a third of its speed). Profile with `tools/profile_sim.gd` and take the
  execute spikes first.
- [ ] **Browser frame times.** `.\publish.ps1 -BuildOnly`, serve the web
  build locally and measure each quality tier in Chrome. Confirm whether
  `scaling_3d_scale` changes anything under the Compatibility renderer in
  the browser; if not, lower the cost another way and say so in the
  settings text.

## 4. Presentation

- [ ] **Hall roofs hide their furniture** from the overlook. Add a cutaway
  when the camera looks into a roofed function building.
- [ ] **The frost lotus is faint against snow** and rain streaks are faint
  at 1080p. Strengthen the tile and the streaks; check by capture.
- [ ] **Snow cover is estimated, not simulated.** Either simulate cover per
  column cheaply or keep the estimate and make it agree with the weather a
  save reloads into.

## Screen fit: a real 1920x1080 layout (from spiritwright, 18 Nov 2026)

Spiritwright (commit `4a335a1`) now lays out at 1920x1080 on a 1080p screen
instead of stretching a 1280x720 layout by 1.5x, so bigger screens show more
room, not bigger text. How it works: `project.godot` has a 1920x1080 viewport
with `stretch/mode="canvas_items"` and `stretch/aspect="expand"`, and
`scripts/ui/screen_fit.gd` (started from `main.gd`'s `_ready` with
`ScreenFit.watch(get_tree().root)`) sets `root.content_scale_size` on every
resize. Windows between 1280x720 and 1920x1080 get one layout unit per
pixel. Larger screens are scaled up so the layout stays at least 1920x1080
(4K doubles), and smaller ones are shrunk to a 1280x720 layout. The Interface
size setting (`content_scale_factor`) still multiplies on top. Use the
toolkit's `res://addons/hatchery/settings/screen_fit.gd` (it also handles
high-DPI screens and takes the smallest layout as an argument) rather than
copying spiritwright's file.

- [ ] Capture every screen (title, settings, the main play screen and each
  panel/overlay) at 1920x1080 and look at them: nothing pinned to the old
  1280 edge, no panel left skinny in the middle of the layout, no text
  overlapping. Screen fit is mounted and the play screen and the 1.5x
  interface scale are checked (18 Nov).

- [ ] Toggle full screen and drag-resize the window mid-screen: anything
  sized once at build time (e.g. `get_viewport_rect()` read in `_ready`)
  must follow `resized`, or it keeps the old width.

## Analytics: anonymous play stats to Hatchery Signals (from one_more_upgrade, 22 Nov 2026)

one_more_upgrade (commits `57848cc` and `19a5af8`) now sends anonymous play
stats to Hatchery Signals, the WebHatchery analytics portal
(`D:\WebHatchery\apps\game_analytics`, live at
`https://webhatchery.au/game_analytics`). The client lives in the toolkit:
`res://addons/hatchery/telemetry/signals_client.gd` (toolkit commit `acd98a2`;
documented under "telemetry" in `godot_toolkit/GODOT_TOOLKIT.md`; the event
contract is `apps/game_analytics/docs/EVENT_CONTRACT.md`). It sends session
start, a heartbeat per minute of active play, session end, once-per-install
milestones and, for run-based games, `run_started` / `run_ended` reports.
Events go out in batches in the background and never block the game. Reports,
milestones and the session end are kept in `user://` until they are delivered.
Every build (editor, local preview, itch, webhatchery.au) sends to the live
portal and tags its source. Reporting is off headless, with `--no-save` or
`--no-analytics`, and when the player turns off "Share anonymous play stats".
Use the toolkit files; do not copy one_more_upgrade's. For a working example,
read one_more_upgrade's `scripts/presentation/main.gd` (search for
`analytics`), `scripts/presentation/settings_flow.gd`,
`scripts/presentation/run_report.gd`, `tools/analytics_check.gd` and the
Analytics line in its `AGENTS.md`.

- [ ] **Register the game (the user's step).** Intake keys come from the
  portal's game registry, not from the game. Ask the user to register the slug
  `bound_god` on the Hatchery Signals dashboard's Games page
  (`https://webhatchery.au/game_analytics/games`, admin login) and to give you
  the key it shows (`hs-` and 48 hex digits). The page also shows the finished
  `data/analytics.json`. Do not make up a key. A batch with an unregistered or
  wrong key gets HTTP 403 and is dropped; the game is not affected. If the key
  is not available yet, do the other steps with
  `"write_key": "unregistered-bound_god"` and leave this box unticked.
- [ ] **Config.** Add `data/analytics.json` with the key from the Games page:
  ```json
  {
  	"schema_version": 1,
  	"endpoint": "https://webhatchery.au/game_analytics/api/v1/events",
  	"game": "bound_god",
  	"write_key": "<the key from the Games page>"
  }
  ```
  The key ships in the build. It identifies the game and is not a secret.
  Check that each preset's `include_filter` in `export_presets.cfg` takes it
  (`data/*.json` or `*.json` already does).
- [ ] **Mount the client.** This game changes scenes (`change_scene_to_*`), so
  a client added to one screen would be freed and start a second session.
  Register it as an autoload instead: a small
  `scripts/presentation/signals_host.gd` that `extends` the toolkit's
  `signals_client.gd` and calls `start()` in its `_ready`, added under
  `[autoload]` in `project.godot`. Screens then call it by its autoload name.
  Wire the setting change and `is_playing` from wherever settings and the
  current screen live. The pattern:
  ```gdscript
  const SignalsClient = preload("res://addons/hatchery/telemetry/signals_client.gd")
  const SignalsConfig = preload("res://addons/hatchery/telemetry/signals_config.gd")
  var analytics: SignalsClient
  # in _ready, once settings are loaded:
  analytics = SignalsClient.new()
  add_child(analytics)
  analytics.is_playing = func() -> bool: return <in gameplay>
  analytics.start("res://data/analytics.json", SignalsConfig.allowed(),
  		bool(<settings>.value(SignalsClient.SETTING_KEY)), false)  # false: no Steam bridge
  ```
  `is_playing`: true while the player is in the world (walking the land,
  building); false on the title, the settings screen and menus. The client
  counts active time only while the window has focus and either `is_playing`
  is true or the player gave input in the last 45 s. The session end is sent
  automatically on quit.
- [ ] **Opt-out setting.** Settings are `scripts/core/settings_store.gd`
  (extends the toolkit's `settings_store.gd`, DEFAULTS at the top). Add the
  toggle to the settings screen that draws its toggles. Add
  `SignalsClient.SETTING_KEY: true` to the defaults, a toggle labelled
  `SignalsClient.SETTING_LABEL` ("Share anonymous play stats") in the Display
  section (or the nearest equivalent), and on a change call
  `analytics.set_enabled(bool(<settings>.value(SignalsClient.SETTING_KEY)))`.
  one_more_upgrade does this in `settings_flow.gd` (DEFAULTS, WORDS and
  sections) and in `main.gd`'s setting-changed handler.
- [ ] **Milestones.** Call `analytics.milestone_once("<name>")` at the first
  meaningful progression moments. Names are stable snake_case ids, sent once
  per installation, and each must answer a design question ("do players get
  past X?"). Do not report every action. Suggested, from the game's own
  progression: `first_mortal_arrived`, `first_disciple`, `sect_founded`,
  `first_building_raised`, `first_tribulation`, and one per saga step from
  `data/saga.json` ids (`saga_<id>_reached`).
- [ ] **Run reports.** None: The Bound God is one continuing world, not runs.
  Skip run reports. If the saga has an ending, call
  `analytics.game_completed()` there.
- [ ] **Check.** Add `tools/analytics_check.gd` (headless, seconds,
  `extends SceneTree`, prints FAIL lines, exits 1). It must check that
  `SignalsConfig.read("res://data/analytics.json", errors)` gives no errors,
  that every milestone name the game uses is snake_case, and, if the game
  sends run reports, that reports built from scripted play pass
  `ReportRules.problems()` (`addons/hatchery/telemetry/report_rules.gd`) and
  survive `JsonIo.whole_numbers(JsonIo.from_bytes(JsonIo.bytes(...)))` with
  their counts still ints. Copy the optional
  `-- --endpoint=http://127.0.0.1:<port>/events` path from one_more_upgrade's
  check, which sends one real batch to a local server and expects 202. Never
  point it at the live portal. Also run the project's parse check and
  `--headless --editor --path . --quit`.
- [ ] **Docs.** Add an Analytics line to `AGENTS.md`, modelled on
  one_more_upgrade's: the client and where it starts, `data/analytics.json`
  and that its key comes from the portal's Games page, what the reports hold
  (ids, counts and flags only, never free text), when reporting is off, and
  the check command. Add the check to the checks list. Capture the settings
  screen with the new toggle and look at it.

## Rules that still hold

- Runtime errors inside the simulation do not fail `sim_checks`: grep every
  run for `SCRIPT ERROR`.
- People decide; no miracle grants a realm or assigns work. Catalogs hold
  only implemented effects.
- Files stay under 800 lines. See `AGENTS.md`.
