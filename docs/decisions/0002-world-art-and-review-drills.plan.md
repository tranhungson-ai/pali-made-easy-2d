# Plan — Sāvatthī theo tỉ lệ người, và ba trạm ôn tập mới

Decision record: `docs/decisions/0002-world-art-and-review-drills.md`

**Baseline:** `49bcda0` — commit mang decision record và plan này, trên nhánh
`dely/savatthi-art-and-review-drills`. Mọi diff của lượt này tính từ đó.

## Goal

Người chơi và sáu NPC cao 80 px, mặc cà sa phân biệt được bằng hình; Bảo
Tháp, nhà và rừng ở tỉ lệ khớp với người và chi tiết hơn hẳn; sân chơi
2600 x 1500 với một khu rừng thật; và ba trạm ôn tập mới — điền khuyết câu,
sắp xếp câu, trắc nghiệm dạng biến tố — sinh bài từ dữ liệu 11 bài đã
ready, chấm được, và mở được từ NPC ngoài thế giới.

Ngoài tầm với: không có thành phố hay bài học mới; hệ token UI không đổi;
ba loại bài tập mới không được author tay mà chỉ sinh tự động.

## Allowed scope

```
scripts/world/player.gd
scripts/world/place_art.gd
scripts/world/world.gd
scripts/systems/exercise_gen.gd
scripts/systems/grading.gd
scripts/drills/drill_host.gd
scripts/drills/word_order_drill.gd          (mới)
scripts/drills/form_choice_drill.gd         (mới)
scenes/drills/WordOrder.tscn                (mới)
scenes/drills/FormChoice.tscn               (mới)
scripts/tests/qa_probe.gd
tools/pali_extract/validate_content.py
tools/pali_extract/SCHEMA.md
docs/decisions/0002-world-art-and-review-drills.md
docs/decisions/0002-world-art-and-review-drills.plan.md
AGENT_JOURNAL.md
```

**Mang theo mà không cần liệt kê:** file `.uid` mà Godot sinh cho
`word_order_drill.gd`, `form_choice_drill.gd` và hai scene mới — theo gotcha
`AGENT_JOURNAL.md` §5.10, repo track 75 file `.uid` và bỏ sót chúng là lỗi.
Đã kiểm: `tools/pali_extract/test_validator.py` **không** test `kind` (chỉ
test charset và round-trip) nên nó không cần sửa; `tools/qa/vertical_slice.json`
liệt kê 7 flag và không phủ `qa_ok_pool`/`qa_ok_lesson_bound` nên nó cũng
đứng ngoài — ghi nhận, không hấp thụ.

## Forbidden scope

- `scripts/ui/design_tokens.gd`, `scripts/ui/menu_art.gd`, `scripts/ui/*` —
  `0001` đã cố ý tách palette ngoài trời khỏi hệ token; lượt này không nối
  chúng lại và cũng không cho world chạy theo light/dark.
- `resources/theme/*` — không đổi font hay theme.
- `data/lessons/`, `data/lessons_vi/`, `tools/pali_extract/build_lessons_vi.py`,
  `decode_vi.py`, `extract.py` — không curate, không sinh lại nội dung.
- `scripts/drills/memory_drill.gd`, `vocab_drill.gd`, `table_drill.gd` —
  năm drill hiện có không đổi hành vi. Tên file gợi liên quan vì chúng cũng
  là drill, nhưng không loại nào trong số chúng bị đụng.
- `backend/`, `deploy/`, `vercel.json` — không deploy trong lượt này.
- `AGENTS.md`, `CLAUDE.md` — không đụng.

## Execution envelope

**Protected dirty paths:** cây làm việc sạch tại thời điểm lập plan; nếu lúc
dispatch có path bẩn mới, Control dừng thay vì trộn quyền sở hữu.

**Branch / base / remote / PR:** nhánh `dely/savatthi-art-and-review-drills`
tạo từ `main`, remote `origin`, pull request nhắm `main`.

**Phase pins (từ `AGENTS.md`):** implement = `agy` /
`gemini-3.8-flash-high` / `high`; review = `claude` / `default` / `max`.

