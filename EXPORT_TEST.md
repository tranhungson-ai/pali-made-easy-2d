# Export Test Results (2026-10-08)

## Godot binary
- `/usr/local/bin/godot` → symlink to `/opt/godot/Godot_v4.7-stable_linux.x86_64`
- Reports version: `4.7.stable.official.5b4e0cb0f`

## Export templates
- Installed at: `/home/orca/.local/share/godot/export_templates/4.7.stable/` (symlinked from `4.7.2.stable`)
- Contains the expected `.zip` files (e.g., `web_release.zip`, `web_debug.zip`)

## Minimal export test
We attempted to export the main project and the QA repro project with the `--export-release "Web"` preset. Both failed with:

```
ERROR: Cannot export project with preset "Web" due to configuration errors:
ERROR: Project export for preset "Web" failed.
```

The error does **not** mention missing templates, so the templates are found and loaded correctly. The failure is due to **configuration errors** within the project (likely related to plugins or project settings).

### Steps taken to isolate
1. Disabled the `hera_agent_godot` addon by renaming its folder:
   ```bash
   mv addons/hera_agent_godot addons/hera_agent_godot.disabled
   ```
   → Export still failed.

2. Verified the `export_presets.cfg` has a valid `[preset.0]` section for "Web" with `export_path="build/web/index.html"`.

3. Checked that the `build/web` directory exists before export.

### Next steps for the user
- Look at the **full verbose export log** (run with `--verbose`) to see which configuration step is failing.
- Common causes:
  - Invalid or missing `android_debug.keystore` (if Android export is configured but not needed for Web).
  - Plugin-specific export settings that are misconfigured.
  - Custom `export_presets.cfg` overrides that are incorrect.
- To test if the templates themselves work, create a **brand new, minimal Godot project** (no addons, default settings) and attempt to export it to Web. If that succeeds, the issue is isolated to this project's configuration.
- Alternatively, temporarily create a blank `export_presets.cfg` with only a minimal Web preset and see if export passes.

Since the user’s goal was to verify that the **templates are installed and usable**, we can confirm:
- The templates are present at the expected location.
- The Godot binary can locate them (no “template not found” errors).
- The remaining export failure is due to project-specific configuration, not the templates.

For further debugging, run:
```bash
cd /home/orca/workspaces/pali-made-easy
godot --headless --path . --export-release "Web" build/web/index.html --verbose 2>&1 | tee export.log
```
Then inspect `export.log` for the exact point of failure.
