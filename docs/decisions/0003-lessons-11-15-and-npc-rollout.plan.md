# Plan — Bài 11–15 ready, và 16 NPC bài học

Decision record: `docs/decisions/0003-lessons-11-15-and-npc-rollout.md`

**Baseline:** `58a26b8` — commit mang decision record và plan này, trên nhánh
`dely/lessons-11-15-npc`. Mọi diff của lượt này tính từ đó.

## Goal

Người chơi đi liền mạch từ bài 0 tới bài 15: mỗi bài có một NPC trong thế giới,
bấm E là vào đúng bài đó, và bài 11–15 có nội dung thật để dạy. `ContentDB`
phục vụ 16 bài (0–15), ba gate xanh, và `qa_world()` đỏ lên nếu bất kỳ bài nào
trong `ready_numbers` thiếu NPC.

Ngoài tầm với: bài 16–36 không được curate; không có thành phố mới; không có
loại bài tập mới.

## Allowed scope

```
data/lessons/lesson_11.json .. lesson_15.json   (mới)
scripts/systems/exercise_gen.gd
scripts/world/world.gd
scripts/tests/qa_probe.gd
AGENT_JOURNAL.md
```

`scripts/systems/exercise_gen.gd` vào scope ở task 1b, không phải từ đầu — nó
chỉ lộ ra khi nội dung mới của task 1 chạy qua gate.

**Mang theo mà không cần liệt kê:** `.uid` nếu Godot sinh thêm (không có script
mới nên nhiều khả năng không). Đã kiểm: `tools/pali_extract/validate_content.py`
**không** cần sửa — nó đã hỗ trợ `key_status: "book"` và `source.kind: "vi_final"`
từ cụm 6–10, và `EXERCISE_KINDS` không đổi vì 11–15 chỉ dùng các kind đã có.

## Forbidden scope

- `data/lessons/lesson_00..10.json` — ready, không đụng.
- `data/lessons_vi/**` — draft hỏng bị **bỏ qua**, không sửa, không xoá.
- `data/raw_vi/**`, `tools/pali_extract/**` (`decode_vi.py`,
  `build_lessons_vi.py`, `extract.py`) — nguồn và pipeline giữ nguyên.
- `scripts/world/player.gd`, `scripts/world/place_art.gd` — dáng người, cà sa,
  công trình, cây đã được review chấp nhận ở ADR 0002. Tên file gợi liên quan
  vì NPC cũng nằm trong `place_art.gd`, nhưng việc này chỉ **đặt** NPC, không
  vẽ thêm dáng mới.
- `scripts/systems/**`, `scripts/drills/**`, `backend/**`, `deploy/**`.
- `AGENTS.md`, `CLAUDE.md`.

## Execution envelope

**Protected dirty paths:** cây làm việc sạch tại thời điểm lập plan; nếu lúc
dispatch có path bẩn mới, Control dừng thay vì trộn quyền sở hữu.

**Branch / base / remote / PR:** nhánh `dely/lessons-11-15-npc`, tạo từ `main`
tại `a2d0301`. Remote `origin`, pull request nhắm `main`.

**Phase pins (từ `AGENTS.md`):** implement = `agy` /
`gemini-3.8-flash-high` / `high`; review = `claude` / `default` / `max`.

**Authority:** được tạo nhánh, commit **chỉ** các path thuộc scope, chạy gate,
push nhánh đã nêu, và mở hoặc cập nhật pull request. Không được merge,
force-push, stash, reset, clean, hay sửa bất cứ gì ngoài scope. **Không deploy**
— delivery này không đụng web hay backend.

Ba task, chạy tuần tự; mỗi task một implementer mới.

`scripts/world/world.gd` và `scripts/tests/qa_probe.gd` được task 2 và task 3
sửa, mỗi task một vùng: task 2 thêm NPC bài 4–10, task 3 thêm NPC bài 0 và 11–15
và siết assertion đếm. Vì tuần tự và mỗi task commit trước khi task sau bắt đầu,
không có hai implementer cùng giữ file.

