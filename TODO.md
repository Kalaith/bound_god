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
- [ ] **People never build storage chests** themselves; only an offered
  storehouse adds them. Add a want for chests when the stores overflow.
- [ ] **Weeds outpace weeding** on large fields (37 weedy crops in a day,
  halving yields). Scale the weeding want with field size.
- [ ] **Mental breaks run high** in large settlements (over 100 in 45 days,
  mostly hunger and insults). Find the dominant cause with a probe and tune
  it in `data/`, keeping breaks visible but rare.
- [ ] **A pinned person in a frozen region does not wake the god**, and the
  chronicle screen shows only the current region. Fix both in the campaign
  layer with a check each.
- [ ] **Shrine and settlement names are stored worded** in the language the
  world was made in. Store label keys as sect names do, and migrate saves.

## 3. Performance

- [ ] **Building-site search hitches** for about 160 ms in one tick. Spread
  the search across ticks or cache candidate sites per settlement.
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

## 5. Docs

- [ ] **Prune Known issues in PROGRESS.** The entries about the 4.2.2
  tooling, Mono `Run.ps1` and `--editor --quit` not finishing are stale on
  4.7.2 (the import exits 0), and the M19b failure is listed twice.
- [ ] **`docs/PROGRESS.md` is 129 KB** in very long lines. Move finished
  milestones M0 to M20 into an archive file so the live file is readable.

## Rules that still hold

- Runtime errors inside the simulation do not fail `sim_checks`: grep every
  run for `SCRIPT ERROR`.
- People decide; no miracle grants a realm or assigns work. Catalogs hold
  only implemented effects.
- Files stay under 800 lines. See `AGENTS.md`.
