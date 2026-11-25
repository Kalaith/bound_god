# The Bound God: agent TODO

## Next agent tasks for Steam

- [ ] Verify a packaged valley can resume after meditation. In an isolated profile, save a
  populated settlement in the Windows build, exit, Continue and advance one more day.
  Compare the date, residents and buildings at the save boundary and check the log for
  simulation errors. Record the build hash beside the long-run baseline.

## 1. Failing long checks

Ordered by the 2026-11-26 baseline (PROGRESS, Known issues): a death first,
then the two building exits, then time. All on seed 11.

- [ ] **`long_check_a_village_farms_through_its_first_winter`**: Wilm Birch
  starved within the 40 days (the detailed sim, eight arrivals at Ridge
  Hamlet). Find the day, the stores and why he did not eat.
- [ ] **`long_check_the_sect_takes_up_alchemy`**: thunder root by day 4 and an
  alchemy room by day 7, but no alchemy hall in 60 days. Find what the hall's
  proposal waits on (site, stone, members) and whether the sect's sites go to
  cottages first, as in the halls check below.
- [ ] **`long_check_the_sect_raises_its_halls`** (five of ten halls in 40
  days, seed 11; 3 on 2026-11-26) failed after couples began sharing homes. Compare extra food or
  children's help with extending the window to 50 or 60 days. Record the
  hall count for each variant on the same seeds in Known issues.
- [ ] **`long_check_the_key_test`** fails on time alone: fifty meditated
  years take about 82-85 s against a 60 s budget. Work the listed levers in
  order and re-profile after each: the per-person hourly step (25 s), then
  alchemy wants computed once a day, then crafts and builds per settlement
  (17 s). Coarser steps beyond 25 years change outcomes, so they need the
  20-day consistency check to stay green.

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

## Rules that still hold

- Runtime errors inside the simulation do not fail `sim_checks`: grep every
  run for `SCRIPT ERROR`.
- People decide; no miracle grants a realm or assigns work. Catalogs hold
  only implemented effects.
- Files stay under 800 lines. See `AGENTS.md`.