## Tasks

### 1. Curate bài 11–15 từ bản FINAL

**Behaviour.** `data/lessons/lesson_11.json` … `lesson_15.json` tồn tại,
`status: "ready"`, và `validate_content.py --lessons 11 12 13 14 15` qua sạch.

**Direction.** Dùng `AGY_PLAN_CURATE_06_10.md` làm template — cùng quy trình,
cùng nguồn, cùng cách chép đáp án. Nguồn Pali: `data/raw_vi/pages.jsonl`,
**PDF 90–123** (bảng trang đã đính chính — sách in trang EN trước trang VN, nên
mỗi bài rộng hơn một trang ở mỗi đầu so với lần đo đầu). Đáp án
`key_status: "book"` chép từ phần BÀI GIẢI ở **PDF
495–509** (bảng trang đầy đủ trong decision record). `title_vi` lấy theo chủ
đề đã xác định cho từng bài. **Không dùng** draft `data/lessons_vi/lesson_11..15.draft.json`
— chúng có `text_vi` rỗng, `pages: None`, và `answer_key` trỏ lệch bài.

**Files.** `data/lessons/lesson_11.json` … `lesson_15.json` (mới).

**Focused verification.** `python tools/pali_extract/validate_content.py
--lessons 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15` — cả 16 bài pass, không chỉ
năm bài mới.

**Document impact.** `AGENT_JOURNAL.md` §3 (READY 11 bài → 16) và §7 do task 3
cập nhật cùng lượt, không tách.

### 1b. Hai lỗi mà nội dung mới làm lộ ra

**Sinh ra từ gate đỏ sau task 1.** Không phải việc mới — là hai khiếm khuyết sẵn
có trong `exercise_gen.gd` và `qa_probe.gd`, chỉ lộ diện khi có thêm bài.

**Behaviour.** Gate xanh trở lại, bảng Sandhi của bài 12 đóng góp item, và
ngưỡng `form_choice` không còn là một con số cứng.

**Direction.**

1. **Bảng `table_l12_euphonic` bị loại oan.** Cột `Dạng kết hợp` chứa dạng
   Pali hoàn chỉnh (`nāhaṃ`, `munīdha`) nhưng tiêu đề không khớp allowlist
   `FORM_HEADER_ALLOWLIST`, nên cả bảng bị bỏ — đúng hình dạng lỗi mà task 2b
   đã sửa một lần cho 34 item. Sửa **cả hai vế**, không chỉ thêm từ khoá:
   - thêm `dạng kết hợp` vào allowlist (khớp **cụm**, không phải `kết hợp`
     trần — từ trần sẽ nhận nhầm cột `Các từ kết hợp`);
   - và làm `_is_pali_form_cell` loại ô chứa `+`, vì `na + ahaṃ` là hai từ
     ghép chứ không phải một dạng. Đây là vế làm bản sửa bền hơn: nó từ chối
     theo **nội dung**, không chỉ theo tiêu đề.

2. **`form_choice_exact_ok` là magic number.** Nó assert `== 224`, con số của
   đúng một thời điểm nội dung; reviewer task 5 đã xếp nó vào Minor và
   `AGENT_JOURNAL.md` §7 đã ghi nó như việc cần sửa. Thay bằng một ngưỡng sàn,
   và để `fc_all_tables_contribute` — assertion đã bắt được lỗi số 1 — làm
   việc kiểm chặt.

**Files.** `scripts/systems/exercise_gen.gd`, `scripts/tests/qa_probe.gd`.

**Focused verification.** `qa_pool()` xanh với `fc_all_tables_contribute: true`
và `form_choice_count` tăng lên (bảng Sandhi có 4 hàng); 36 bảng đang đóng góp
không bị mất item nào.

**Document impact.** Không tài liệu nào sở hữu hai file này ngoài chính chúng;
`AGENT_JOURNAL.md` §7 bỏ dòng về magic number khi task 3 cập nhật.