**Authority:** được tạo nhánh, commit **chỉ** các path thuộc scope, chạy
gate, push nhánh đã nêu, và mở hoặc cập nhật pull request. Không được merge,
force-push, stash, reset, clean, hay sửa bất cứ gì ngoài scope.

## Tasks

Ba task, chạy tuần tự; mỗi task một implementer mới.

`scripts/tests/qa_probe.gd` được cả ba task sửa, mỗi task một vùng: task 1
thêm `qa_art()`, task 2 thêm case chấm và đếm theo kind, task 3 thêm
`qa_world()`. Vì các task chạy tuần tự và mỗi task commit trước khi task sau
bắt đầu, không có hai implementer cùng giữ file này tại một thời điểm — đây
là lý do file dùng chung vẫn nằm trong scope thay vì bị cấm.

### 1. Nhân vật, NPC và công trình theo tỉ lệ người

**Behaviour.** Người chơi cao 80 px với cà sa (`antaravāsaka` + `uttarāsaṅga`
phủ vai trái, lộ vai phải), đầu trọc, tay chân màu da, còn walk cycle hiện
có. `PlaceArt` vẽ được sáu dáng người phân biệt bằng màu y và tư thế, một
Bảo Tháp ~190 px có đủ ba tầng đế / bán cầu / harmikā / chóp nhiều vòng ô,
một nhà ~240 x 190 px có nền, bậc, hai cửa sổ, bốn cột hiên và mái hai lớp,
và bốn dáng cây.

**Direction.** Giữ `_draw()`; đặt hằng số tỉ lệ theo người lớn (đầu ~11 px,
vai ở `-62`, hông ở `-34`, gối ở `-17`) thay vì nhân hệ số các hằng số cũ,
vì `HEAD_RADIUS = 5.5` trên thân 39.5 px là tỉ lệ chibi, không phải tỉ lệ
người. Thêm `PlaceArt.tint: Color` để chở màu y; dáng chọn bằng `kind`
(`npc`, `npc_bowl`, `npc_sit`, `npc_anjali`). Cây thêm ba dáng nữa bên cạnh
`_tree()` hiện có. Bảo Tháp và nhà vẽ theo cùng lối `draw_rect` /
`draw_colored_polygon` đang dùng — không kéo asset ngoài vào.

**Files.** `scripts/world/player.gd`, `scripts/world/place_art.gd`,
`scripts/tests/qa_probe.gd` (thêm `qa_art()` và flag `qa_ok_art`).

**Focused verification.** Probe đọc hằng số kích thước mới; ảnh chụp world
để người đọc phán hình dáng.

**Document impact.** Không tài liệu nào sở hữu `player.gd`/`place_art.gd`
ngoài chính chúng; `AGENT_JOURNAL.md` §4 liệt kê `scripts/ui/` nhưng không
liệt kê `scripts/world/`, nên lượt này bổ sung dòng đó ở task 3.

### 2. Ba loại bài tập mới: sinh, chấm, và hai scene click

**Behaviour.** `exercise_gen.gd` sinh `cloze`, `word_order` và `form_choice`
từ 89 câu Pali ≥ 3 từ và 131 hàng bảng; `grading.gd` chấm cả ba; `cloze`
chạy trong `DrillHost` qua `kind_filter`; `word_order` và `form_choice` có
scene riêng; validator và `SCHEMA.md` chấp nhận và mô tả ba kind.

**Direction.** Ba kind vào `SHORT_KINDS` (`grading.gd:54-55`) để dùng lại
đường so khớp `answer` cùng `almost`/`missing_marks`. `cloze` che **từ dài
nhất không lặp lại** trong câu; `word_order` xáo bằng seed tất định theo id
câu; `form_choice` chọn cột đáp án bằng cách loại cột 0 và loại cột có tiêu
đề chứa "nghĩa"/"Ý nghĩa"/"Meaning", lấy nhiễu 2 cùng cột khác hàng + 1 cùng
hàng khác cột, và **bỏ qua ô không gom đủ 3 nhiễu phân biệt**. Item sinh ra
giữ quy ước `key_status: "authored"`, `generated: true` như
`exercise_gen.gd` đang làm. Nhân dịp này sửa hai điểm lạc hậu của
`SCHEMA.md`: enum `key_status` thiếu `book`, enum `kind` thiếu `table_cell`.

