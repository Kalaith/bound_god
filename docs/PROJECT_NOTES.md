# The Bound God project notes

Reference moved out of `AGENTS.md`. Where the two disagree, `AGENTS.md` wins.

This repository holds The Bound God, a third-person voxel game in Godot in which the player is the spirit of a sacred tree guarding a cultivation sect that runs itself: `project.godot`, `scenes/`, `scripts/`, `data/`, `assets/`, `tools/`, the export preset and the documents.

Read before working:

- `docs/GAME_DESIGN.md`: what the game is. Respect its pillars and its Decision / Leaning / Tuning / Later / Open markings.
- `docs/PROGRESS.md`: where work stands, what is built, decisions taken while building, known issues and what is next. With the code, it is the reference for what is built; milestones M0 to M20b are in `docs/PROGRESS_ARCHIVE.md`.

Reference, read when relevant:

- `docs/reference/architecture.md`: the abstract settlement model, data catalogs, performance budget and verification rules. Code comments cite it as "architecture §N".
- `docs/design/art_direction.md`, `docs/design/font_direction.md` and `docs/art/`: the look and the type.
- `docs/reference/npc_system_guide.md`: the Final Landing BDI agent system the people are ported from. Its formulas and values apply unless `PROGRESS.md` or the architecture notes say otherwise. The Rust source is in `D:\WebHatchery\RustGames\finallanding\src` (read only).
- `docs/playtests/`: how to run and record fresh-player sessions.

`docs/` carries a `.gdignore`: Godot does not import it and the export excludes it. Keep design notes, reference images and captures there, not in the project root.

## Product invariants

- The god is bound. The avatar can never leave the presence zone of the shrine it is manifested at, and can be manifested at only one shrine at a time.
- Influence, not obedience. No feature may command an NPC, assign jobs, set work priorities or choose a sect's leaders. Whispers, requests, offered templates, blueprints, blessings and miracles only change what NPCs know, want or can do; the BDI cycle always decides. Scripted beats enter as messages or candidates, never by bypassing deliberation.
- Templates are knowledge, not commands. Offering a design or laying a blueprint never queues construction.
- The god cannot grant advancement. Blessings and miracles change odds or avert one specific failure at a cost; no feature gives a realm, and following a person gives them nothing.
- A structure's function comes from its components, never from its name or a player label.
- The world does not wait. Settlements and sects keep simulating when the god is elsewhere, meditating or dormant.
- Every outcome has a reason. Every NPC change of course is written to its decision log; significant world events are written to the chronicle with their cause.
- No game-over screen. Losing every shrine makes the god dormant and recovery depends on people.
- Hands-on building stays immediate: block edits apply between ticks and re-mesh within a frame.
- The miracle, request, block, realm, tribulation and tree-unlock catalogs stay bounded to implemented effects.

## Project engineering

- **GL Compatibility** renderer (WebGL 2 web build plus Windows). No SSAO or normal buffer: the ink shader finds creases from depth alone.
- Godot executable for playing: `C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe` (see `Run.ps1`).
- Built-in engine features to reach for: ArrayMesh, AStar3D, FastNoiseLite, RandomNumberGenerator, WorkerThreadPool.
- The shared WebHatchery Godot toolkit (`../godot_toolkit`) is linked in as `res://addons/hatchery/` by `..\godot_toolkit\tools\Link-Toolkit.ps1 -ProjectDir .` (a junction, ignored by Git). It is plain preloaded GDScript, not an editor plugin. Bound God uses its balance facade (`core/balance.gd`), text catalog, JSON and data-rule helpers, key and pad bindings and the settings store, the slot store for world saves, synth and voice pool, and the check runner. The game keeps its policy in `scripts/core/` (`settings_store.gd`: settings, actions and how they reach the engine; `save_store.gd`: the world-save files; `text.gd`: the catalog list). Change toolkit code in `../godot_toolkit` under its own AGENTS.md, and run its checks as well as these.
- Target resolution **1920×1080** (`canvas_items` stretch, `expand` aspect). Author UI at 1080p.
- The simulation (`scripts/agents`, `scripts/sim`, `scripts/world`, `scripts/building`) is `RefCounted` data and logic. It also never touches physics. All randomness comes from `sim.rng`. Comparators tie-break on stable ids (`sort_custom` is not stable).
- Agents never mutate the world directly; they push into `Effects`, applied once at the end of the tick.
- Presentation lives in `scripts/presentation`.
- Balance numbers live in `data/balance.json`, read through `res://addons/hatchery/core/balance.gd`; catalogs (`blocks`, `people`, `society`, `templates`, `miracles`, `crops`, `recipes`, and the cultivation catalogs as they land) live in `data/` with `schema_version`.
- All player-facing text lives in JSON text catalogs under `data/`, currently `data/text.json`, `data/text_agents.json` and `data/text_ui.json`. Split text catalogs by responsibility when needed to stay within the file-size limit, updating the loader and validation accordingly.
- Use JSON only for hand-edited data and shareable templates. Simulation saves use `var_to_bytes` on plain dictionaries and arrays.
- The template library also lives under `user://`. Imported templates are untrusted: validate size, palette and shape, and recompute function and bill.
- World collision is layer 2; the avatar is layer 1.

