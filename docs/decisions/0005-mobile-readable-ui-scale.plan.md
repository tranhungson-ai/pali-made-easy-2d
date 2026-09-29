# Plan — Đọc được trên điện thoại (UI scale toàn cục + câu hỏi ở giữa)

Decision record: `docs/decisions/0005-mobile-readable-ui-scale.md`

**Baseline:** `c9ed1ca`

## Goal

Trên điện thoại, chữ thân bài đạt ~18 CSS px (hiện 5.1), nút chạm nhỏ nhất đạt
≥ 44 CSS px (nút Menu hiện 28×15), và khối câu hỏi / câu trả lời nằm giữa màn
hình. Desktop không đổi một pixel nào. Không với tới: bố cục layout portrait
riêng, cảm giác gõ, hiệu năng thiết bị, bản đồ `World`.

## Allowed scope

```
scripts/autoload/ui_scale.gd          (mới)
scripts/ui/design_tokens.gd
scripts/ui/main_menu.gd
scripts/ui/journal.gd
scripts/drills/drill_host.gd
scripts/drills/word_order_drill.gd
scripts/drills/form_choice_drill.gd
scripts/drills/vocab_drill.gd
scripts/drills/table_drill.gd
scripts/drills/memory_drill.gd
scripts/world/world.gd
scripts/autoload/touch_controls.gd
scripts/tests/qa_probe.gd
project.godot            (chỉ mục [autoload])
tools/qa/ui_scale.py     (mới)
docs/decisions/0005-*.md
```

Mang theo mà không cần liệt kê: test cạnh tranh của mỗi file nguồn được phép —
ở đây là `scripts/tests/qa_probe.gd` (đã liệt kê) và driver `tools/qa/ui_scale.py`
(đã liệt kê); và tài liệu sở hữu các đường dẫn được phép — ở đây là
`AGENT_JOURNAL.md` khi release, không phải trong task nào. Kiểm, không giả định:
`scripts/tests/font_audit.gd` **không** đổi — nó chỉ audit glyph, không đụng kích
thước; đưa vào scope sẽ là scope thừa.

## Forbidden scope

- `tools/qa/web_ime/**` — chuỗi IME đã merge và deploy ở PR #14. Sửa ở đây là
  sửa lại thứ đang chạy trên máy người dùng mà không liên quan gì tới kích
  thước chữ.
- `export_presets.cfg` — dòng `html/head_include` mang shim IME. Shim không đổi
  trong đợt này, nên dòng đó không cần phát sinh lại. Chỉ đụng khi release.
- `scripts/systems/input_setup.gd` — bốn action chết đã là Non-goal từ ADR 0004.
- `scripts/autoload/game_state.gd`, `save_system.gd`, `content_db.gd`,
  `cloud_sync.gd` — không liên quan hiển thị. `touch_ui` trong `GameState` là khoá
  **bật/tắt lớp cảm ứng**, không phải khoá cỡ chữ; đợt này không đổi nghĩa của nó.
- `scripts/l10n/strings_vi.gd` — không thêm chuỗi mới.

## Execution envelope

Protected dirty paths: không có — worktree sạch ở baseline, kiểm bằng `git status`
trước khi commit ADR + plan.

Branch: `dely/mobile-ui-scale`, base `main`, remote `origin`, PR vào `main`.

Resolved phase pins (theo `AGENTS.md`): implement = `agy`, model
`gemini-3.8-flash`, effort `high`; review = `codex`, model `oc/mimo-v2.6-flash-free`,
effort `high`.

Authority: được phép branch, commit đúng các đường dẫn sở hữu, chạy gate, push
nhánh đã nêu, mở/cập nhật PR đã nêu. Không merge, không force-push, không
stash/reset/clean, không sửa ngoài scope.

## Tasks

### 1. Một nơi duy nhất quyết định kích thước, và đo được nó

**Behaviour.** `content_scale_factor` của root window được `UiScale` tính đúng
công thức trong decision record 2, cập nhật khi cửa sổ đổi kích thước, và tự
tắt về 1.0 trên desktop. Khi chạy web, `window.__uiMetrics` phải chứa đủ số để
tính `font_css_px` và `touch_css_px` mà không cần đoán. Driver Playwright đọc
được metric đó trên Pixel 7.

**Direction.** Bắt đầu bằng **driver trước**: viết `tools/qa/ui_scale.py` chạy
Pixel 7 emulation trên build hiện tại, đọc `window.__uiMetrics`, **và phải đỏ**.
Bản hiện tại chưa có `UiScale` nên metric phải vắng hoặc báo sai — đỏ ở đó là
đúng. Ghi lại số đo đỏ trước khi sửa, rồi mới viết `UiScale` làm nó xanh. Công
thức bắt buộc bám decision record; cổng chặn cả cảm ứng lẫn portrait, và
`content_scale_factor` phải kẹp trong `[1.0, 3.6]`. Margin responsive là helper
mới trong `DesignTokens`, kẹp `[12, 64]`, trả về ~58 ở viewport 1280 — dùng nó ở
đây để driver có thứ đo trước khi task sau áp vào từng màn.