**Files.** `scripts/systems/exercise_gen.gd`, `scripts/systems/grading.gd`,
`scripts/drills/drill_host.gd`, `scripts/drills/word_order_drill.gd` (mới),
`scripts/drills/form_choice_drill.gd` (mới), `scenes/drills/WordOrder.tscn`
(mới), `scenes/drills/FormChoice.tscn` (mới),
`tools/pali_extract/validate_content.py`, `tools/pali_extract/SCHEMA.md`,
`scripts/tests/qa_probe.gd` (phần drill).

**Focused verification.** `qa_pool()` đếm item theo từng kind mới;
`qa_run_grading()` có case đúng / sai / thiếu dấu cho cả ba;
`qa_drills()` instantiate bảy scene thay vì năm.

**Document impact.** `SCHEMA.md` sở hữu enum `kind` nên phải sửa cùng lượt —
đây là tài liệu duy nhất mô tả hợp đồng exercise. `AGENT_JOURNAL.md` §3 nhận
mục mới ở task 3.

### 2b. Trả lại 34 item `form_choice` bị loại oan

**Sinh ra từ `REPLAN_OR_SPLIT`.** Task 2 đã dùng hết một pass remediation của
nó: re-review chấp nhận việc sửa finding gốc (26 item sai và 7 item tự lộ đáp
án đều biến mất, probe mới độc lập và đã được chứng minh biết đỏ bằng hai
mutation), nhưng bác bỏ kết quả vì sửa quá tay. Đây là task riêng, không phải
vòng sửa thứ hai của task 2.

**Behaviour.** `form_choice` trở lại **224** item: giữ nguyên 49 item bị loại
đúng (36 ở lesson 0, 6 adverbs, 7 tự lộ đáp án) và trả lại 34 item bị loại
oan.

**Direction.** Re-review xác định đúng hai nguyên nhân, cả hai đều là quy tắc
tuỳ tiện chứ không phải phán đoán về dạng Pali:

1. Ô mang gloss tiếng Việt trong ngoặc bị loại, trong khi 75/190 item còn lại
   vẫn giữ gloss tiếng Anh (`dhāvāmi (I run)`). Bất nhất: phải kiểm phần dạng
   **trước** dấu `" ("` thay vì kiểm cả ô.
2. Trần 35 ký tự cắt oan: `Tumhe kiṇissatha (You will purchase)` (36 ký tự) bị
   loại còn `Tumhe desessatha (You will expound)` (35 ký tự) được giữ — lệch
   đúng một ký tự. Bỏ trần tuỳ tiện.

Năm bảng paradigm bị ảnh hưởng: `table_l6_dhav`, `table_l6_as`, `table_l6_ki`,
`table_l8_dhav`, `table_l8_as` — hiện còn 0 item.

**Files.** `scripts/systems/exercise_gen.gd`, `scripts/tests/qa_probe.gd`
(vùng drill).

**Focused verification.** `qa_pool()` đếm số bảng đóng góp ít nhất một item
`form_choice`; năm bảng trên phải khác 0, và `form_choice_count` phải là 224
chứ không phải 190.

**Document impact.** Không tài liệu nào sở hữu hai file này ngoài chính chúng;
`SCHEMA.md` đã mô tả `form_choice` từ task 2 và không đổi.

### 3. Bố trí lại thế giới, mở rộng sân, và nối ba trạm

**Behaviour.** Sân trong 2600 x 1500 với ground và tường bao dựng lại theo
biên mới; cổng đông có khe hở thật; clamp người chơi nới tương ứng; camera
zoom 1.3; khu rừng ~800 x 500 với 30–45 cây bốn dáng và lối đi vào giữa;
sáu NPC đứng đúng chỗ, ba NPC mới mở đúng ba trạm; mọi toạ độ cũ được đặt
lại chứ không nhân hệ số.

**Direction.** Đưa các con số biên thành hằng số có tên
(`PLAY_HALF_EXTENTS`, `FOREST_*`) để probe đọc được thay vì chôn trong thân
hàm. `_activate()` thêm ba nhánh; trạm `cloze` mở `DrillHost` với
`kind_filter = "cloze"`, hai trạm kia mở scene riêng. Nếu một vị trí cũ
không còn hợp lý ở sân mới, đặt lại theo cụm chức năng (khu học phía tây,
chợ phía đông, rừng phía nam), không giữ nguyên toạ độ cũ.