### 2. Bảy NPC cho bài 4–10

**Behaviour.** Mỗi bài trong 4–10 có đúng một NPC bài học trong thế giới, bấm E
mở đúng bài đó, và `qa_world()` đếm được chúng **tách biệt** khỏi ba NPC trạm.

**Direction.** Bảy lời gọi `_place_npc` mới cạnh ba lời gọi hiện có
(`world.gd:234-238`), theo lối **vai trò + chủ đề bài**: bài 4 Đại Từ Nhân
Xưng, 5 Thì Tương Lai, 6 Mệnh Lệnh Cách, 7 Mong Mỏi Cách, 8 Thì Quá Khứ,
9 Phủ Định & Nghi Vấn, 10 Danh Từ Nam Tánh. Mỗi NPC cần `tint`, `posture`,
`character_id` và `lesson` đúng. **Xếp theo tuyến bài 1→15**, cách nhau và cách
công trình sẵn có ≥ 200 px; vùng trống là dải bắc, đông bắc, nam, đông nam.

**Files.** `scripts/world/world.gd`, `scripts/tests/qa_probe.gd` (vùng world).

**Focused verification.** `qa_world()` đếm NPC bài học (không phải tổng NPC) và
kiểm mỗi bài 1–10 có đúng một; nó phải đỏ khi một bài thiếu NPC, không chỉ khi
tổng số sai.

**Document impact.** Không tài liệu nào sở hữu `world.gd` ngoài chính nó;
`AGENT_JOURNAL.md` §4 (bản đồ repo) do task 3 cập nhật.

### 2b. Hai lỗi trong chính acceptance của plan này

**Sinh ra từ review task 2**, và cả hai là lỗi của Control, không phải của
implementer.

**Behaviour.** `qa_world()` đỏ khi một NPC bài học trỏ sai bài (không chỉ khi
thiếu NPC), và có một assertion khoảng cách thật sự tồn tại.

**Direction.**

1. **`expected_lesson_npcs` là hằng số 10.** Nó sẽ vỡ ngay ở task 3 (16 NPC).
   Suy nó từ `ContentDB.ready_numbers` thay vì viết cứng — khi đó thêm bài là
   assertion tự theo, và một bài ready mà thiếu NPC sẽ đỏ mà không phải sửa
   con số.
2. **Mutation cho thấy assertion đếm vẫn XANH khi hoán đổi `lesson` của bài 7
   và 8.** Nó kiểm *số lượng*, không kiểm *ánh xạ*: đủ 10 NPC là qua, kể cả
   khi hai NPC trỏ nhầm bài cho nhau. Thêm assertion rằng tập `lesson` của NPC
   bài học **bằng đúng** `ContentDB.ready_numbers` — đó mới là thứ khiến "trỏ
   sai bài" không thể lọt.
3. **Acceptance table viện dẫn một instrument không tồn tại.** Hàng "NPC mới
   không đè công trình hay nhau" ghi *"`qa_world()` kiểm khoảng cách ≥ 200 px"*,
   nhưng chưa từng có assertion khoảng cách nào được yêu cầu hay viết ra. Đó là
   một hàng acceptance tự bịa instrument — đúng lỗi mà plan này đi bắt ở nơi
   khác. Assertion thật đã được viết ở task 4b, và **ngưỡng cuối cùng là 180 px,
   không phải 200** — 200 là con số tròn plan này tự đặt ra mà chưa từng kiểm
   rằng nó khả thi với bố cục sẵn có. Cặp `Acariya — Bài 1` ↔ `Sāmaṇera — Biến
   tố` vốn cách đúng 180 px từ trước delivery, nên 200 sẽ đỏ ngay. 180 có căn cứ:
   Label rộng 160 px cộng biên, và vượt xa khoảng cách cần cho hai vòng va chạm
   (bán kính 26 mỗi bên). Assertion còn siết thêm ba check bề rộng đo thật.
   Lưu ý: cặp `Acariya — Bài 1` ↔ `Sāmaṇera — Biến tố` chỉ **180 px** và **có
   từ trước delivery này** — ngưỡng phải xử lý nó một cách có lý (dời một
   trong hai, hoặc đặt ngưỡng thấp hơn kèm lý do), không phải nới cho vừa.

