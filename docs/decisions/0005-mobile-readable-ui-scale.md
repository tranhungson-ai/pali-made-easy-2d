# Đọc được trên điện thoại — một hệ số scale toàn cục, câu hỏi ở giữa màn hình

## Context

**Chủ dự án báo ba triệu chứng sau khi PR #14 deploy (2026-09-26), trên Android +
GBoard:** chữ quá nhỏ, câu hỏi / câu trả lời không nằm giữa màn hình, và các phím
điều hướng cùng phím chức năng quá nhỏ.

**Đo được, không đoán.** `project.godot:33-36` đặt `content_scale_size = 1280×720`,
`stretch mode = canvas_items`, `aspect = expand`. Playwright + Chromium, Pixel 7
emulation (viewport 412×915 CSS, `devicePixelRatio` 2.625), trên bản build đang
chạy production:

| Phép đo | Giá trị |
| --- | --- |
| `canvas` attribute size | **1081 × 2401** |
| `canvas` CSS size | 411 × 914 |
| `window.innerWidth/Height` | 412 × 915 |

Headless probe (`content_scale_factor` lần lượt 1.0 / 1.5 / 2.0 / 3.107 / 3.5 →
viewport 1280 / 853.3 / 640 / 412.0 / 365.7) xác nhận đúng quan hệ
`viewport_width = content_scale_size.width / content_scale_factor`, và xác nhận
`content_scale_factor` set được lúc runtime, tức ngay sau khi scene đã dựng.

Suy ra hệ số nén hiện tại: `device px per logic px = 1081 / 1280 = 0.845`.

| Đại lượng | logic px | device px | **CSS px** |
| --- | --- | --- | --- |
| Chữ thân bài (`apply_button_style`, `design_tokens.gd:256`) | 16 | 13.5 | **5.1** |
| Chữ Pali lớn nhất (`drill_host.gd:101`) | 30 | 25.3 | **9.7** |
| Điểm chạm tối thiểu (`MIN_TOUCH_SIZE`, `design_tokens.gd:273`) | 48 | 40.5 | **15.4** |
| Nút E (`touch_controls.gd:160`) | 80 | 67.6 | **25.7** |
| Nút Menu (`touch_controls.gd:176`) | 88 × 48 | 74 × 40 | **28.3 × 15.4** |
| Margin ngang màn drill (`drill_host.gd:70-73`) | 64 | 54 | 20.6 |

Ngưỡng chạm theo Material / Apple là **44–48 CSS px**. Chữ 5.1 CSS px thấp hơn
mức đọc được. Máy càng nhiều điểm ảnh/pixel thì càng nhỏ, vì tỉ lệ nén
`window / 1280` không đổi theo mật độ điểm ảnh.

Đối chiếu cùng cách đo trên ba thiết bị khác, để thấy đây là chuyện *thiết kế
ngang*, không phải lỗi của một máy:

| Thiết bị | CSS | DPR | Chữ 16 logic → CSS px |
| --- | --- | --- | --- |
| Pixel 7 (dọc) | 412 × 915 | 2.625 | **5.15** |
| Máy nhỏ | 360 × 740 | 3.0 | **5.33** |
| Tablet (dọc) | 800 × 1280 | 2.0 | **10.0** |
| Desktop | 1280 × 720 | 1.0 | **16.0** |

Desktop chuẩn 16 CSS px; điện thoại nhỏ hơn 3.1 lần.

**Còn ba nguyên nhân phụ đã xác nhận bằng đọc mã, không phải phỏng đoán:**

1. *Margin cố định không co.* Cả sáu drill + Journal đặt margin ngang cứng 56–64
   logic px. Sau khi scale lên, 64 logic px trên Pixel 7 thành 189 device px
   mỗi bên — 35% chiều ngang mất trống.
2. *Bốn `LineEdit` không có kích thước chạm.* `drill_host.gd:106`,
   `vocab_drill.gd:117`, `table_drill.gd:117`, `memory_drill.gd:100` không gọi
   `apply_min_touch_size`, khác bốn mươi nút khác.
3. *Câu hỏi dồn lên đỉnh.* Mỗi drill bọc nội dung trong `MarginContainer` →
   `VBoxContainer` xếp từ trên xuống (`drill_host.gd:76-78`), không có
   `alignment`; trên màn dọc cao, phần dư rơi hết xuống dưới.

