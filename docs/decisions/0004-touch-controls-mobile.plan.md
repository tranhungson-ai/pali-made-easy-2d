# Plan — Điều khiển cảm ứng trên màn hình (mobile)

Decision record: `docs/decisions/0004-touch-controls-mobile.md`

**Baseline:** `695df25` — commit mang decision record + plan này, trên nhánh `dely/touch-controls`. Mọi diff của lượt này tính từ đó.

## Goal

Người chơi điện thoại (web export trên trình duyệt) đi lại được bằng D-pad 8
hướng, mở bài bằng nút E chạm, về menu bằng nút Menu — trên iPhone chạy Safari
và Android chạy Chrome, với build renderer Compatibility. Desktop giữ nguyên
trải nghiệm bàn phím, không thấy nút nào. Ngoài tầm với: bàn phím ảo in-game,
export native Android, redesign layout drill cho màn cực hẹp (ADR 0004).

## Allowed scope

```
project.godot
scripts/autoload/game_state.gd
scripts/autoload/touch_controls.gd          (mới, + .uid)
scripts/world/world.gd
scripts/ui/main_menu.gd
scripts/ui/journal.gd
scripts/ui/design_tokens.gd
scripts/drills/drill_host.gd
scripts/drills/form_choice_drill.gd
scripts/drills/word_order_drill.gd
scripts/drills/vocab_drill.gd
scripts/drills/memory_drill.gd
scripts/drills/table_drill.gd
scripts/tests/qa_probe.gd
docs/decisions/0004-touch-controls-mobile.md (+ .plan.md)
AGENT_JOURNAL.md
```

Kèm theo mà không liệt kê: test colocated của mọi source file được phép (repo
không có test riêng từng file — instrument duy nhất là `qa_probe.gd`, đã liệt
kê); `.uid` file của script mới (thông lệ bắt buộc commit `.uid`). Không có
registry nào khác cần liệt kê (đã kiểm: autoload đăng ký ngay trong
`project.godot`, flag QA ngay trong `qa_probe.gd`).

## Forbidden scope

- `scripts/world/player.gd` — đã đọc theo action, không cần sửa (sửa nó là dấu
  hiệu thiết kế sai).
- `scripts/systems/input_setup.gd` — bốn action chết ghi trong Non-goals, dọn
  ở đây là đổi hợp đồng ngoài scope.
- `export_presets.cfg` — `for_mobile` giữ `false` theo ADR; preset Web duy nhất.
- `data/`, `tools/`, `backend/`, `addons/`, `resources/theme/` — không liên
  quan hành vi cảm ứng. (`tools/qa/run_headless.ps1` chỉ được chạy, không sửa.)
- `scripts/systems/grading.gd`, `exercise_gen.gd` — không đụng bài tập.

## Execution envelope

**Protected dirty paths:** tree sạch tại baseline (đã ghi `git status --short`
rỗng trên `main@5098d74` trước khi tách nhánh). Không có dirty path cần bảo vệ.

**Nhánh/base/remote/PR target:** `dely/touch-controls` tách từ `main`;
remote `origin`; pull request vào `main`.

**Phase pins (từ `AGENTS.md`, không phải default ngầm):** implement = harness
`agy`, model `gemini-3.8-flash-high`, effort `high` (argv tay theo cơ chế máy
này vì Orca không pin được model cho agy). review = harness `claude`, model
`default`, effort `max` — argv tay `claude --effort max
--dangerously-skip-permissions` (bỏ `--model` vì Orca không diễn đạt được
`default`+`max`).

**Authority:** được branch, commit đúng owned paths, chạy gates, push
`dely/touch-controls`, mở/update draft PR. Không được merge, force-push,
stash, reset, clean, hay sửa ngoài owned scope.

## Tasks

### 1. Chokepoint menu + khoá ưu tiên cảm ứng

**Behaviour.** Tồn tại `GameState.return_to_menu()` là đường duy nhất về
MainMenu (Esc và mọi caller khác cùng qua); save mang `touch_ui` và sống sót
round-trip; save cũ không có key vẫn load được với giá trị auto.

**Direction.** Extract nguyên văn thân `_unhandled_input` (`game_state.gd:349-356`)
— không đổi thứ tự `save_progress()` trước `change_scene_to_file`. Thêm
`touch_ui` vào `to_dict()/from_dict()` theo khuôn additive của `last_drill_id`.
QA assertions (1)(6) thuộc task này.