**Files.** `scripts/tests/qa_probe.gd`, và `scripts/world/world.gd` nếu phải
dời một NPC.

**Focused verification.** Bốn mutation phải làm `qa_world()` đỏ: thiếu một NPC,
thừa một NPC, hoán đổi `lesson` giữa hai NPC, và kéo hai điểm tương tác lại
gần nhau dưới ngưỡng.

**Document impact.** Acceptance table của plan được sửa cho khớp; xem hàng
khoảng cách bên dưới.

### 3. Sáu NPC cho bài 0 và 11–15, và chuỗi tiến trình liền mạch

**Behaviour.** Bài 0 và bài 11–15 mỗi bài một NPC; tổng cộng **16 NPC bài học**
phủ bài 0–15; `qa_world()` đỏ khi bất kỳ bài nào trong `ready_numbers` thiếu NPC;
và không NPC nào
trỏ vào bài chưa ready.

**Direction.** Sáu lời gọi `_place_npc` nữa, tiếp tuyến đã dựng ở task 2: một
cho bài 0 (GIỚI THIỆU — Mẫu tự), năm cho bài 11–15. Chủ
đề: 11 Chủ Ngữ, 12 Tính Từ, 13 Hô Cách, 14 Sử Dụng & Xuất Xứ Cách, 15 Quá Khứ
Phân Từ. Siết assertion đếm thành **16 NPC bài học phân biệt được với NPC
trạm**, và thêm một assertion rằng mọi `lesson` mà NPC bài học trỏ tới đều nằm
trong `ContentDB.ready_numbers` — đó là thứ khiến lỗi "NPC trỏ vào bài không
tồn tại" không thể tái diễn.

**Files.** `scripts/world/world.gd`, `scripts/tests/qa_probe.gd` (vùng world),
`AGENT_JOURNAL.md`.

**Focused verification.** `qa_world()` với ba assertion mới; và một phép đo
chuỗi tiến trình: từ `max_unlocked = 3`, phải có NPC cho bài 4; từ 15, không
NPC nào trỏ ra ngoài 1–15.

**Document impact.** `AGENT_JOURNAL.md` §3 (16 bài ready, 16 NPC), §4 (bản đồ
repo), §7 (việc kế tiếp: cụm curation 16–20).

### 4. Bài 0 mở nhầm bài 1, và ba hệ quả của nó

**Sinh ra từ integration review.** Một Blocking và ba Important, tất cả đều là
hệ quả của việc delivery này chưa kiểm **hành vi**, chỉ kiểm **dữ liệu**.

**Behaviour.** Bấm E vào NPC bài 0 mở đúng bài 0; và `qa_world()` đỏ khi một
NPC mở sai bài, chứ không chỉ khi meta `lesson` của nó sai.

**Direction.**

1. **Blocking — `pending_lesson = 0` bị hiểu là "chưa set".** `world.gd:388`
   gán `pending_lesson = lesson`, và với NPC bài 0 thì đó là `0`; nhưng
   `world.gd:348,397` cùng `drill_host.gd:49` đều đọc
   `pending_lesson if pending_lesson > 0 else max_unlocked_lesson()`, nên `0`
   rơi vào nhánh "chưa set" và drill mở bài `max_unlocked_lesson()`. Reproduce
   bằng cách lái game: NPC bài 0 mở drill tiêu đề "Bài 1", `lesson_number = 1`.
   Cần một sentinel thật cho "chưa set" (ví dụ `-1`) tách khỏi bài 0 hợp lệ, và
   **migration cho save cũ** — save hiện lưu `pending_lesson: 0` với nghĩa
   "chưa set", nên đọc thẳng thành bài 0 sẽ mở nhầm ở chiều ngược lại.