**Files.** `scripts/world/world.gd`, `scripts/tests/qa_probe.gd` (phần
world), `AGENT_JOURNAL.md`, `scripts/world/player.gd` — **chỉ dòng
`cam.zoom`**, `scripts/autoload/game_state.gd`, và `scripts/drills/drill_host.gd`
— **chỉ phần đọc `kind_filter`**.

Vế thứ hai là chỗ hở phân công thứ ba: `kind_filter` là một `@export` của
`DrillHost` (`drill_host.gd:23`) mà không scene nào set, và `world.gd` mở
`DrillHost` bằng `change_scene_to_file` nên không có đường truyền tham số.
Trạm `cloze` cần một đường: `GameState` mang nó qua `pending_kind_filter`
(cùng lối với `pending_lesson` sẵn có) và `DrillHost` đọc nó lúc `_ready`,
rơi về giá trị export khi rỗng. Hai file đó vào scope task 3 chỉ vì đường
truyền này; hành vi drill hiện có không đổi.

Camera zoom là chỗ hở phân công phát hiện lúc dispatch: contract nói zoom
1.3 nhưng nó nằm trong `player.gd`, file task 1 đã accepted, và task 1 không
được giao nó (`player.gd:63` vẫn `Vector2(1.7, 1.7)`). Task 3 nhận đúng một
dòng đó; mọi thứ khác trong `player.gd` vẫn thuộc task 1 và không được đụng.
`LABEL_TOP` thì task 1 đã tự nâng lên `-92` cho khớp tỉ lệ mới — kiểm rồi, đã
xong.

**Focused verification.** `qa_world()` kiểm sáu NPC với màu y phân biệt, sự
tồn tại của ba trạm mới, biên sân và clamp khớp nhau, số cây trong rừng, và
việc `_activate` trên từng NPC mới dẫn tới đúng đích.

**Document impact.** `AGENT_JOURNAL.md` §3 (việc đã xong), §4 (cấu trúc
repo — thêm dòng `scripts/world/`), §7 (việc kế tiếp) phải khớp trạng thái
sau lượt này.

### 5. Nét mặt cho bảy nhân vật, và đầu lên 14 px

**Sinh ra từ amendment 2026-09-17 của decision record.** Chủ dự án yêu cầu
thêm mắt/mũi/miệng và chọn mỗi nhân vật một nét riêng, chấp nhận đánh đổi
tỉ lệ đầu.

**Behaviour.** Người chơi và sáu NPC đều có mắt, mũi, miệng; bảy tổ hợp nét
khác nhau để nhìn mặt là phân biệt được; đầu ~14 px đường kính.

**Direction.** `HEAD_RADIUS` 5.5 → 7.0 ở cả `player.gd` và `place_art.gd`.
Hiện `place_art.gd` **không vẽ một nét mặt nào** và `player.gd` chỉ có một
chấm mắt (`player.gd:129`) — nên đây là lần đầu khuôn mặt tồn tại, không
phải chỉnh sửa cái đã có. Giữ nguyên chiều cao 80 px, sáu màu y và bốn tư
thế. `npc_sit` vừa được vẽ lại ở `f03a0f3` và đã được review chấp nhận —
đừng làm hỏng nó khi thêm mặt.

**Files.** `scripts/world/player.gd`, `scripts/world/place_art.gd`,
`scripts/tests/qa_probe.gd` (vùng art).

**Focused verification.** `qa_art()` phải đổi `player_head_diam` từ 11.0
sang 14.0 và `player_proportions_ok` theo tỉ lệ mới — nếu không, gate đỏ vì
lý do sai. Phần "bảy khuôn mặt khác nhau" **không probe nào kiểm được**: nó
được phán bằng ảnh render, và điều đó ghi thẳng vào cột Cannot be observed
chứ không giả vờ bằng một assertion đọc hằng số.

