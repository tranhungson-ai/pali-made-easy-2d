# Điều khiển cảm ứng trên màn hình — chơi được trên điện thoại

## Context

**Trò chơi phục vụ web nhưng chỉ bàn phím mới chơi được.** Bản web (Vercel,
`deploy/README.md`) mở được trên trình duyệt điện thoại, nhưng mọi tương tác ở
cảnh World đều đọc từ bàn phím vật lý: di chuyển qua `Input.get_vector
("move_left", ...)` (`scripts/world/player.gd:79`), tương tác qua
`Input.is_action_just_pressed("interact")` poll trong `_process`
(`scripts/world/world.gd:341`), và Esc-to-menu qua `ui_cancel` xử lý inline ở
`scripts/autoload/game_state.gd:349-356`. Toàn repo không có dòng code cảm ứng
nào: không `TouchScreenButton`, không `InputEventScreenTouch`, không bàn phím
ảo. Người chơi điện thoại đứng im ở màn hình đầu tiên.

**Ba phát hiện hiện trường, đo chứ không đoán:**

1. *Build web hiện tại có nguy cơ không chạy trên Safari iOS.* `project.godot`
   không có mục `[rendering]` → renderer mặc định **Forward Plus** → web export
   yêu cầu WebGPU, thứ Safari iOS không có. Toàn bộ hình vẽ của game là thủ
   tục `_draw()`, **zero texture** (không có `Texture2D`/preload ảnh nào trong
   `scripts/`), nên chuyển sang **Compatibility** (WebGL2) không đổi một điểm
   ảnh nào — blast radius gần bằng không. Đây là điều kiện cần của "chơi trên
   điện thoại", không phải việc kèm theo.
2. *HUD World vỡ bố cục trên màn dọc, độc lập với cảm ứng.* Stretch là
   `canvas_items/expand` (`project.godot:34-35`) nên trên điện thoại dọc, vùng
   hiển thị vượt 1280×720 và `_prompt` đặt tuyệt đối tại y=640
   (`world.gd:300`) rơi vào giữa màn hình chứ không sát đáy. Bug này có trước
   work cảm ứng và phải sửa trong cùng đợt.
3. *Drill/menu đã chạm được sẵn.* Sáu drill + `main_menu.gd` + `journal.gd`
   đều dùng `Button.pressed`, click-to-place, **không có drag-and-drop**; Godot
   4 mặc định `emulate_mouse_from_touch=true` nên chạm đã kích hoạt nút. Phần
   còn thiếu của chúng chỉ là **kích thước điểm chạm** (nút cao ~32–40 px do
   font 16 + margin 8 trong `apply_button_style`, `design_tokens.gd:251`) và
   **bàn phím ảo cho LineEdit** — hai việc này nhỏ hơn nhiều so với World.

## Decision

Tính từ bản này, các điều sau là hợp đồng:

1. **D-pad 8 hướng, neo gốc trái dưới (~240×240 px).** Một Control kéo-thả
   lượng hoá offset thành 8 hướng, bấm/thả `move_*` actions qua
   `Input.action_press()/release()`; chéo hai hướng = hai action đồng thời,
   giống hệt tổ hợp WASD. `player.gd` **không đổi** vì đã đọc theo action.
   Lượng hoá tách thành hàm thuần `pad_actions_for(offset) -> PackedStringArray`
   để đo được headless.
2. **Một autoload CanvasLayer `TouchControls`** (`scripts/autoload/touch_controls.gd`,
   dựng bằng code), đăng ký sau `GameState` trong `[autoload]`. Ẩn/hiện qua
   `update_visibility()` (public, bản remediation của integration review — trước
   đó là `_update_visibility` private nên các call site ngoài class là no-op
   im lặng), nối `SceneTree.tree_changed` và được `_process` kiểm lại mỗi frame
   như lưới an toàn chủ định — **không** dùng `current_scene_changed` như bản
   kế hoạch ban đầu ghi: D-pad + nút E **chỉ trong World**; nút
   Menu ở **mọi cảnh trừ MainMenu/Boot**. Layer trên HUD của World.
3. **Nút E phát xung action qua `Input.parse_input_event(InputEventAction)`**
   — pressed, release chậm nhất một frame sau — đóng gói thành
   `TouchControls.pulse_action(action)`, để QA và nút dùng chung một đường.
   Lý do: `just_pressed` là consumer theo sự kiện; `action_press` trần không
   được chọn làm đường chính.
4. **`GameState.return_to_menu()` là chokepoint duy nhất.** Thân của
   `_unhandled_input` (`game_state.gd:349-356`: `save_progress()` rồi
   `change_scene_to_file(MainMenu.tscn)`) tách nguyên văn thành method public;
   `_unhandled_input` và nút Menu cùng gọi nó. Hợp đồng "Esc luôn bank kết quả
   học trước khi về menu" giữ nguyên, giờ có thêm một lối vào.
5. **Ưu tiên cảm ứng là khoá save cộng dồn, không bump schema.** `"touch_ui":
   int` (0=auto, 1=bật, 2=tắt) vào `to_dict()` (`game_state.gd:265`) với mặc
   định `get("touch_ui", 0)` ở `from_dict()` (:282) — save cũ nhận auto. Quy tắc
   hiện: `BẬT hoặc (TỰ ĐỘNG và DisplayServer.is_touchscreen_available())`.
   MainMenu thêm một nút cycle "Cảm ứng: Tự động/Bật/Tắt" theo thông lệ text
   tiếng Việt inline sẵn có.
