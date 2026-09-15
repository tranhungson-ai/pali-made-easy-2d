# Implement task — Bounded hygiene delivery (Godot-Game)

Pinned dispatch: harness `agy`, model `gemini-3.8-flash-high`, effort `high`.
If your session model/effort differs, record the actual values in the handoff
Harness line. Work in `D:\Project\Godot-Game` (folder workspace, Orca-tracked).

## Target

- `.gitignore` (edit)
- `scenes/Main.tscn` (delete — dead scene, approved)
- `export_presets.cfg` (create — minimal stub)
- `git init -b main` + one initial commit (environment setup, approved)

## Change

1. `.gitignore`: cover `.godot/`, `.setup-tmp-addon/`, `.tmp_pdf/`,
   `root_probe3.txt`. Keep existing lines. Do NOT delete the ignored files.
2. Delete `scenes/Main.tscn`. It references `res://scripts/main.gd`, which
   does not exist; nothing references the scene (`run/main_scene` is
   `res://scenes/boot/Boot.tscn`).
3. Create `export_presets.cfg`: minimal Godot 4 stub with `config_version=`,
   one `[preset.0]` (Windows Desktop, runnable, `export_path` pointing
   OUTSIDE the repo, e.g. `../Godot-Game-builds/Godot-Game.exe`).
   This stub is NOT claimed export-tested (see R4).
4. `git init -b main`, then stage and create ONE initial commit.
   Write `.gitignore` before staging so ignored trees never enter history.

## Constraints

- Touch ONLY the paths above. `RESTORE.md` mentions `scenes/Main.tscn` but
  is OUT of scope — leave it; the reviewer will log it out-of-scope.
- NEVER stage `dely-prompt-impl.md` or `dely-handoff-impl.md`.
- No push, no remote, no merge, no force-push, no stash, no reset, no
  cleanup deletes beyond `scenes/Main.tscn`.
- Observe each red/green transition below before/after changing behaviour.

## Observable acceptance (run every instrument; cite command + output)

- R1 red now: `git status` fails (`fatal: not a git repository`). Green
  after: `git status --porcelain=v1 -b` succeeds on branch `main`.
  Rejects: a faked `.git/` dir without a valid repo (status still fails).
- R2 red now: `Select-String -Pattern "scripts/main\.gd"` hits
  `scenes/Main.tscn:3`. Green after: repo-wide grep for
  `Main\.tscn|scripts/main\.gd` (excluding `.git/` and `dely-prompt-*.md`,
  `dely-handoff-*.md`) returns empty. Rejects: deleting the scene while a
  reference survives elsewhere.
- R3 green after: `git check-ignore -v` reports a matching pattern for
  EACH of `.godot/x`, `.setup-tmp-addon/x`, `.tmp_pdf/drill.png`,
  `root_probe3.txt`. Rejects: a misspelled pattern (e.g. `.tmp-pdf/`)
  that leaves a path unignored.
- R4 red now: `Test-Path export_presets.cfg` is False. Green after: file
  exists AND contains `config_version=` AND `[preset.0]` AND `platform=`.
  Rejects: an empty file (passes existence, fails content).
  NOT observed: Godot actually accepting the preset — human checks the
  Export dialog; record this limit.
- R5 green after: `git status --porcelain` shows no modified gameplay or
  content files; `git ls-files | Select-String "^\.godot/"` is empty
  (ignored trees never committed). Rejects: an unrelated reformat or a
  committed `.godot/` tree.

## Handoff

Write `dely-handoff-impl.md` (same folder, never stage it) with EXACTLY:

```text
Status: DONE | BLOCKED | NEEDS_REPLAN
Harness:            actual agent, model, effort
Baseline:           no git repo before (git status fatal); initial commit adds full tree
Changed paths:
Contract coverage:  R1..R5 with command + output each
Verification:       dispatch-bound commands run, outputs, outcomes
Deviations from plan:
Residue:            name the check that returned empty, with command
Git state:          git log --oneline -3 + git status --porcelain
END OF HANDOFF
```

`END OF HANDOFF` is the last line. Then report completion through your
normal supervised-channel mechanism and idle; do not start new work.