**Document impact.** `AGENT_JOURNAL.md` §3 và §4 nhận mục mới; amendment đã
nằm trong decision record nên không sửa lại.

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| Người chơi cao ~80 px, mặc cà sa, và cổ liền thân | `qa_art()` đo chiều cao bằng hình học thật (`abs(HEAD_Y) + HEAD_RADIUS`) chứ không qua hằng số chết; phần hình dáng do người đọc diff `player.gd` | Nhân vật vẫn 39.5 px, chỉ đổi màu vàng — probe so số đo bắt được. Hình to nhưng vẫn stickman trần một màu, hoặc đầu vẽ rời khỏi thân thành một khe hở nền — probe **không** thấy; người đọc diff bắt được. Vế thứ hai đã xảy ra thật ở review vòng 1 | |
| Sáu NPC phân biệt được bằng hình, không chỉ caption | `qa_world()` đòi ≥ 5 màu `tint` phân biệt trên sáu NPC | Thêm ba NPC nhưng dùng lại `_person()` cũ, chỉ khác caption — probe so tập `tint` thấy một màu, fail | |
| Bảo Tháp ≥ 190 px và cây có ≥ 4 dáng | `qa_art()` đọc đúng những hằng số mà lệnh vẽ thật sự dùng | Bảo Tháp giữ 36.6 px và thêm hai vòng trang trí — probe so hằng số bắt được. Probe đọc một hằng số không lệnh vẽ nào dùng thì cũng "pass" trong khi hình không đổi — đã xảy ra thật ở review vòng 1 với `DEFAULT_HUT_SIZE` | |
| (task 3) Hai nhà trong world ≥ 240 × 190 px, rừng ≥ 30 cây | `qa_world()` đọc `size_hint` của hai art `hut` trong cây scene World, và đếm cây | Probe đọc một hằng số mặc định thay vì `size_hint` thật: hai nhà vẫn vẽ từ hộp va chạm 120 × 120 và 90 × 90, nhỏ hơn cả nhân vật — probe thấy `size_hint` cũ và fail. Row này **không** thuộc task 1: `world.gd` mới là nơi đặt kích thước nhà, và nó thuộc task 3 | |
| Sân ≥ 2600 x 1500, clamp và zoom khớp | `qa_world()` so `PLAY_HALF_EXTENTS` với biên rừng và đọc zoom | Mở rộng ground nhưng quên clamp: người chơi vẫn bị chặn ở ±760 và **không vào được rừng mới** — probe so clamp với toạ độ rừng, fail | |
| Ba kind mới sinh được item, và không bảng hợp lệ nào bị loại oan | `qa_pool()` đếm item theo kind (mỗi kind ≥ 20) **và** đếm số bảng đóng góp ít nhất một item `form_choice` — phải bằng số bảng thật sự có cột dạng | Kind có trong whitelist `drill_host.gd` nhưng `exercise_gen.gd` không sinh — đếm ra 0, fail. Vế thứ hai bắt lỗi ngược lại: một vị từ quá chặt loại oan item hợp lệ; `form_choice` tụt 273 → 190 vẫn ≥ 20 nên ngưỡng sàn một mình vẫn xanh — đã xảy ra thật ở task 2 | |
| Ba kind mới chấm được đúng / sai / thiếu dấu | `qa_run_grading()` thêm case cho từng kind | Kind sinh ra, hiện lên, người chơi trả lời đúng, và `grade()` trả `no_key` vì thiếu nhánh — probe thấy `no_key` thay vì `correct`, fail | |
| `form_choice` không lấy đáp án từ cột nghĩa | `qa_pool()` đối chiếu `answer` của mọi item `form_choice` với tập giá trị của cột nghĩa trong bảng nguồn | Sinh từ mọi cột: hỏi "dạng biến tố" nhưng đáp án là "Đức Phật" (`table_l10_nom_sg` có cột "Ý nghĩa") — probe thấy `answer` nằm trong cột nghĩa, fail | |
| `cloze` không che từ lặp lại trong câu | `qa_pool()` đếm số lần từ bị che xuất hiện trong câu gốc, phải bằng 1 | Che từ xuất hiện hai lần: câu có hai đáp án đúng, người chơi trả lời đúng bị báo sai — probe đếm ra 2, fail | |
| `word_order` cho cùng một đề ở hai lần sinh | `qa_pool()` sinh pool hai lần và so thứ tự xáo của cùng id | Dùng `RandomNumberGenerator` không seed: cùng câu ra đề khác nhau mỗi lần, người chơi học thuộc vị trí nút — probe so hai lần, fail | |
| Ba NPC mới mở đúng trạm | `qa_world()` gọi `_activate` trên từng area mới và kiểm đích đến | NPC được đặt ra nhưng `_activate` thiếu nhánh: bấm E không có gì xảy ra — probe gọi và thấy đích không đổi, fail | |
| Gate cũ vẫn xanh | `pwsh -File tools/qa/run_headless.ps1` exit 0 | Item sinh ra thiếu `key_status` hợp lệ làm `unusable > 0` — gate đỏ | |
| (task 5) Đầu ~14 px và sáu danh tính NPC phân biệt được | Hai nguồn khác nhau, đừng gộp: `player_head_diam` đọc hằng số lớp `PlayerClass.HEAD_RADIUS` (thứ lệnh vẽ thật sự dùng), còn `npc_identities_distinct_ok` đọc **sáu `PlaceArt` của scene World thật** chứ không từ bản chép cấu hình | Để `character_id` rỗng và suy danh tính từ ngưỡng màu: chỉnh **kênh đỏ** (`tint.r`) của áo trưởng lão từ 0.70 sang 0.78 là ông mặc mặt Bhikkhu mà probe vẫn xanh — đã xảy ra thật ở task 5, bắt bằng mutation của review | |
| (task 5) Bảy khuôn mặt khác nhau | **Không có instrument.** Người đọc ảnh render phán; xem cột Cannot be observed | Một dòng xanh tên `npc_faces_distinct_ok` đọc `get_character_id()` vẫn xanh khi hai nhân vật vẽ **cùng một mặt** — chính mutation đó là lý do assertion được đổi tên thành `npc_identities_distinct_ok` | |