6. **Renderer: Compatibility.** Thêm `[rendering]
   renderer/rendering_method="gl_compatibility"` vào `project.godot`.
   `for_mobile=false` giữ nguyên (VRAM compression vô nghĩa khi không texture).
7. **HUD World đổi sang anchor**: `_prompt` đáy-giữa, `_toast` phía trên, punna
   giữ gốc trên-trái, qua `set_anchors_and_offsets_preset`; sửa cho cả bàn phím
   lẫn cảm ứng, không phải patch riêng touch.
8. **Điểm chạm tối thiểu 48 px khi lớp cảm ứng hiện**: token
   `MIN_TOUCH_SIZE := Vector2(48, 48)` trong `design_tokens.gd` + một helper
   dùng chung áp `custom_minimum_size` lên nút ở sáu drill, menu, journal.
9. **Gate QA**: cờ thứ 13 `qa_ok_touch` trong `scripts/tests/qa_probe.gd`, nối
   vào `qa_ok_all`/`_qa_summary`/`qa_run_all` đúng khuôn hiện có; mọi assertion
   mới phải mutation-tested (ghi principled trong plan 0003: probe không thể đỏ
   là lỗi nguy hiểm nhất repo).

## Alternatives considered

- **Joystick analog** — chuẩn UX mobile phổ biến, nhưng game chỉ có 8 hướng
  rời rạc; analog thêm deadzone giả mà không thêm hành vi nào người chơi dùng.
  D-pad thắng vì khớp đúng `Input.get_vector` đang có.
- **Chạm để đi (tap-to-move)** — hợp điện thoại hơn về cảm giác, nhưng đòi
  pathfinding né tường/NPC (không tồn tại trong repo) và đổi hẳn mô hình chơi;
  scope nhảy vọt không đổi giá trị học.
- **Dựng touch layer per-scene** (world.gd + 7 script drill mỗi nơi một đoạn) —
  logic hiển thị/ưu tiên/toggle nhân bản 8 lần, sai một là lệch cả tám.
- **Simulate Esc bằng `Input.action_press("ui_cancel")` cho nút Menu** — đi qua
  được handler hiện hữu nhưng là hành động xa xôi (event loop, thứ tự input) so
  với gọi thẳng method; extraction ra `return_to_menu()` còn làm chokepoint
  tường minh cho QA.
- **Giữ Forward Plus, yêu cầu trình duyệt WebGPU** — loại iPhone/iPad ngoài
  tầm với và nhiều Android Chrome cũ; không có lý do giữ vì đổi renderer gratis.
- **Bàn phím ảo Pali/Việt tự dựng trong game** — cần thiết nếu OSK của web
  export không pop hoặc mất dấu thanh; đó là project riêng, ghi ở Non-goals.

## Consequences

- Người chơi điện thoại đi lại, mở bài, về menu bằng chạm; desktop không thấy
  gì thay đổi (auto-hide), trừ HUD World được neo lại và renderer web mới.
- Lối vào menu giờ có hai nguồn (Esc, nút) cùng qua một hàm — mọi thay đổi sau
  này về "return-to-menu" tự động áp cho cả hai.
- `to_dict()` thêm một khoá: cloud sync (`CloudSync.push_save`) cũng mang theo,
  vô hại vì additive.
- Điều này **không** cải thiện: layout drill cho màn cực hẹp (chỉ đảm bảo điểm
  chạm, không redesign), hiệu năng thiết bị rất yếu, và trải nghiệm khi
  phần mềm bàn phím của trình duyệt từ chối pop-up (ghép vào hạn chế đã biết).

## Non-goals

- Bàn phím ảo riêng trong game cho ký tự Pali/dấu tiếng Việt.
- Export native Android/iOS (`export_presets.cfg` giữ preset Web duy nhất).
- Dọn bốn action chết (`open_journal`, `pause`, `submit_answer`,
  `reveal_answer` trong `input_setup.gd:19-29`) — không liên quan hợp đồng này.
- Mở rộng thế giới/bài học mới.

## Deferred

- **Bàn phím ảo in-game** — trigger: xác minh thiết bị thật ghi trong plan
  cho thấy LineEdit không gọi được OSK có dấu tiếng Việt trên iOS hoặc Android.
- **`for_mobile=true` + VRAM compression** — trigger: khi nào game có texture
  đầu tiên.
- **Preset Android** — trigger: khi nào sản phẩm yêu cầu phát hành qua store.
- **Chuyển các nút Back cũ về `GameState.return_to_menu()`** — các nút Back cũ ở
  `scripts/drills/drill_host.gd:138` và `scripts/ui/journal.gd:63` trở về menu bằng
  `change_scene_to_file` trần, bỏ qua chokepoint `GameState.return_to_menu()` (không
  `save_progress()` trước). Giữ nguyên không đổi trong đợt này vì nằm ngoài scope.
  Trigger: một đợt chuẩn hoá tính nhất quán lưu trữ (bank-consistency pass) trong tương lai.
