# Plan — Hệ thiết kế parchment v2: một nguồn token, light + dark

Decision record: `docs/decisions/0001-design-system-v2.md`

**Baseline:** `21dd315809d7ca3777b8975a5327e187d9e17787` — commit mang decision
record và plan này. Đây là mốc review; mọi diff của lượt này tính từ đó.

## Goal

Menu, journal và bốn drill cùng đọc từ **một** nguồn token, ở cả light lẫn dark,
với ground và dải cờ khớp bản mới của hệ parchment; chữ Pali render đủ dấu; và
gate font thật sự kiểm được font nào phục vụ vai trò nào.

Ngoài tầm với: bố cục và chuỗi hiển thị không đổi; bảng màu cảnh quan ngoài trời
(`world.gd`, `place_art.gd`, `player.gd`) giữ nguyên; dark mode **không** kiểm
chứng được bằng gate vì headless luôn trả `is_dark_mode() == false`.

## Allowed scope

```
scripts/ui/design_tokens.gd          (mới — nguồn token duy nhất)
scripts/ui/main_menu.gd
scripts/ui/menu_art.gd
scripts/ui/journal.gd
scripts/drills/drill_host.gd
scripts/drills/memory_drill.gd
scripts/drills/table_drill.gd
scripts/drills/vocab_drill.gd
scripts/tests/font_audit.gd
scripts/tests/qa_probe.gd
resources/theme/main_theme.tres
docs/decisions/0001-design-system-v2.md
docs/decisions/0001-design-system-v2.plan.md
AGENT_JOURNAL.md
```

**Mang theo mà không cần liệt kê:** `scripts/tests/QaProbe.tscn` nếu việc mở
rộng probe đòi hỏi (đã kiểm: hiện **không** cần — probe chạy qua autoload và
scene sẵn có). `tools/qa/vertical_slice.json` là kịch bản Hera thứ hai, đã kiểm:
nó **không** liệt kê các runner mới và việc này không đổi điều đó — nằm ngoài
phạm vi, ghi nhận chứ không hấp thụ.

## Forbidden scope

- `scripts/world/world.gd`, `scripts/world/place_art.gd`, `scripts/world/player.gd`
  — bảng màu cảnh quan ngoài trời là chủ ý, không phải chỗ lệch. Tên file gợi
  liên quan (`GROUND`, `INK`) nhưng nội dung không thuộc quyết định này.
- `resources/theme/pali_font.tres` — giữ SystemFont Segoe UI làm fallback.
- `data/lessons/`, `data/lessons_vi/` — không đụng nội dung.
- `scripts/l10n/strings_vi.gd` — không đổi chuỗi.
- `AGENTS.md`, `CLAUDE.md` — path bẩn được bảo vệ, xem dưới.

## Execution envelope

**Protected dirty paths:** `AGENTS.md` (đã sửa) và `CLAUDE.md` (chưa track) —
thuộc bước setup của chủ dự án. Không stage, không ghi đè, không stash, không
reset.

