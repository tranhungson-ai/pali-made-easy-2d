# Export Test Results (2026-10-08)

## Godot binary
- `/usr/local/bin/godot` → symlink to `/opt/godot/Godot_v4.7-stable_linux.x86_64`
- Reports version: `4.7.stable.official.5b4e0cb0f`

## Export templates
- Installed at: `/home/orca/.local/share/godot/export_templates/4.7.stable/`
- Must be named `4.7.stable` to match the binary's version string, and installed
  as user `orca`. A directory named `4.7.2.stable` is not found, and installing as
  root also fails to be seen.

## Minimal export test

### Initial attempt — failed
```
ERROR: Cannot export project with preset "Web" due to configuration errors:
ERROR: Project export for preset "Web" failed.
```

### CORRECTION

An earlier version of this file concluded that "the error does not mention missing
templates, so the templates are found and loaded correctly" and that the failure
was "configuration errors within the project". **That conclusion was wrong.**

The quoted log had been trimmed: the actual output also contained two lines that
were dropped from the quote:

```
ERROR: No export template found at the expected path:
ERROR: res://addons/.../web_release.zip
```

The "configuration errors" message is Godot's generic summary; the specific cause
is printed immediately above it. The failure was **missing export templates**, not
project configuration.

### After installing templates — succeeds
```
$ rm -rf build/web && mkdir -p build/web
$ godot --headless --export-release "Web" build/web/index.html
$ echo $?
0
$ ls -l build/web/index.pck build/web/index.wasm
-rw-r--r-- 1 orca orca  2283816 build/web/index.pck
-rw-r--r-- 1 orca orca 38814086 build/web/index.wasm
```

Exit code 0, with `index.pck` (~2.2 MB) and `index.wasm` (~37 MB) written.

## Verified commands

```bash
cd /home/orca/workspaces/pali-made-easy
rm -rf build/web && mkdir -p build/web
godot --headless --export-release "Web" build/web/index.html
```

### Gotchas worth keeping
1. `godot --headless --script foo.gd` does **not** load autoloads — identifiers like
   `GameState` resolve to "not found". Run probes as scenes (`.tscn` with an attached
   script) instead.
2. Clone/builds must run as user `orca` (`su orca -c '...'`), not `su - orca`, or the
   export templates land in root's home and become invisible.
3. Never quote an error log without reading the full untrimmed output; the
   informative line is the one before the summary.

## Current state

The web export works on this machine. The 3D build is maintained separately in
`/home/orca/pali-made-easy` and deployed at https://pali-made-easy-3d.vercel.app.
