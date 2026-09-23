# Web IME Bridge & QA Harness

## 1. Purpose
In Godot 4.7.2 web exports on touch devices, when a `LineEdit` gains focus, the engine spawns and focuses a hidden `<div class="ime" contenteditable="true">` to summon the mobile virtual keyboard. However, Godot only bridges **composition** events from this div into the `LineEdit`. Direct input events emitted by modern mobile keyboards (GBoard, iOS keyboard) — such as `inputType` values `insertText`, `deleteContentBackward`, `deleteWordBackward`, `insertParagraph`, and `insertFromPaste` — are dropped by the engine. As a result, users typing on Android/GBoard see the keyboard appear, but typing produces no text in the game.

The `ime_shim.js` bridges these dropped input events into synthetic events that Godot understands:
- `insert*` → dispatched as synthetic `CompositionEvent` sequence directly on `div.ime`.
- `delete*` → dispatched as synthetic `Backspace` / `Delete` `KeyboardEvent` (`keydown` + `keyup`) on the canvas.
- `insertParagraph` / `insertLineBreak` → dispatched as synthetic `Enter` `KeyboardEvent` (`keydown` + `keyup`), triggering Godot's `ui_accept` and `text_submitted`.
- `insertFromPaste` → read data from `target.textContent` and bridged via composition events.

This harness provides a reproducible test bed (`repro/`), local web server (`server.py`), and automated Playwright driver (`driver.py`) to verify the bug baseline (red) and shim resolution (green).

## 2. Prerequisites
- Python 3.10+ with `playwright` (`pip install playwright` and `python -m playwright install chromium`).
- Godot 4.7.2 console binary (e.g. `D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe`).

## 3. Directory Layout
- `README.md`: Documentation and instructions.
- `ime_shim.js`: The canonical IME bridge shim (single source of truth).
- `configure_repro.py`: Helper script to configure `repro/export_presets.cfg` between stock and shim variants.
- `check_embedded.py`: Verifies normalized containment of `ime_shim.js` inside an exported `index.html`.
- `server.py`: Static HTTP server with `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` headers.
- `driver.py`: Playwright driver running Pixel 7 emulation and 7 key behavior checks (A, A2, B, D, W, E, F).
- `repro/`: Minimal Godot project with LineEdit publishing its state to `window.__kb`.
- `.gdignore`: Prevents the main game project from indexing or packing harness files.

## 4. Exact Red/Green Procedure

### Step 1: Stock Baseline (Red)
Configure repro for stock preset, export it, and run driver with `--expect stock`:
```sh
# 1. Set repro preset to stock (empty head_include)
python tools/qa/web_ime/configure_repro.py stock

# 2. Export repro project using headless Godot
& "D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path tools/qa/web_ime/repro --export-release "Web" "build/index.html"

# 3. Start server on port 8060 (background)
python tools/qa/web_ime/server.py --dir tools/qa/web_ime/repro/build --port 8060

# 4. Run driver with --expect stock (exit 0 confirms stock drops input events: A, A2, D, W, E, F fail)
python tools/qa/web_ime/driver.py --port 8060 --expect stock
```

### Step 2: Shim Verification (Green)
Configure repro for shim preset, re-export, and run driver with `--expect shim`:
```sh
# 1. Embed minified shim into repro export_presets.cfg
python tools/qa/web_ime/configure_repro.py shim

# 2. Re-export repro project
& "D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path tools/qa/web_ime/repro --export-release "Web" "build/index.html"

# 3. Run driver with --expect shim (exit 0 confirms all assertions pass: focus, A, A2, B, D, W, E, F)
python tools/qa/web_ime/driver.py --port 8060 --expect shim
```

### Step 3: Game Export & Boot Verification
```sh
# 1. Export main game
& "D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path D:/Project/Godot-Game --export-release "Web" "D:/Project/Godot-Game/build/web/index.html"

# 2. Check embedded shim in game index.html
python tools/qa/web_ime/check_embedded.py build/web/index.html tools/qa/web_ime/ime_shim.js

# 3. Serve build/web and verify clean boot
python tools/qa/web_ime/server.py --dir build/web --port 8061
python tools/qa/web_ime/driver.py --port 8061 --boot-check
```

## 5. Caveats & Hard-Won Knowledge
1. **Windows cp1252 Console Encoding**:
   The Windows PowerShell/cmd console defaults to cp1252. Printing Pali diacritics (e.g. `Buddho vihāraṃ`) directly to stdout will raise `UnicodeEncodeError`. The driver enforces ASCII-only stdout formatting and logs full UTF-8 data to a designated output file (`kb_result.txt`).
2. **`div.ime` Rebuild After Submit**:
   When Godot processes an `Enter` / `ui_accept` submission, it tears down and reconstructs the `div.ime` DOM element. Any test or script interacting with `div.ime` across an Enter event must re-query `document.querySelector('div.ime')` rather than holding a stale element reference.
3. **Headless Emulation vs. Real Device**:
   Headless Chromium emulation with CDP `Input.insertText` and touch events proves the DOM event-flow and engine reception pipeline. However, vendor-specific keyboard behaviors (such as specific GBoard candidate word bars or vendor autofill engines) must always be manually verified on actual physical devices post-deployment.