**Files.** `scripts/autoload/game_state.gd`, `scripts/tests/qa_probe.gd`
(vùng touch, chưa có ai chiếm).

**Focused verification.** `qa_ok_touch` đỏ trước khi code (thiếu
`return_to_menu`), xanh sau; mutation: bỏ `save_progress()` khỏi
`return_to_menu()` → assertion (1) phải đỏ; xoá key khỏi `to_dict()` → (6) đỏ.

**Document impact.** ADR 0004 đã ghi decision (5)(4); không doc nào khác sở
hữu hai path này.

### 2. Lớp TouchControls + neo HUD + pulse interact + renderer

**Behaviour.** Trên thiết bị cảm ứng (hoặc bật tay): World hiện D-pad 8 hướng
góc trái dưới + nút E phải dưới; mọi cảnh trừ MainMenu/Boot hiện nút Menu;
prompt/tost không đè D-pad ở bất kỳ aspect nào; nút E mở đúng bài như phím E;
nút Menu bank save rồi về menu; desktop mặc định không thấy gì; build boot
được bằng Compatibility.

**Direction.** Tạo `scripts/autoload/touch_controls.gd` (CanvasLayer, dựng
bằng code, đăng ký sau GameState). Tách `pad_actions_for(offset)` thành hàm
thuần. `pulse_action()` qua `parse_input_event`, release ≥1 frame sau.
`world.gd`: đổi `_build_hud` sang anchors (prompt bottom-center, toast phía
trên, punna top-left); E-pulse là một `InputEventAction` thường nên
`is_action_just_pressed("interact")` tại `world.gd:341` nhận được — xác nhận
bằng assertion (3), đừng đổi code poll. `main_menu.gd`: nút cycle touch_ui.
`project.godot`: autoload + `[rendering]`. QA assertions (2)(3)(4)(5)(7)
task này.

**Files.** `touch_controls.gd(+.uid)`, `world.gd`, `main_menu.gd`,
`project.godot`, `qa_probe.gd`.

**Focused verification.** `qa_ok_touch` xanh toàn bộ 7 assertions; mutation:
đảo điều kiện visibility → (4) đỏ; release pulse cùng frame → (3) đỏ; hoàn
nguyên renderer → (5) đỏ; bỏ một nhánh chéo trong `pad_actions_for` → (2) đỏ.
Gate 1 boot chạy với Compatibility.

**Document impact.** ADR ghi (1)(2)(3)(6)(7); `.uid` commit kèm script mới
(thông lệ cứng).

### 3. Điểm chạm 48px + hồ sơ process

**Behaviour.** Khi lớp cảm ứng hiện, mọi nút của sáu drill, menu, journal có
`custom_minimum_size ≥ MIN_TOUCH_SIZE`; ADR 0004 + plan + journal nằm trong
repo.

**Direction.** Thêm token + một helper trong `design_tokens.gd` (cạnh
`apply_button_style`), gọi helper tại các chỗ dựng Button đã kiểm kê
(`drill_host.gd:121-125` là khuôn). Không đổi layout drill. Cập nhật
`AGENT_JOURNAL.md` §state (ghi cả bốn action chết phát hiện được).

**Files.** `design_tokens.gd`, `scripts/drills/*.gd` (6), `journal.gd`,
`AGENT_JOURNAL.md`, hai file docs 0004.

**Focused verification.** Assertion (7) — với visibility cưỡng bật, instantiate
từng màn drill và đo min size mọi Button; mutation: bỏ helper ở một drill bất
kỳ → đỏ đúng drill đó.

**Document impact.** ADR 0004 (decision 8), journal (nhiệm vụ handoff).

## Acceptance