2. **Assertion phải đi theo đường kích hoạt.** `lesson_mapping_ok` đọc meta
   `lesson` trên node nên xanh trong khi hành vi sai. Thêm assertion mô phỏng
   `_activate` trên từng NPC bài học và kiểm **drill nhận đúng lesson** — đây
   là bài học lặp lại của cả repo: kiểm dữ liệu không phải kiểm hành vi.
3. **Ngưỡng spacing dựa trên tiền đề sai.** Nó suy từ Label khai báo 160 px,
   nhưng 11/25 label bị clamp rộng hơn (tới 262 px) và 11 label lệch tâm tới
   +51 px. Đo bề rộng thật rồi suy ngưỡng từ đó, hoặc thừa nhận giới hạn và
   ghi vào cột Cannot be observed — không giữ một ngưỡng trông chặt mà sai.
4. **`lesson_caption_keywords` là literal thủ công thứ ba.** Thêm bài 16 hợp lệ
   làm gate đỏ. Suy nó từ dữ liệu (caption lấy từ đâu thì kiểm từ đó) thay vì
   bảng viết tay.

**Files.** `scripts/autoload/game_state.gd`, `scripts/world/world.gd`,
`scripts/tests/qa_probe.gd`, và **cả sáu** drill đọc sentinel:
`drill_host.gd`, `table_drill.gd`, `form_choice_drill.gd`, `memory_drill.gd`,
`vocab_drill.gd`, `word_order_drill.gd` — chỉ dòng đọc sentinel ở mỗi file.

Danh sách Target đầu tiên chỉ ghi `drill_host.gd`, trong khi chính constraint
của brief nói cả năm drill kia cũng đọc sentinel. Implementer phát hiện mâu
thuẫn và hỏi thay vì đoán; xác minh cho thấy cả năm đều đọc
`pending_lesson > 0` (`form_choice_drill.gd:39`, `memory_drill.gd:49`,
`table_drill.gd:43`, `vocab_drill.gd:50`, `word_order_drill.gd:42`), nên bỏ sót
bất kỳ file nào là để lại một đường mở nhầm bài cho drill đó.

**Focused verification.** Lái game (hoặc mô phỏng đường activate) và chứng minh
NPC bài 0 mở bài 0; mutation "hoán đổi lesson của hai NPC" phải làm assertion
mới đỏ; save cũ với `pending_lesson: 0` không được mở nhầm bài 0.