- Analytics: the toolkit's `telemetry/signals_client.gd` (see `GODOT_TOOLKIT.md`), mounted as the `Analytics` autoload (`scripts/presentation/signals_host.gd`, so it survives the title/valley scene change), sends anonymous play stats to Hatchery Signals (`apps/game_analytics`, live at `https://webhatchery.au/game_analytics`, the same endpoint for every build; the source is tagged per build). Config and the build's intake key are in `data/analytics.json`; the key is the one registered for `bound_god` on the portal's Games page (`https://webhatchery.au/game_analytics/games`); rotating it there means rebuilding with the new key. The game is one continuing world, so there are no run reports: only once-per-install milestones (chronicle kinds and saga deeds, listed in `signals_host.gd`) and `game_completed` when the book is closed. Nothing sent holds free text. It is off headless, in captures, with `--no-save`/`--no-analytics`, and when the player switches off "Share anonymous play stats" (Settings, Display).

## Browser shaders and loading

The web build has one thread: whatever opening the valley costs, the page freezes for. A cold browser used to take over 35 s, nearly all of it compiling shaders.

- **Lit shaders are dear.** Godot compiles two full default variants of every distinct lit shader before the ones it draws with (about 2 s each through Direct3D before the page hook below). Everything small and lit wears `figure.gdshader` (`FigureRig.dyed(colour)`, multiplied by vertex colour), solid blocks share `voxel_solid.gdshader`. Don't add a lit `StandardMaterial3D` or a new lit shader; unshaded ones are cheap.
- **No GPU particles.** A `GPUParticles3D` process shader with turbulence took 6 to 8 s to compile. Use `CPUParticles3D`.
- **The page hook** (`html/head_include` of the Web preset) edits shaders as the engine hands them over: it switches off lightmaps, spot lights and area lights, and also omni and directional lights in the default variants, which are never drawn. **A spot light, area light or lightmap will therefore not show in the browser** until its name is taken out of the hook. It also remembers whether the scissor test is on, which the runtime otherwise asks the GPU every frame, making the processor wait for it to finish drawing. Check both after an engine upgrade.
- **Warm-up** (`presentation/warmup.gd`): behind the title, browsers draw each material once and load the game's scripts. Add new on-screen materials there.
- **Sounds are baked**: change the recipes in `tools/bake_audio.gd` and run it; it writes `assets/audio/`.
- `tools/profile_load.gd` times each stage of opening a valley headless, with hashes of the world and its meshes: a faster load must print the same hashes.

## Project checks

- The checks live in `tools/sim_checks.gd` (on the toolkit's `testing/check_runner.gd`), a headless scenario runner for the simulation (`--headless --path . --script res://tools/sim_checks.gd`). It prints PASS/FAIL and exits non-zero on failure. Add a scenario when a simulation feature lands, in the style of the existing scenarios in `tools/checks/` (architecture §4).
- `tools/analytics_check.gd` checks `data/analytics.json` and that every milestone name is snake_case (seconds; `-- --endpoint=http://127.0.0.1:<port>/events` also sends a batch to a local server and expects 202; never point it at the live portal).

## Commit voice

Commit lines speak in the voice of the bound god: what changed as it is felt in the valley. Milestone commits take the milestone id as their tag, e.g. `(M25)`.

```
The valley rises from the seed, the same hills every time (voxel world generation)
Villagers remember berries they have seen and forget the ones that are gone (agent beliefs)
The ridge shrine falls when raiders break its altar, and the chronicle remembers why (desecration)
```

## Publishing

Publishing requires separate authorisation.

- `publish.ps1` and `publish-itch.ps1` are the shared templates from `../godot_toolkit/templates/`; the work lives in `../godot_toolkit/publishing/Publisher.ps1` (override the location with `-ToolkitDir`). The download page comes from the toolkit's `publishing/download.html`; a `tools/publishing/download.html` here would override it.
- `publish.ps1` exports the web build (and `bound_god_windows.zip` with `-Windows`) and deploys it to `PREVIEW_ROOT/games/bound_god` (or production / FTP), then records the deployment in Project Roost. `-DryRun` changes nothing; `-BuildOnly` only builds and is fine for verification.
- `publish-itch.ps1` pushes the last build to the itch Windows channel set in `publish.json`.
- Exports need the **standard (non-mono)** Godot 4.7.2 console editor, matching the installed export templates: pass `-GodotExe`, set `GODOT_EXE`, or install it at `C:\Program Files\Godot`. `Run.ps1` uses the same editor for playing.