**Điều ADR 0004 mục 8 đã nói sai.** Nó viết "Điểm chạm tối thiểu 48 px khi lớp
cảm ứng hiện" và đặt `MIN_TOUCH_SIZE := Vector2(48, 48)`. 48 ở đó là 48 **logic
px**, tức trên Pixel 7 chỉ 15.4 CSS px. Cùng mục cũng ghi thẳng vào Consequences
rằng nó "không cải thiện layout drill cho màn cực hẹp — chỉ đảm bảo điểm chạm".
Đây chính là khoảng trống mà bản ghi này lấp. Mục 8 của 0004 **giữ nguyên giá
trị 48**; nó được hiểu đúng hơn, không bị sửa: 48 logic px sau bản này là ~54 CSS px
trên Pixel 7.

## Decision

1. **Một autoload mới `UiScale`** (`scripts/autoload/ui_scale.gd`, đăng ký trong
   `[autoload]`) là nơi **duy nhất** quyết định kích thước hiển thị. Nó tính
   `content_scale_factor` và gán vào `get_tree().root.content_scale_factor`,
   cập nhật lại mỗi khi `size_changed` phát ra (xoay máy, đóng/kéo cửa sổ).
   Không màn nào được tự đặt scale.

   Công thức, với `BASE_W = content_scale_size.x` (1280),
   `TARGET_PX = 18` (CSS px mong muốn cho chữ 16 logic), `BASE_FONT_PX = 16`,
   `CAP = 3.6`:

   ```
   css_w  = window_device_width  / devicePixelRatio
   cổng   = is_touchscreen_available()  hoặc  (css_h > css_w)
   factor = cổng và css_w < BASE_W ? clamp(BASE_W*TARGET_PX / (css_w*BASE_FONT_PX), 1.0, CAP) : 1.0
   ```

   Cổng chặn cả hai hướng: máy cảm ứng thì scale dù đang xoay ngang, màn hẹp
   dọc thì scale dù không cảm ứng. Cửa sổ desktop nhỏ hơn 1280 ngang không scale,
   nên layout landscape 1280×720 không bị bố trí lại ngoài ý muốn.
   `devicePixelRatio` đọc qua `JavaScriptBridge`, có fallback `1.0` khi không phải
   web (`export_presets.cfg` giữ preset Web duy nhất — xem 0004 Non-goals).

2. **Token margin responsive trong `DesignTokens`.** Margin ngang mọi màn lấy từ
   một helper, co theo bề rộng viewport, kẹp `[12, 64]` logic px — giữ được
   ~64 trên desktop nên không đổi cảm giác thiết kế cũ.

3. **Vùng chạm đạt 44 CSS px trở lên trên máy `css_w ≥ 327`.** Ngoài 48 logic px đã có,
   bổ sung `custom_minimum_size` cho **bốn `LineEdit`** ở mục 2, và giữ D-pad
   không vượt **57%** bề rộng viewport (chốt 2026-09-28: nới từ 55% thành 57%
   vì floor visible width logic chạm đáy cứng 355.5556 px ở trần `factor = 3.6`,
   khiến 55% chỉ cho 195.56 logic px, mâu thuẫn với pad ≥ 200 của ADR 0004; với 57%,
   `57% × 355.5556 = 202.67 ≥ 200`).
   Với `css_per_logic = factor × css_w / 1280`, ngưỡng 44 CSS px (tương ứng 48 logic px)
   được bảo đảm khi và chỉ khi `css_w ≥ 326.6` (chặn ở trần `factor = CAP = 3.6`). Ở màn hình
   rất hẹp `css_w = 320`, touch đo được 43.2 CSS px (thấp hơn ngưỡng 1.8%), ghi nhận tường
   minh chứ không giả vờ đã bảo đảm. Mục tiêu font ~18 CSS px đạt được khi và chỉ khi
   `css_w ≥ 400`, và ở `css_w = 320` là 14.4 CSS px — vẫn gấp 2.8× baseline 5.1 CSS px.
   Nguyên nhân là trần `CAP = 3.6`, và việc đổi `CAP` là quyết định của người dùng đã
   **từ chối** trong đợt này.
   Về đơn vị của ngưỡng 200: 200 là **logic px** đo bằng `get_global_rect()`.
   ADR 0004 quy định con số này khi `factor = 1.0` nên lúc đó logic px == CSS px;
   sau khi scale, `css_per_logic = factor × css_w / 1280` (bằng 1.125 ở mọi máy portrait
   `css_w ≤ 400`), nên 200 logic px = 225 CSS px trên Pixel 7 (`css_w = 412`) và
   **180 CSS px ở `css_w = 320`** — tức "≥ 200 CSS px" không được bảo đảm trên máy hẹp,
   và điều đó được ghi nhận tường minh chứ không giả vờ đã bảo đảm (180 CSS px vẫn
   vượt xa ngưỡng chạm 44 CSS px yêu cầu).