**Files.** `scripts/autoload/ui_scale.gd`, `project.godot`, `scripts/ui/design_tokens.gd`,
`tools/qa/ui_scale.py`.

**Focused verification.** `python tools/qa/ui_scale.py` — phải đỏ ở baseline với
lý do *giá trị sai*, không phải vì crash. Sau khi sửa: xanh, và in
`font_css_px` trong `[17, 19]` cùng `touch_css_px >= 48` trên Pixel 7; chạy lại ở
profile desktop phải cho `content_scale_factor == 1.0`.

**Document impact.** Không có. Task này chưa đụng màn nào, nên chưa có tài liệu
sở hữu nào cần hoà giải.

### 2. Chữ và nút đủ lớn ở mọi màn

**Behaviour.** Trên điện thoại, mọi nút và cả bốn `LineEdit` đạt ≥ 44 CSS px ở
cạnh nhỏ nhất; margin co theo viewport; D-pad không vượt 57% bề rộng viewport.
Desktop giữ nguyên.

**Direction.** Thay `MarginContainer` margin cứng (64 / 56) bằng helper của task 1
ở **sáu drill, Journal, MainMenu**. Bổ sung `custom_minimum_size` cho bốn
`LineEdit` ở `drill_host.gd:106`, `vocab_drill.gd:117`, `table_drill.gd:117`,
`memory_drill.gd:100` — chúng hiện là nút chạm duy nhất thiếu kích thước. Rà lại
`touch_controls.gd`: D-pad 240 và nút Menu 88×48 là hai kích thước sẽ vượt ngưỡng
sau khi scale. Giữ nguyên `MIN_TOUCH_SIZE = 48` — decision record 2 giải thích
vì sao 48 logic px là ~54 CSS px sau khi scale, và đổi nó sẽ phá assertion cũ ở
`qa_probe.gd`. Sửa `world.gd` chỉ ở chỗ HUD bị cắt sau khi scale, không viết lại.

**Files.** Sáu drill + `journal.gd` + `main_menu.gd` + `touch_controls.gd` +
`world.gd` (HUD) + `qa_probe.gd` (assertion mới).

**Focused verification.** `pwsh -File tools/qa/run_headless.ps1` phải xanh, và có
thêm assertion mới: mọi `Button` **và cả `LineEdit`** trong chín scene đó có
`custom_minimum_size.y >= 48`; D-pad không vượt 57% bề rộng viewport. Bằng chứng
đỏ: chạy probe trên commit trước task này, `LineEdit` đỏ vì thiếu
`custom_minimum_size` y.

**Document impact.** Không có.

### 3. Câu hỏi và câu trả lời ở giữa màn hình

**Behaviour.** Ở sáu drill và MainMenu, tâm khối nội dung chính lệch tâm
viewport không quá 2 px theo cả hai trục, và nội dung cao hơn viewport thì cuộn
được chứ không bị cắt. **Hai vế này loại trừ nhau khi khối cao hơn viewport** — xem
mục làm rõ ở ADR 0005 mục 4: khi tràn, yêu cầu căn giữa được coi là đạt và chỉ
assert cuộn được + cửa sổ scroll không lệch ngang.

**Direction.** Cả bảy màn đang xếp `MarginContainer → VBoxContainer` từ trên
xuống, nên phần dư rơi hết dưới. Canh giữa bằng cách cho khối co theo
`size_flags_vertical` thay vì kéo giãn, rồi `alignment` của container canh giữa
— **hoặc** bọc trong `CenterContainer`. Chọn cách nào thì tự quyết, nhưng phải
giữ được yêu cầu cuộn khi tràn: đo bằng viewport thấp giả lập, không chỉ bằng
viewport dọc điện thoại thông thường. Không đụng `World` (HUD đã neo từ ADR
0004 mục 7, và decision record nêu rõ ngoài phạm vi).

**Files.** Sáu drill + `main_menu.gd` + `qa_probe.gd`.

**Focused verification.** Assertion mới trong `qa_probe.gd`: tâm khối chính lệch
tâm viewport ≤ 2 px, chạy ở cả viewport rộng và viewport thấp giả lập. Bằng
chứng đỏ: chạy probe trên commit trước task này.

