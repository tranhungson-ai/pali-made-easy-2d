# Plan — Bài 11–15 ready, và 15 NPC bài học

Decision record: `docs/decisions/0003-lessons-11-15-and-npc-rollout.md`

**Baseline:** để trống cho tới khi commit mang decision record và plan này tồn
tại — điền SHA thật ở commit kế tiếp, đúng như `995c3ca` và `2a7f86d` đã làm.

## Goal

Người chơi đi liền mạch từ bài 1 tới bài 15: mỗi bài có một NPC trong thế giới,
bấm E là vào đúng bài đó, và bài 11–15 có nội dung thật để dạy. `ContentDB`
phục vụ 16 bài (0–15), ba gate xanh, và `qa_world()` đỏ lên nếu bất kỳ bài nào
trong 1–15 thiếu NPC.

Ngoài tầm với: bài 16–36 không được curate; không có thành phố mới; không có
loại bài tập mới.

## Allowed scope

```
data/lessons/lesson_11.json .. lesson_15.json   (mới)
scripts/world/world.gd
scripts/tests/qa_probe.gd
AGENT_JOURNAL.md
```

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
sửa, mỗi task một vùng: task 2 thêm NPC bài 4–10, task 3 thêm NPC bài 11–15 và
siết assertion đếm. Vì tuần tự và mỗi task commit trước khi task sau bắt đầu,
không có hai implementer cùng giữ file.

## Tasks

### 1. Curate bài 11–15 từ bản FINAL

**Behaviour.** `data/lessons/lesson_11.json` … `lesson_15.json` tồn tại,
`status: "ready"`, và `validate_content.py --lessons 11 12 13 14 15` qua sạch.

**Direction.** Dùng `AGY_PLAN_CURATE_06_10.md` làm template — cùng quy trình,
cùng nguồn, cùng cách chép đáp án. Nguồn Pali: `data/raw_vi/pages.jsonl`,
**PDF 91–124**. Đáp án `key_status: "book"` chép từ phần BÀI GIẢI ở **PDF
495–509** (bảng trang đầy đủ trong decision record). `title_vi` lấy theo chủ
đề đã xác định cho từng bài. **Không dùng** draft `data/lessons_vi/lesson_11..15.draft.json`
— chúng có `text_vi` rỗng, `pages: None`, và `answer_key` trỏ lệch bài.

**Files.** `data/lessons/lesson_11.json` … `lesson_15.json` (mới).

**Focused verification.** `python tools/pali_extract/validate_content.py
--lessons 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15` — cả 16 bài pass, không chỉ
năm bài mới.

**Document impact.** `AGENT_JOURNAL.md` §3 (READY 11 bài → 16) và §7 do task 3
cập nhật cùng lượt, không tách.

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

### 3. Năm NPC cho bài 11–15, và chuỗi tiến trình liền mạch

**Behaviour.** Bài 11–15 mỗi bài một NPC; tổng cộng **15 NPC bài học** phủ bài
1–15; `qa_world()` đỏ khi bất kỳ bài nào trong 1–15 thiếu NPC; và không NPC nào
trỏ vào bài chưa ready.

**Direction.** Năm lời gọi `_place_npc` nữa, tiếp tuyến đã dựng ở task 2. Chủ
đề: 11 Chủ Ngữ, 12 Tính Từ, 13 Hô Cách, 14 Sử Dụng & Xuất Xứ Cách, 15 Quá Khứ
Phân Từ. Siết assertion đếm thành **15 NPC bài học phân biệt được với NPC
trạm**, và thêm một assertion rằng mọi `lesson` mà NPC bài học trỏ tới đều nằm
trong `ContentDB.ready_numbers` — đó là thứ khiến lỗi "NPC trỏ vào bài không
tồn tại" không thể tái diễn.

**Files.** `scripts/world/world.gd`, `scripts/tests/qa_probe.gd` (vùng world),
`AGENT_JOURNAL.md`.

**Focused verification.** `qa_world()` với ba assertion mới; và một phép đo
chuỗi tiến trình: từ `max_unlocked = 3`, phải có NPC cho bài 4; từ 15, không
NPC nào trỏ ra ngoài 1–15.

**Document impact.** `AGENT_JOURNAL.md` §3 (16 bài ready, 15 NPC), §4 (bản đồ
repo), §7 (việc kế tiếp: cụm curation 16–20).

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| Bài 11–15 ready và hợp lệ | `validate_content.py --lessons 0 … 15` exit 0 | File tồn tại và có `status: ready` nhưng `key_status` sai hoặc đáp án không round-trip vào trang nguồn — validator từ chối | |
| Mỗi bài 1–15 có đúng một NPC bài học | `qa_world()` đếm theo `lesson`, không theo tổng | Đổi con số tổng từ 6 lên 15 mà không phân biệt bài học với trạm: có 15 NPC nhưng bài 7 thiếu, và assertion vẫn xanh | |
| Không NPC bài học nào trỏ vào bài chưa ready | `qa_world()` đối chiếu mọi `lesson` của NPC bài học với `ContentDB.ready_numbers` | Đặt NPC bài 16 (chưa curate): người chơi bấm E, `is_lesson_unlocked` false, NPC thành ngõ cụt — assertion phải đỏ | |
| Chuỗi tiến trình liền mạch từ bài 3 | Đo trực tiếp: hoàn thành bài 3, kiểm có NPC cho bài 4; lặp tới 15 | Có đủ 15 NPC nhưng một NPC trỏ sai `lesson` (ví dụ bài 8 trỏ vào 7) — người chơi mắc kẹt ở 7 dù đếm vẫn đủ | |
| NPC mới không đè công trình hay nhau | `qa_world()` kiểm khoảng cách ≥ 200 px giữa mọi điểm tương tác | Đặt NPC bài 4 lên đúng chỗ Thư viện: hai vùng tương tác chồng nhau, người chơi bấm E mở nhầm cái | |
| Ba gate cũ vẫn xanh | boot headless + `run_headless.ps1` exit 0 | Thêm NPC làm `qa_world` vỡ ở phần khác (ví dụ `forest_in_bounds` tính cả NPC mới) — gate đỏ | |

**Cannot be observed:** bố cục 15 NPC nhìn có rõ ràng và dễ đi không, và tên
NPC có đọc tự nhiên không. Không probe nào phán được hai thứ đó; chúng được
đọc bằng mắt trên ảnh render, và giới hạn này ghi ở đây thay vì che bằng một
assertion đếm khoảng cách rồi gọi đó là bằng chứng về thẩm mỹ.

## Stop conditions

- Nếu validator từ chối nội dung 11–15 vì một ràng buộc chưa biết (ví dụ
  `pdf_pages` ngoài khoảng cho phép của `vi_final`) → `BLOCKED`, không tự nới
  ràng buộc validator.
- Nếu `ContentDB.MAX_LESSON = 20` chặn bài 11–15 → `BLOCKED`; decision record
  đã kiểm là không, nên nếu xảy ra thì giả định đó sai và cần người quyết.
- Nếu sân không đủ chỗ cho 15 NPC ở khoảng cách ≥ 200 px mà không đè công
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