**Branch / base / remote / PR:** nhánh `dely/design-system-v2`, tạo từ `main` tại
`91bce07` (merge commit của PR #1). Remote `origin`
(`tranhungson-ai/pali-made-easy`). PR nháp → `main`.

**Resolved phase pins** (từ `AGENTS.md`): implement `agy` / `gemini-3.8-flash-high`
/ `high`; review `claude` / `default` / `max`. Cả hai phải **soạn argv thủ công**:
Orca chỉ pin được model/effort cho Claude, Codex, Cursor — không cho `agy`; và pin
review là model `default` + effort `max`, mà `--effort` của Orca đòi `--model`.

**Authority:** được tạo nhánh, commit **chỉ** các path trong Allowed scope, chạy
gate, push nhánh đã nêu, mở/cập nhật PR nháp. **Không** merge, force-push, stash,
reset, clean, hay sửa gì ngoài phạm vi.

## Tasks

### 1. Token là một nguồn duy nhất, có cả hai chế độ

**Behaviour.** Tồn tại đúng một nơi định nghĩa màu và font. Không file UI nào còn
khai báo lại hằng màu của riêng nó. Chế độ chọn theo `DisplayServer.is_dark_mode()`.
Nguồn này đọc được từ cả `Control` (theme override) lẫn code vẽ (`draw_rect`,
`draw_polyline` trong `menu_art.gd`).

**Direction.** Hai bảng token (light, dark) cùng một tập khoá; một hàm tra cứu
theo chế độ. Vai trò typography (`pali`, `ui`, `display`) là khoá, không phải
tên font rải rác — vì chính vai trò quyết định font nào phải phủ bộ ký tự nào.

**Files.** `scripts/ui/design_tokens.gd` (mới), `resources/theme/main_theme.tres`.

**Focused verification.** `grep -rnE 'const (GROUND|SURFACE|INK|KIM|SON|FLAG_COLORS)'
scripts/` trả về rỗng ngoài `design_tokens.gd`. Nếu task chưa xong, các bản sao
còn nguyên.

**Document impact.** `docs/decisions/0001-design-system-v2.md` (đã là nguồn của
quyết định); `AGENT_JOURNAL.md` (§4 cấu trúc repo — thêm file mới vào cây).

### 2. Menu và Journal đọc từ token

**Behaviour.** Menu dùng `#F6E7D7` và dải cờ mới; journal rời nền tối sang
parchment, chữ và tiêu đề đọc từ token, và tiêu đề không còn rơi về font mặc định
của theme. Cả hai đúng ở cả light lẫn dark.

**Direction.** `menu_art.gd` không còn `const GROUND`/`FLAG_COLORS` riêng — nó hỏi
token module. Journal thay `Color(0.09,0.10,0.13)` và các màu trạng thái
`(0.65,0.65,0.70)` / `(0.55,1.0,0.65)` / `(1.0,0.90,0.55)` bằng token ngữ nghĩa
(`ink-faint`, `ok`, `kim`).

**Files.** `scripts/ui/main_menu.gd`, `scripts/ui/menu_art.gd`,
`scripts/ui/journal.gd`.

**Focused verification.** `grep -nE 'Color\(0\.(0[0-9]|1[0-9])' scripts/ui/` rỗng;
gate boot headless xanh.

**Document impact.** `AGENT_JOURNAL.md` (§3 mô tả tính năng giao diện).

### 3. Bốn drill đọc từ token

**Behaviour.** `drill_host`, `memory_drill`, `table_drill`, `vocab_drill` rời nền
tối sang parchment, giữ nguyên phân cấp thị giác (tiêu đề 26, đề bài 30, nhập 22,
phản hồi 18) và phân biệt được trạng thái đúng / gần đúng / sai trong cả hai chế độ.

**Direction.** Nền và màu chữ từ token. Màu phản hồi ánh xạ sang token ngữ nghĩa,
không dùng literal.

**Files.** `scripts/drills/drill_host.gd`, `scripts/drills/memory_drill.gd`,
`scripts/drills/table_drill.gd`, `scripts/drills/vocab_drill.gd`.

**Focused verification.** Cùng phép grep như task 2 trên `scripts/drills/`; gate QA
xanh (nó instantiate cả bốn drill và đọc mảng nội bộ của chúng).

**Document impact.** `AGENT_JOURNAL.md` (§3).

### 4. Gate font kiểm được font nào phục vụ vai trò nào

**Behaviour.** `font_audit.gd` không còn cứng `pali_font.tres`. Nó đối chiếu
**mọi font mà token module cấp cho một vai trò** với bộ ký tự mà vai trò đó phải
render: vai trò Pali → 51 ký tự (bộ của `font_audit` hiện tại), vai trò UI → bộ
dấu tiếng Việt. `qa_probe.gd` phơi kết quả này thành một cờ boolean như các cờ khác.

**Direction.** Vai trò là đơn vị kiểm, không phải đường dẫn file — vì Be Vietnam
Pro **hợp lệ** cho vai trò UI và **không hợp lệ** cho vai trò Pali. Kiểm theo file
sẽ hoặc báo động giả, hoặc bỏ sót.

**Files.** `scripts/tests/font_audit.gd`, `scripts/tests/qa_probe.gd`.

**Focused verification.** Gán tạm vai trò `pali` sang Be Vietnam Pro → gate phải
**đỏ** (thiếu `ṅ ṭ ḍ ṇ ḷ ṃ`); hoàn nguyên → xanh. Đây là phép thử phân biệt.

**Document impact.** `resources/theme/README.md` — nó đang nói `pali_font.tres` là
font toàn cục; sau thay đổi này font được chọn theo vai trò.

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| Một nguồn token duy nhất | `grep` không còn `const (GROUND\|SURFACE\|INK\|KIM\|SON\|FLAG_COLORS)` ngoài `design_tokens.gd` | Sửa menu đọc token nhưng để `menu_art.gd` giữ bản sao `GROUND` riêng — hiển thị đúng ở light, lệch ở dark | |
| Light khớp hệ đích | So từng token với `notebooklm-debate/public/index.html` | Đổi `--ground` nhưng quên dải cờ — grep `FLAG_COLORS` vẫn ra tông gốc `#3D7BD9` | |
| Dark là bảng đầy đủ, không chỉ đổi nền | Probe lấy palette dark từ token module, assert giá trị **và** tương phản mực/nền | Dark chỉ đổi nền, chữ giữ màu light `#2A1C12` trên nền `#1A110C` — vô hình | |
| Không còn nền tối lệch hệ | `grep -nE 'Color\(0\.(0[0-9]\|1[0-9])' scripts/ui/ scripts/drills/` rỗng | Đổi ba drill, quên cái thứ tư — grep bắt được đúng file sót | |
| Vai trò Pali phủ đủ 51 ký tự | `font_audit` đối chiếu theo **vai trò**; `qa_probe` phơi cờ boolean | Gán Be Vietnam Pro cho vai trò `pali` — gate hiện tại vẫn xanh vì nó chỉ kiểm `pali_font.tres`; gate mới phải đỏ | |
| Chữ trên nền mới đọc được | Kiểm tương phản ở cả hai chế độ | Đổi nền nhưng giữ nguyên màu chữ cũ | |

**Cannot be observed:** nhánh dark **không** kiểm được bằng gate. Gate chạy
headless và `DisplayServer.is_dark_mode()` trả `false` ở đó (đã đo), nên mọi cờ
boolean của gate chỉ chứng minh được nhánh light. Nhánh dark chứng minh được bằng
probe gọi thẳng palette dark, nhưng **việc nó trông thế nào trên màn hình thật thì
một người phải mở game và xem** — ghi rõ ở đây thay vì tính nó là đã kiểm.

## Stop conditions

`BLOCKED` hoặc `NEEDS_REPLAN` — không tự xoay — khi:

- Có nhu cầu sửa file ngoài Allowed scope.
- Phát hiện tương phản không đạt ở một tổ hợp mực/nền nào đó **mà token không
  giải được** (tức phải đổi giá trị token so với `notebooklm-debate`) — đó là
  thay đổi quyết định, không phải thay đổi cài đặt.
- Literata thiếu nhiều hơn `‟` trên một ký tự thực sự xuất hiện trong
  `data/lessons/` — nghĩa là `font_audit` hiện tại chưa phủ hết nội dung thật.
- Giả định chỉ đã kiểm trên Windows + Godot 4.7.2 headless: `is_dark_mode()` và
  độ phủ font **chưa** kiểm trên web export. Bản web là môi trường phát hành, nên
  nếu task 1–3 chạm hành vi khác nhau giữa hai nền tảng thì dừng và báo.

## Closure gates

Chạy từ `D:\Project\Godot-Game`:

```
pwsh -File tools/qa/run_headless.ps1
"D:\Project\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\Project\Godot-Game" --quit-after 40
python tools/pali_extract/validate_content.py --lessons 0 1 2 3 4 5 6 7 8 9 10
```

Báo cáo mỗi gate kèm **lệnh chính xác, dòng tổng kết nguyên văn, và mã thoát**.
`$?` sau một pipe là lệnh cuối trong pipe, không phải gate.