**Document impact.** `AGENT_JOURNAL.md` §3 — mục 10 hiện ghi bài 0 "đã sửa",
điều đó **sai** và phải sửa lại cùng lượt.

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| Bài 11–15 ready và hợp lệ | `validate_content.py --lessons 0 … 15` exit 0 | File tồn tại và có `status: ready` nhưng `key_status` sai hoặc đáp án không round-trip vào trang nguồn — validator từ chối | |
| Mỗi bài 0–15 có đúng một NPC bài học | `qa_world()` đếm theo `lesson`, không theo tổng | Đổi con số tổng từ 6 lên 15 mà không phân biệt bài học với trạm: có 16 NPC nhưng bài 7 thiếu, và assertion vẫn xanh | |
| Không NPC bài học nào trỏ vào bài chưa ready | `qa_world()` đối chiếu mọi `lesson` của NPC bài học với `ContentDB.ready_numbers` | Đặt NPC bài 16 (chưa curate): người chơi bấm E, `is_lesson_unlocked` false, NPC thành ngõ cụt — assertion phải đỏ | |
| Chuỗi tiến trình liền mạch, không bài nào bị bỏ | Đo trực tiếp: hoàn thành bài 3, kiểm có NPC cho bài 4; lặp tới 15 | Có đủ 16 NPC nhưng một NPC trỏ sai `lesson` (ví dụ bài 8 trỏ vào 7) — người chơi mắc kẹt ở 7 dù đếm vẫn đủ | |
| NPC mới không đè công trình hay nhau | `qa_world()` kiểm khoảng cách tối thiểu giữa mọi điểm tương tác, với ngưỡng suy từ hình học (Area2D bán kính 26, Label rộng 160) chứ không phải số tròn | Đặt NPC bài 4 lên đúng chỗ Thư viện: hai vùng tương tác chồng nhau, người chơi bấm E mở nhầm cái — assertion đỏ. **Hàng này từng viện dẫn một instrument không tồn tại** (task 2b sửa); và cặp `Acariya — Bài 1` ↔ `Sāmaṇera — Biến tố` 180 px có sẵn sẽ làm nó đỏ nếu ngưỡng đặt tuỳ ý | |
| (task 3) NPC bài học trỏ đúng bài, không chỉ đủ số | `qa_world()` so tập `lesson` của NPC bài học với `ContentDB.ready_numbers` | Hoán đổi `lesson` của hai NPC cho nhau: đếm vẫn đủ nên assertion số lượng xanh, nhưng người chơi học nhầm bài — assertion ánh xạ phải đỏ. Đã xảy ra thật khi mutation task 2 | |
| (task 1b) Bảng Sandhi bài 12 đóng góp item | `qa_pool()` báo `fc_all_tables_contribute: true` và `form_choice_count` tăng đúng số hàng của bảng | Thêm `kết hợp` trần vào allowlist: cột `Các từ kết hợp` cũng được nhận, sinh item hỏi "các từ kết hợp của quy tắc a + a = ā" với đáp án `na + ahaṃ` — sai loại, và đếm vẫn đủ nên xanh | |
| (task 1b) Không bảng nào đang đóng góp bị mất item | So `form_choice_count` và per-table trước/sau | Vị từ mới chặt hơn dự kiến, loại thêm cột hợp lệ ở bài khác — tổng giảm, hoặc một bảng tụt về 0 | |
| Ba gate cũ vẫn xanh | boot headless + `run_headless.ps1` exit 0 | Thêm NPC làm `qa_world` vỡ ở phần khác (ví dụ `forest_in_bounds` tính cả NPC mới) — gate đỏ | |

**Cannot be observed:** bố cục 16 NPC nhìn có rõ ràng và dễ đi không, và tên
NPC có đọc tự nhiên không. Không probe nào phán được hai thứ đó; chúng được
đọc bằng mắt trên ảnh render, và giới hạn này ghi ở đây thay vì che bằng một
assertion đếm khoảng cách rồi gọi đó là bằng chứng về thẩm mỹ.

## Stop conditions

- Nếu validator từ chối nội dung 11–15 vì một ràng buộc chưa biết (ví dụ
  `pdf_pages` ngoài khoảng cho phép của `vi_final`) → `BLOCKED`, không tự nới
  ràng buộc validator.
- Nếu `ContentDB.MAX_LESSON = 20` chặn bài 11–15 → `BLOCKED`; decision record
  đã kiểm là không, nên nếu xảy ra thì giả định đó sai và cần người quyết.
- Nếu sân không đủ chỗ cho 16 NPC ở khoảng cách tối thiểu mà không đè công
  trình → `NEEDS_REPLAN`; cách xử lý là bàn việc mở rộng sân, không tự nới
  khoảng cách.
- Giả định chỉ đúng trên một nền: các lệnh gate chạy trên Windows với
  `D:/Project/tools/godot/...`; chưa kiểm trên nền khác, và lượt này không cần.

## Closure gates

```bash
# từ D:/Project/Godot-Game
"D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Project/Godot-Game" --quit-after 40
pwsh -File tools/qa/run_headless.ps1
PYTHONIOENCODING=utf-8 python tools/pali_extract/validate_content.py --lessons 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15
```

Báo cáo mỗi gate bằng lệnh nguyên văn, dòng tóm tắt nguyên văn, và exit code.
Gate nào bị bỏ thì ghi rõ ranh giới và lý do không quan sát được.
