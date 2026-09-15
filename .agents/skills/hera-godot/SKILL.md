---
name: hera-godot
description: >-
  Drive a LIVE Godot 4.7 editor through the `hera` CLI to build and QA a game:
  read and edit the scene tree, nodes, scripts and signals, run the game, inject
  input, capture and analyse screenshots. Use whenever a request involves a Godot
  project, the Godot editor, or a running Godot game. Triggers (vi): "điều khiển
  Godot", "tạo game Godot", "dựng scene", "sửa node Godot", "chạy thử game",
  "QA game", "chụp screenshot game", "kiểm tra UI game". Also triggers on "Hera"
  or "hera-godot".
whenToUse: >-
  Any Godot work that needs live editor or running-game facts: inspect scene, node
  or UI state; add, change, reparent or remove nodes; attach scripts; wire signals;
  run a scene; prove gameplay or UI behaviour; capture and analyse a screenshot.
---

# Hera: live Godot workflow

`hera` talks to the **running** Godot editor over localhost HTTP. Its output is the
source of truth for live scene and runtime state — never infer that state from
project files, and never hand-edit a `.tscn` while the editor has it open.

## Environment (this machine)

```powershell
# Moi lan goi shell la mot tien trinh moi - khai bao lai moi lan.
$hera = "D:\Project\tools\hera\hera.exe"
& $hera status
```

- Godot and the hera CLI are portable under `D:\Project\tools\`. The game project is
  `D:\Project\Godot-Game`. Editor data may live in `D:\Project\tools\godot\editor_data\`
  (self-contained mode).
- **You never launch the Godot editor.** It is a GUI app the human starts by running
  `D:\Project\tools\godot\Open-Project.cmd`. If `status` finds no editor, ask the human
  to run that file — do not start Godot yourself, and do not substitute reading editor
  state from project files.
- **Where you are matters.** In a session whose workspace is `D:\Project\Godot-Game`
  you can both edit files directly and drive `hera`. In any other session, `hera` still
  works (the editor performs the writing), but direct file writes under `D:\Project`
  are denied by the sandbox. For file-level work, ask the human to open the session
  rooted at `D:\Project\Godot-Game`.

## Start

1. `& $hera status`. No editor → ask the human to run `Open-Project.cmd`. Several
   editors → `& $hera instances`, then add `--instance <pid>` to every mutation.
2. Before UI work: `& $hera guidance ui` and follow the mode it returns.
3. Editor PID and game PID are separate. `--instance` selects the editor; use
   `& $hera game instances` then `game --pid <pid> <subcommand>` to select one game.
   `--instance`/`--pid` do not isolate `user://`; if `shared_user_data` is set, split
   user data before running games in parallel.

## Keep reads small, writes safe

- Prefer `& $hera --ids scene tree`, `node get --prop/--props`, scoped `game ui tree`,
  and `game qa discover` before dumping a whole tree.
- `node add/set/remove` and `signal connect/disconnect` are recorded as undoable editor
  steps — prefer them to `eval`, which can have side effects and is not undoable.
- Scene, resource, script, import and project-setting commands persist to disk.
  `game node set/call`, `game click` and `game input` affect only the running game and
  vanish when it stops.
- After a direct `.tscn` edit: stop the game, `& $hera scene reload`, then save through
  the editor. Keep one editor per project.
- GDScript only on this machine (no .NET/C#): create scripts as `.gd`. `script current`
  cannot observe focus inside an external IDE.

## Prove the result

- After each edit, read the changed property or node back.
- After a run, read `& $hera output --type error` or `& $hera diagnostics`. These work
  **while the game is running** only because of the local log-read patch below; without
  it they report `available: false` during a run and only work after `hera stop`.
- Validate a GDScript file on disk with `& $hera script validate res://path.gd` — it runs
  the connected editor's engine, so no headless Godot is needed. Loading dependencies can
  execute code.
- For visual/UI work use `game ui tree`, semantic `game click`, and
  `& $hera screenshot --runtime --analyze`. The capture size is the live viewport, not the
  project resolution — do not upscale.
- For stated requirements, prefer a `game qa --file` scenario with `requirements` and
  per-step `covers`.
- Never print or commit `HERA_AGENT_GODOT_TOKEN`. Hera sends a configured token by itself.
- Full command surface: [references/docs-pointers.md](references/docs-pointers.md).

## Log reading patch (required for in-run output)

`hera output` / `hera diagnostics` used to fail with `available: false` and "Log file
is missing or unreadable" **while a game was running**. Cause: the game holds
`user://logs/godot.log` open for writing and Godot's `FileAccess.READ` open asks
Windows for a share mode that conflicts with that writer, so the open returns null even
though `FileAccess.file_exists()` is true and PowerShell reads the file fine. Stopping
the game made it work, which is what identified it as a lock and not a config problem.

Fixed locally by `core/log_reader.gd`: try `FileAccess` first, then read through the OS
(`cmd /c type`), whose sharing coexists with the running writer. Both `tools/output_tool.gd`
and `tools/diagnostics_tool.gd` use it. It still reports `available: false` when both
paths fail, so a false "all clear" is never produced.

Patch set and re-apply script: `D:\Project\hera-log-patch\apply.ps1`

If the patch is lost (for example after an addon upgrade), the symptom is
`hera diagnostics` returning `available: false` during a run while the file exists.
Re-apply it, then restart the editor. Without the patch, `hera stop` first and read
output/diagnostics afterwards.