**Document impact.** `AGENT_JOURNAL.md` — mục IME hiện tại ghi lại device check
cho `?imelog=1`; cần một mục mới cho đợt này ở release, không sửa mục cũ.

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| Chữ thân bài đạt ~18 CSS px trên điện thoại | `tools/qa/ui_scale.py` đọc `window.__uiMetrics` trên Pixel 7, assert `font_css_px ∈ [17,19]` | Implementer đặt `content_scale_factor` theo chiều **cao** thay vì chiều rộng, nên viewport cao lớn lên mà `font_css_px` vẫn 5.1 — probe vẫn xanh vì nó chỉ nhìn `font_css_px`? **Không**: `font_css_px` tính từ `viewport.x` nên nó đỏ. Ghi lại sau khi chạy. | Chạy driver trên `main` trước task 1 |
| Nút chạm nhỏ nhất ≥ 44 CSS px | `ui_scale.py` assert `touch_css_px >= 48` + `qa_probe.gd` assert `custom_minimum_size >= 48` cho Button và LineEdit | Implementer chỉ sửa `apply_min_touch_size` mà quên bốn `LineEdit` — assertion `LineEdit` vẫn xanh vì nó lọc sai kiểu node | Chạy `qa_probe.gd` ở commit trước task 2 |
| Margin co theo viewport | `qa_probe.gd` assert **scene-level**: với mỗi màn trong `margin_scene_paths`, nạp scene, tìm `MarginContainer`, đo `margin_left`/`margin_right` sau layout và so **bằng** với `DesignTokens.get_responsive_horizontal_margin(vp_w)` ở cả 1280 (58) và 366 (18); `margin_left` cộng thêm bề rộng scrollbar dọc khi hiện. Không có ngưỡng sàn/trần nào thay cho phép so bằng — cột `margin_responsive_ok` còn giữ một guard `margin_1280 >= 50 and margin_366 <= 20`, nhưng guard đó kiểm chính giá trị helper trả về, không kiểm scene; phần chứng minh contract là `failed_margins.is_empty()` | Implementer hard-code margin 16 thay vì gọi helper | Chạy ở commit trước task 2; và lại ở `b93b96e` với `h_margin := 16` → `failed_margins: ["MainMenu:desk_margin_left(16!=58)", "MainMenu:mobile_margin_left(16!=18)"]` |
| Câu hỏi giữa màn hình | `qa_probe.gd` đo tâm khối chính, lệch tâm viewport ≤ 2 px. **Hai nhánh** (xem mục làm rõ ở ADR 0005 mục 4): nội dung **vừa** viewport → assert cả X và Y ≤ 2 px; nội dung **tràn** → coi như đạt về căn giữa, chỉ assert cuộn tới đáy được và cửa sổ scroll không lệch ngang | (i) Implementer dùng `alignment` nhưng để con `SIZE_FILL` — khối kéo giãn hết chiều cao, `alignment` là no-op im lặng, tâm vẫn lệch. (ii) Implementer đo bằng tâm *vùng nhìn thấy đã clip* — luôn bằng 0 px ở nhánh tràn bất kể `alignment`, nên xanh trên cả bản thật lẫn mutant | Chạy ở commit trước task 3; (ii) dựng mutant `alignment → BEGIN` ở nhánh trần |
| Nội dung tràn thì cuộn, không cắt | `qa_probe.gd` với viewport thấp giả lập: chiều cao nội dung ≤ chiều cao viewport, hoặc có `ScrollContainer` bao ngoài | Implementer bọc `CenterContainer` mà không cho cuộn — tràn thì bị cắt, chữ cuối mất | Chạy ở commit trước task 3 |
| Desktop không đổi | `ui_scale.py` profile desktop: `content_scale_factor == 1.0`; `run_headless.ps1` xanh | Implementer áp công thức vô điều kiện, desktop 1280 cũng bị scale 1.125 | Chạy driver ở commit trước task 1 |
| Không phá IME đang chạy | `check_embedded.py` trên `index.html` build + `git diff` không chạm `tools/qa/web_ime/**` | — | Diff `main..HEAD` không có đường dẫn nào trong `tools/qa/web_ime/` |

**Cannot be observed:** cảm giác đọc thật của mắt người trên kính dày, khoảng
cách tay, và việc bàn phím ảo che khuất nửa dưới màn hình khi gõ — không có
instrument nào trong repo đo được. `ui_scale.py` chỉ chứng minh **kích thước tính
bằng CSS px**, không chứng minh dễ đọc. Ngoài ra: driver dùng Chromium, còn
`WebKit`/`iOS Safari` chưa có profile — xem Deferred trong decision record.

## Stop conditions

- `content_scale_factor` set runtime **không** làm viewport đổi trong build web
  thật (headless đã chứng minh nó đổi ở display driver dummy; nếu bản web thì
  không) → `NEEDS_REPLAN`, vì toàn bộ quyết định 1 đứng trên đó.
- `JavaScriptBridge` đọc `devicePixelRatio` lỗi trong `UiScale` và không có
  fallback nào chạy được → `BLOCKED`, vì công thức cần `css_w` mà không đo được
  `dpr` thì phải chốt một giả định riêng cho cả nhóm máy, cần người quyết.
- Bốn `LineEdit` cần kích thước chạm nhưng kích thước đó làm chúng tràn ngang
  trên viewport 366 → `NEEDS_REPLAN`, vì đụng layout drill, thuộc task 3.
- Bất kỳ assertion nào trong `qa_probe.gd` hiện có nào đỏ vì thay đổi này → dừng
  và báo, không nới lỏng assertion để qua.

## Closure gates

```
pwsh -File tools/qa/run_headless.ps1          # chạy từ D:\Project\Godot-Game
python tools/qa/ui_scale.py                   # chạy từ D:\Project\Godot-Game
git diff --name-only main..HEAD               # phải rỗng cho tools/qa/web_ime/**
```