| # | Requirement | Instrument | Counterexample (từ chối được bằng gì) | Observed red |
|---|---|---|---|---|
| 1 | Esc-to-menu giữ nguyên hợp đồng bank-through-menu | `qa_touch.choke_returns_to_menu_ok` — World sống: gọi `return_to_menu()`, cảnh hiện tại là MainMenu **và** save bị chạm | Nút Menu `change_scene_to_file` trần, không `save_progress()` — code chạy, trả pass, sai | `choke_returns_to_menu_ok=false` khi bỏ `save_progress()`: save file không được tạo/cập nhật, probe fail |
| 2 | D-pad đủ 8 hướng, đúng tổ hợp action | `qa_touch.pad_actions_ok` — 8 góc qua `pad_actions_for()` → đúng 1 hoặc 2 action `move_*` | Chéo chỉ trả 1 action (đi được nhưng mất chéo, chạy và pass) | `pad_actions_ok=false` khi bỏ nhánh chéo (chỉ trả `move_down` thay vì `move_down` và `move_right`), probe fail |
| 3 | Nút E kích hoạt `interact` đúng một lần mỗi chạm | `qa_touch.interact_pulse_ok` — sau `pulse_action`, `is_action_just_pressed` true đúng một frame | Release cùng frame (just_pressed không thấy) hoặc không release (tự spam) | `interact_pulse_ok=false` khi release cùng frame (action không được giữ ở frame 1) hoặc không release (settled down), probe fail |
| 4 | Ẩn/hiện đúng ma trận auto/on/off × touchscreen | `qa_touch.visibility_matrix_ok` — headless `is_touchscreen_available()==false`: AUTO→ẩn, BẬT→hiện, TẮT→ẩn | Điều kiện đảo ngược `is_touchscreen_available()` | `visibility_matrix_ok=false` khi đảo ngược điều kiện `is_touchscreen_available()`, probe fail |
| 5 | Build web chạy Compatibility (điều kiện Safari iOS) | `qa_touch.renderer_ok` — `RenderingServer.get_current_rendering_method()=="gl_compatibility"` + Gate 1 boot exit 0 | `project.godot` sửa một phần (section có, method sai tag) | `renderer_ok=false` khi renderer cấu hình là `forward_plus` thay vì `gl_compatibility`, probe fail |
| 6 | `touch_ui` sống sót save round-trip; save cũ vẫn load | `qa_touch.pref_persist_ok` — set 2 → save/load → còn 2; dict cũ thiếu key → 0 | `to_dict` ghi hằng 0 (đọc-ghi "chạy", giá trị sai) | `pref_persist_ok=false` khi `to_dict` ghi hằng 0: set 2 round-trip nạp lại thành 0, probe fail |
| 7 | Prompt không đè D-pad; nút đủ 48px khi cảm ứng bật | `qa_touch.hud_layout_ok` — instantiate World+drills với visibility cưỡng bật: rect(`_prompt`) ∩ rect(pad) rỗng; mọi Button `custom_minimum_size ≥ (48,48)` | Neo prompt đáy-**trái** (xanh ở desktop 16:9, đè pad trên điện thoại); helper thiếu ở một drill | `hud_layout_ok=false` khi prompt ở đáy-trái (x=24, y=640) giao với vùng D-pad (20..260, 460..700); hoặc khi thiếu helper 48px ở drill (`failed_drills` liệt kê tên drill thiếu như `["DrillHost", ...]`), probe fail |

**Cannot be observed (headless):** cảm giác ngón trên pad thật; OS keyboard có
pop và gõ được dấu tiếng Việt trong LineEdit trên iOS Safari/Android Chrome —
**checklist thiết bị khi đóng delivery**: (a) pad điều khiển player cả 8 hướng,
(b) E mở đúng bài, (c) Menu về MainMenu và leaderboard cập nhật, (d) LineEdit
pop OSK với dấu, (e) không đè HUD/pad ở cả dọc lẫn ngang. Nếu (d) fail: ghi
vào ADR mục Deferred, **không** tự ý build OSK trong game.

## Stop conditions

- `BLOCKED`: Orca/harness không lên được (không fallback headless); agy quota
  hết giữa task (xem lại terminal sau reset, không dispatch trùng).
- `NEEDS_REPLAN`: phát hiện texture/image preload thật trong pipeline dựng ảnh
  (phá giả định "renderer switch vô hại" của ADR); hoặc `is_action_just_pressed`
  không thấy pulse dù assertion (3) viết đúng theo plan (phá decision 3 → quay
  lại design gate).
- Mọi worker phải **commit trước khi thu thêm bằng chứng**; dừng và báo
  `BLOCKED` thay vì tự nới scope.

## Closure gates

```
# (1) Headless boot — chạy từ repo root
& "D:\Project\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit-after 40
# (2) QA probe — chạy từ repo root
pwsh -NoProfile -File tools/qa/run_headless.ps1
# (3) Content validation — chạy từ repo root
python tools/pali_extract/validate_content.py
```

Báo từng gate: command nguyên văn, summary line nguyên văn, exit code thật
(`$LASTEXITCODE`/`$?` ngay sau lệnh, không sau pipe).