4. **Câu hỏi / câu trả lời nằm giữa màn hình.** Ở sáu drill và MainMenu, khối
   nội dung chính được canh giữa theo cả trục dọc và ngang, với dung sai đo được
   ≤ 2 px so với tâm viewport. Khi tổng chiều cao nội dung vượt viewport thì phải
   cuộn được chứ không được cắt.

   **Làm rõ (chốt 2026-09-27, sau khi đo thật ở `d1caa20`):** hai vế trên **không
   thể cùng đúng** khi khối nội dung cao hơn viewport — tâm một khối cao hơn cửa
   sổ thì nằm ngoài cửa sổ, không kéo về được. Đo thật ở `366×300`: FormChoice cao
   593 px, tâm lệch 153,5 px; VocabMatch lệch 176,5 px. Quy ước đã chọn:

   - **Nội dung vừa viewport** → tâm lệch ≤ 2 px ở **cả hai trục**, đây là yêu cầu
     đầy đủ và phải có assertion phân biệt được.
   - **Nội dung tràn** → yêu cầu về căn giữa **được coi là đạt**; chỉ assert nội
     dung cuộn tới đáy được và cửa sổ scroll không lệch **ngang**.

   Vì sao dùng hai nhánh, không dùng một đại lượng "tâm vùng nhìn thấy": khi tràn,
   các phần tử con lấp kín cửa sổ scroll, nên union của chúng **đã clip theo cửa
   sổ** luôn bằng đúng `scroll_rect` và tâm nó trùng tâm viewport **với mọi giá trị
   `alignment`**. Đại lượng đó bằng 0 px **theo cấu trúc**, kể cả khi bố cục hỏng —
   đo được, nhưng không phân biệt được. Đó là lỗi ADR 0004 mục 9 ở dạng âm thầm:
   một assertion luôn xanh.

   `366×300` là **viewport thấp giả lập** do delivery này chọn để tạo tình huống
   tràn, thấp hơn mọi điện thoại thật (điện thoại nằm ngang đo được 457 px cao).
   Nó là bài test cho hành vi cuộn, không phải chuẩn bố cục.

5. **Metric đo được, không chỉ cảm nhận.** `UiScale` publish
   `window.__uiMetrics` khi chạy web (`content_scale_factor`, `viewport`,
   `window`, `devicePixelRatio`, và `font_css_px` / `touch_css_px` suy ra từ các
   giá trị đó). Một driver Playwright mới (`tools/qa/ui_scale.py`) đọc nó trên
   Pixel 7 và trên desktop, và **phải đỏ trên build hiện tại** trước khi sửa.

## Alternatives considered

- **Đổi `content_scale_size` sang 720×1280 (portrait).** Rẻ nhất, một dòng
  config. Bác vì nó không sửa gốc rễ: cửa sổ điện thoại 412 CSS px so với nền 720
  vẫn nén 0.57, chữ 16 logic vẫn ra ~9 CSS px. Nó chỉ đổi hằng số trong một công
  thức vốn không cảm biết kích thước cửa sổ.
- **Nhân riêng `font_size` và kích thước nút theo một hệ số "mobile".** Bác vì
  `font_size` override nằm rải rác ở bốn mươi chỗ và nằm ngoài bất kỳ token nào
  (`apply_label_style` — `design_tokens.gd:285` — được định nghĩa mà **không được
  gọi ở đâu cả**). Nhân tay bốn mươi chỗ là bốn mươi cơ hội sót, và phải làm
  lại cho từng màn mới.