**Cannot be observed:** hình dáng cà sa có ra cà sa không, Bảo Tháp có
"trang nghiêm" không, khu rừng có cảm giác rộng không, khung hình có tụt
không, và — bổ sung sau task 5 — **bảy khuôn mặt có thật sự phân biệt được
không**. Không instrument nào trong repo đo được năm thứ này; chúng được phán
bằng ảnh render do người đọc, và giới hạn đó được ghi ở đây thay vì che bằng
một probe đo hằng số rồi gọi đó là bằng chứng.

Vế khuôn mặt có một bài học kèm theo, đáng giữ: probe từng có một dòng xanh
tên `npc_faces_distinct_ok` đọc `get_character_id()`. Review chứng minh nó mù
với hình vẽ bằng mutation — cho hai nhân vật vẽ **cùng một mặt**, dòng đó vẫn
xanh. Nó đã được đổi tên thành `npc_identities_distinct_ok`, đúng với thứ nó
đo. Một cái tên hứa nhiều hơn phép kiểm là một dạng nói dối, và nó nguy hiểm
hơn một dòng đỏ vì không ai đi kiểm lại nó.

## Stop conditions

- `form_choice` không gom đủ 3 nhiễu phân biệt cho phần lớn bảng → phần
  lớn item bị bỏ, số sinh ra quá ít để là một loại bài tập: `NEEDS_REPLAN`,
  không tự nới quy tắc nhiễu.
- `world.gd` không giữ được chín địa điểm hiện có ở sân mới mà không phải
  bỏ bớt → `BLOCKED`.
- Việc dựng lại tường/cổng đòi mở editor hoặc export → `BLOCKED`; không tự
  mở editor (`AGENT_JOURNAL.md` §5.5).
- Giả định chỉ đúng trên một nền: các lệnh gate dưới đây đã chạy được trên
  Windows với `D:/Project/tools/godot/...`; chưa kiểm trên nền nào khác, và
  lượt này không cần kiểm.

## Closure gates

```bash
# từ D:/Project/Godot-Game
"D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Project/Godot-Game" --quit-after 40
pwsh -File tools/qa/run_headless.ps1
python tools/pali_extract/validate_content.py --lessons 0 1 2 3 4 5 6 7 8 9 10
```

Báo cáo mỗi gate bằng lệnh nguyên văn, dòng tóm tắt nguyên văn, và exit
code. Gate nào bị bỏ thì ghi rõ ranh giới và lý do không quan sát được.
