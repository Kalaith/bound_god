# The Bound God

A third-person voxel game: the player is the spirit of a sacred tree guarding a cultivation sect that runs itself.

- **Read first:** `README.md`, `docs/GAME_DESIGN.md`, `docs/PROGRESS.md`.
- **Look up when relevant:** `docs/PROJECT_NOTES.md` (invariants, layout, checks, analytics).
- **Screen resolution:** 1920x1080. Compatibility renderer.

## Shared WebHatchery Godot standards

The same in every WebHatchery Godot project; change all together.

- **Size limits:** files stay under 800 lines, functions under 400. Split by responsibility; never squeeze lines together or strip comments to fit.
- **Commits:** commit each feature or fix when it works, and finish with a clean tree. Don't push or publish unless asked.
- **Commit messages:** one present-tense line, under ~100 characters, no trailing period, saying what changed as the player feels it, then a lowercase tag for what it technically is:

  ```
  A prayer at the tree now feeds the god's Favour (shrine favour)
  Builders no longer wall themselves into the cottage they are raising (site reservation fix)
  No script over 800 lines: split main and the ritual screen (refactor)
  ```

- **Code:** Godot 4.7.2, statically typed GDScript. Rules code stays out of the scene tree; balance and content live in `data/`.
- **Visual changes:** 1920x1080 is the only target resolution: design, capture (`--size=1920x1080`) and check at that size, and don't write other sizes into code, docs or TODOs. Capture the screen and look at it before saying it works. Captures go in `docs/verification/`, overwriting the old one.
- **Headless runs:** use `"C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/<script>.gd`. Never `powershell -File Run.ps1 -GameArgs ...`: it drops `--headless` and opens a game window.
- **Toolkit link:** `addons/hatchery` is a junction to `../godot_toolkit`. Before deleting or copying a project, remove it with `cmd /c rmdir addons\hatchery`; a recursive delete goes through it and destroys the toolkit.