- **Đổi sang `stretch/aspect="keep"`.** Bác vì nó làm **tệ hơn**: thêm thanh đen
  hai bên và giữ nguyên tỉ lệ nén 0.845 bên trong.
- **`stretch/mode="viewport"`.** Bác vì `canvas_items` là chế độ các scene hiện
  tại dựa trên (`World` vẽ bằng `_draw()`), và đổi chế độ kéo theo mọi
  `add_theme_font_size_override` đang tính cho canvas.
- **Tách riêng một bố cục portrait cho điện thoại.** Giá trị nhất quán nhất về
  mặt thị giác, và là hướng đúng cho sản phẩm dài hạn. Bác **cho đợt này** vì nó
  là viết lại chín màn, trong khi phần chữ/nút/margin đã sửa được triệt để bằng
  một công thức duy nhất mà giữ nguyên bố cục desktop. Ghi vào Deferred với
  trigger rõ.

## Consequences

- Chữ thân bài lên ~18 CSS px trên điện thoại `css_w ≥ 400` (đạt 14.4 CSS px ở `css_w = 320`,
  gấp 2.8× so với baseline 5.1); nút chạm nhỏ nhất đạt ~54 CSS px trên Pixel 7 và ≥ 44 CSS px
  với `css_w ≥ 327` (ở `css_w = 320` đo được 43.2 CSS px, thấp hơn ngưỡng 1.8% do `CAP = 3.6`).
  Pali lớn nhất lên ~31 CSS px. Bề rộng viewport logic trên Pixel 7 rơi từ 1280 xuống ~366, nên
  câu Pali dài sẽ xuống nhiều dòng hơn — đây là cái giá đã chọn, và lý do margin phải co theo
  (quyết định 2).
- Desktop **không đổi một pixel nào**: cổng scale đóng, `content_scale_factor`
  bằng 1.0, margin helper trả về ~58 thay vì 64 — chênh dưới 6 logic px.
- Mọi assertion cũ về `custom_minimum_size >= 48` và pad ≥ 200×200 trong
  `qa_probe.gd` giữ nguyên nghĩa và vẫn phải xanh.
- Điều này **không** cải thiện: cảm giác gõ (giữ nguyên như PR #14), hiệu năng
  thiết bị yếu, hành vi khi trình duyệt từ chối pop bàn phím ảo, và mọi lỗi còn
  lại của màn World (bản đồ hiển thị rộng, va chạm). Đừng đánh giá bản ghi này
  theo những điều nó không hứa.

## Non-goals

- Sửa IME hay bàn phím ảo (thuộc chuỗi IME của mục 18 nhật ký, đã deploy).
- Dựng bố cục layout portrait riêng (xem Deferred).
- Viết lại `World` map hay va chạm của `world.gd`.
- Chuẩn hoá nút Back cũ về `GameState.return_to_menu()` (đã Deferred ở 0004).
- Bốn action chết trong `input_setup.gd:19-29` (đã là Non-goal ở 0004).

## Deferred

- **Bố cục portrait riêng cho điện thoại** — trigger: khi có phản hồi thực địa
  rằng co vừa trong một viewport hẹp vẫn chật (ví dụ câu Pali bị cắt dòng, hoặc
  `WordOrder` xếp chip vỡ hàng). Khi đó `content_scale_factor` trở thành tạm
  thời, và sáu drill cần một `VBox` riêng cho dọc.
- **`iOS Safari` đã dùng chưa** — ADR 0004 đã đổi renderer sang
  `gl_compatibility` vì lý do này nhưng chưa có ai kiểm. Trigger: có ai mở game
  trên iPhone; nếu `content_scale_factor` hoặc `JavaScriptBridge` đọc DPR
  hỏng ở đó, driver Playwright bổ sung một profile Safari/WebKit vào
  `tools/qa/ui_scale.py`.
- **Chuẩn hoá 40 `font_size` override về token** — trigger: khi có đợt redesign
  chạm `design_tokens.gd`. Hiện token chỉ kiểm soát nút; các Label/LineEdit vẫn
  set tay, nên đổi cỡ chữ toàn cục vẫn là việc sửa tay từng chỗ.
