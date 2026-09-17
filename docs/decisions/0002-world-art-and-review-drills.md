# Thế giới Sāvatthī: nhân vật mặc cà sa, công trình theo tỉ lệ người, và ba trạm ôn tập mới

## Context

Bốn yêu cầu từ chủ dự án — nhân vật to hơn và mặc cà sa nguyên thủy, NPC
cũng vậy, thêm NPC gắn kiểu bài kiểm tra mới, Bảo Tháp và nhà chi tiết hơn,
rừng rộng hơn — đều rơi vào một chỗ: `scripts/world/` chưa từng được nâng
tỉ lệ kể từ bản dựng đầu, và mọi thứ ở đó vẽ procedural bằng `_draw()`.

**Hiện trạng đo được.** Nhân vật người chơi cao **39.5 px** (chân `y=0` tới
đỉnh đầu `HEAD_Y - HEAD_RADIUS` = `-34 - 5.5`; hằng số ở `player.gd:20-29`),
camera zoom **1.7** và không giới hạn biên (`player.gd:62-65`) — nên trên
màn 1280x720 hình người chỉ chiếm ~67 px và vùng nhìn được là 753 x 424 px
world-space. Nhân vật là stickman trần: một `draw_line` cho thân, hai cho
tay, bốn cho chân, một `draw_circle` cho đầu, mắt là một chấm
(`player.gd:94-138`), màu duy nhất `INK = Color(0.96, 0.86, 0.50)`.

**NPC không phân biệt được bằng hình.** Cả ba NPC — Acariya bài 1, Bhikkhu
bài 2, Upasaka bài 3 (`world.gd:145-147`) — dùng chung một hàm
`_person()` với đúng một màu `PERSON = Color(0.55, 0.75, 0.95)`
(`place_art.gd:36, 71-78`). Chúng chỉ khác caption và vị trí.

**Công trình đang ở tỉ lệ đồ chơi.** Bảo Tháp `_stupa()` rộng 26 px, cao
36.6 px (`place_art.gd:81-95`) — ở tỉ lệ người hiện tại đã là một vật nhỏ,
và sẽ thành vật trang trí tí hon nếu nhân vật cao gấp đôi. Nhà `_hut()` là
một hình chữ nhật cộng một tam giác mái, có đúng một ô cửa
(`place_art.gd:184-194`). Cây `_tree()` cao 31 px (`place_art.gd:116-128`),
và **toàn map chỉ có 6 cây**: ba ở rừng tịnh (`world.gd:153`) và ba trong
lùm phía đông bắc (`world.gd:95`).

**Sân chơi chật so với tỉ lệ mới.** Sân trong là 1600 x 880 px
(`world.gd:84-95`), người chơi bị clamp vào ±760 / ±380 (`world.gd:291`).
Với nhân vật 80 px, đó là 20 x 11 lần chiều cao người — không đủ chỗ cho
một khu rừng.

**Ba loại bài kiểm tra mới đều có nguyên liệu, nhưng không phải ở chỗ dễ
thấy.** Đo trên 11 bài ready:

| Nguồn | Số lượng | Dùng được cho |
|---|---|---|
| `grammar[].examples[]` Pali | 124 câu, nhưng **89 câu chỉ 1 từ** | gần như không |
| `exercises[]` — `given` Pali của `translate_pali_to_en` + `accepted_pali` của `translate_en_to_pali` | **89 câu ≥ 3 từ** (có kèm nghĩa Việt/Anh) | cloze, word_order |
| `tables[]` | 35 bảng, **131 hàng** | form_choice |

Con số 89 câu ≥ 3 từ nằm ở `exercises`, **không** ở `grammar.examples` —
chỗ mà một thiết kế viết vội sẽ nhắm vào rồi sinh ra gần như rỗng. Và 29/35
bảng chỉ có 3 hàng, nên nhiễu cho câu trắc nghiệm không thể chỉ lấy từ
cùng một cột.

**Rủi ro đã có tiền lệ thật trong repo.** `grading.gd:58` khai
`vocab_recall` là một `LLM_KINDS`, nhưng `grade()` không có nhánh nào cho
nó (`grading.gd:184` trả `_no_key()`): một loại bài tập *có tên trong danh
sách hợp lệ, chạy được, và luôn trả về "không có đáp án"*. Đây đúng là hình
dạng lỗi mà ba loại mới phải tránh, và là counterexample mà acceptance phải
bắt được.

## Decision

**1. Nhân vật và NPC theo một tỉ lệ người duy nhất.** Người chơi cao
**80 px** (gấp đôi), tỉ lệ đầu/thân/chân theo người lớn, và mặc **cà sa**:
`antaravāsaka` (y dưới, quấn từ hông tới trên gối) và `uttarāsaṅga` (y
trên, phủ vai trái, chéo qua ngực, **để lộ vai và cánh tay phải**), thêm nếp
gấp và một bình bát. Đầu trọc. Tay chân và phần vai lộ dùng màu da.

**2. Sáu NPC, phân biệt được bằng hình.** Ba NPC cũ giữ nguyên bài học
(1, 2, 3) nhưng đổi sang cà sa; ba NPC mới mỗi con gắn một loại bài kiểm
tra mới. Phân biệt bằng **màu cà sa + dáng đứng**, không chỉ caption:

| NPC | Bài / trạm | Dáng | Màu y |
|---|---|---|---|
| Acariya | bài 1 | đứng chắp tay | vàng nghệ |
| Bhikkhu | bài 2 | đứng cầm bình bát | nâu vàng |
| Upasaka | bài 3 | đứng buông tay | **trắng** (cư sĩ) |
| Bhikkhunī | trạm sắp xếp câu | ngồi | nâu đỏ |
| Ācariya (già) | trạm điền khuyết | đứng cầm bát | vàng sẫm |
| Sāmaṇera | trạm trắc nghiệm biến tố | đứng chắp tay | vàng nhạt |

`PlaceArt` nhận thêm một trường `tint` để chở màu y, thay vì buộc mỗi màu
thành một `kind` riêng.

**3. Công trình phóng theo tỉ lệ mới, không phải phóng to thuần tuý.**
Bảo Tháp lên **~190 px cao, đế ~120 px** với cấu trúc đầy đủ: ba tầng đế
thu nhỏ dần có gờ, khối trung gian, bán cầu (`aṇḍa`), hộp đỉnh
(`harmikā`), chóp với 5–7 vòng ô, finial; thêm sân đá và hai trụ đèn.
Nhà lên **~240 x 190 px** với nền cao, bậc tam cấp, hai cửa sổ có chấn
song, khung cửa, bốn cột hiên, mái hai lớp có diềm, lu nước và chổi bên
hông. Cây có **bốn dáng** (gỗ lớn, cọ, bụi rậm, tre) thay vì một.

**4. Sân chơi mở rộng, và rừng thành rừng thật.** Sân trong từ 1600 x 880
lên **2600 x 1500** (x ±1300, y ±750), ground `ColorRect` lên 4000 x 2800,
clamp người chơi nới theo (x ±1260, y ±710), camera zoom **1.3** để tỉ lệ
mới còn quan sát được. Khu rừng tịnh phình từ 3 cây thành **một khu rừng
~800 x 500 với 30–45 cây** bốn dáng, có lối đi ở giữa dẫn tới gốc cây nơi
mở bài ôn trí nhớ. Tường bao và cổng đông dựng lại theo biên mới — và khe
hở ở cổng đông, mà comment `world.gd:85` mô tả nhưng hình học hiện tại
không có, sẽ có thật.

**5. Ba loại bài kiểm tra mới, sinh tự động, chấm được.**

| `kind` | Hỏi gì | Nguồn | Input | Chấm |
|---|---|---|---|---|
| `cloze` | một từ bị che trong câu Pali, có kèm nghĩa Việt | 89 câu ≥ 3 từ trong `exercises` | gõ | so `answer` |
| `word_order` | các từ của câu Pali đã xáo, xếp lại đúng thứ tự | cùng 89 câu | click theo thứ tự | so câu gốc |
| `form_choice` | dạng ở một cột của bảng, chọn trong 4 lựa chọn | 35 bảng / 131 hàng | click 1 trong 4 nút | so `answer` |

Ba quy tắc bắt buộc khi sinh:

- **`cloze` chỉ che từ không lặp lại trong câu**, và chỉ sinh từ câu ≥ 3
  từ. Che một từ xuất hiện hai lần thì câu có hai đáp án đúng và người chơi
  trả lời đúng bị báo sai.
- **`word_order` chỉ sinh từ câu ≥ 3 từ**, thứ tự xáo phải tất định theo id
  để một câu luôn ra một đề.
- **`form_choice` chỉ lấy đáp án từ cột *dạng***, nhận diện bằng việc cột
  đó không phải cột nhãn (cột 0) và không phải cột nghĩa (tiêu đề chứa
  "nghĩa"/"Ý nghĩa"/"Meaning"). Bảng `table_l10_nom_sg` có cột "Ý nghĩa"
  chứa tiếng Việt — hỏi dạng biến tố mà đáp án là "Đức Phật" là bài sai
  loại. Nhiễu lấy 2 ô cùng cột khác hàng + 1 ô cùng hàng khác cột; ô nào
  không gom đủ 3 nhiễu phân biệt thì **bỏ qua, không sinh**.

Ba `kind` này vào `SHORT_KINDS` của `grading.gd` (cùng đường so khớp
`answer` đã có, hưởng luôn `almost`/`missing_marks`), vào whitelist
`drill_host.gd:155-156`, và vào `EXERCISE_KINDS` của validator cùng
`SCHEMA.md`.

**6. `cloze` không cần scene mới.** `drill_host.gd:23` đã có export
`kind_filter` mà **chưa scene nào set**; trạm điền khuyết dùng nó
(`kind_filter = "cloze"`). `word_order` và `form_choice` cần scene riêng vì
input là click, không phải gõ.

## Alternatives considered

**Vẽ nhân vật bằng sprite/PNG thay vì `_draw()`.** Loại: repo không có một
file ảnh nào (không có `.png.import` hay `.svg.import` nào tồn tại), nên
đường này kéo theo việc tạo và import asset, mất tính nhất quán với phần
cảnh quan còn lại, và vẫn phải vẽ chính những hình đó ở đâu đó. `_draw()`
giữ được lợi thế đã ghi trong `player.gd:8-11`: chi thể cử động được theo
thuật toán.

**Dùng `grammar[].examples[]` làm nguồn cho `cloze`/`word_order`.** Loại:
89 trong 124 câu chỉ có một từ ("dhāvāmi"), nên chỉ 6 câu đủ dài — một loại
bài tập với 6 đề là loại bài tập người chơi thuộc lòng sau hai vòng. Nguồn
đúng là 89 câu ≥ 3 từ trong `exercises`.

**Giữ nguyên kích thước công trình, chỉ phóng nhân vật.** Loại: nhân vật
80 px cạnh nhà 120 px cho ra ngôi nhà cao 2.7 m — sai tỉ lệ theo hướng
ngược lại, và chính chủ dự án đã yêu cầu Bảo Tháp "hoành tráng trang nghiêm
hơn".

**Giữ zoom 1.7 và không mở rộng sân.** Loại: vùng nhìn 753 x 424 px chỉ
còn 9.4 lần chiều cao nhân vật, và yêu cầu "rừng rộng hơn" không thể thoả
trong 1600 x 880.

**Mỗi màu cà sa là một `kind` riêng trong `place_art.gd`.** Loại: sáu màu
thành sáu nhánh `match`, và màu là dữ liệu chứ không phải hình dạng. Một
trường `tint` là chỗ đúng.

**Gộp ba trạm vào một NPC hoặc đặt ở địa điểm không có NPC.** Loại: chủ dự
án đã chọn "mỗi loại một NPC riêng" — người chơi nhớ đường bằng hình dáng.

## Consequences

- **Toàn bộ toạ độ trong `world.gd` phải rà lại.** Mọi `_place` và `_wall`
  hiện tại đặt theo sân 1600 x 880; sân đổi thì chúng phải đặt lại, không
  chỉ nhân hệ số. Đây là phần dễ hỏng nhất của lượt này.
- **`AGENT_JOURNAL.md` §4 phải cập nhật**: dòng `scripts/autoload/` ghi
  `ContentDB (MIN_LESSON 0, MAX 20)` vẫn đúng, nhưng phần mô tả world cần
  thêm ba kind và scene mới.
- **`SCHEMA.md` được sửa hai điểm lạc hậu sẵn có** — enum `key_status`
  thiếu `book`, enum `kind` thiếu `table_cell` — nhân dịp thêm ba kind mới.
- **Pool bài tập tăng từ ~300 lên ~650 item**, nên các ngưỡng QA hiện tại
  (`total_pool >= 300`, `generated >= 200`) vẫn qua nhưng không còn là
  ngưỡng chặt; chúng không được nới trong lượt này.
- **Thẩm mỹ không đo được bằng máy.** "Cà sa trông ra cà sa" và "Bảo Tháp
  trang nghiêm" chỉ có người đọc ảnh chụp mới phán được. Các probe chỉ
  chứng minh được kích thước và sự tồn tại của chi tiết, không chứng minh
  được chúng đẹp.
- **Không cải thiện:** hiệu năng vẽ. Nhiều cây hơn và nhiều lệnh `draw_*`
  hơn trên mỗi khung hình là chi phí thật; nếu khung hình tụt, cách xử lý
  là giảm số cây, không phải thêm tối ưu trong lượt này.

## Non-goals

- **Không thêm thành phố hay địa danh mới.** Rừng rộng ra trong Sāvatthī;
  Rājagaha/Vesālī vẫn nằm ở mục chờ duyệt của `AGENT_JOURNAL.md` §5.8.
- **Không đụng `data/lessons/`, `data/lessons_vi/`, và không curate bài
  11–36.** Ba loại bài tập mới sinh từ dữ liệu 11 bài đã ready.
- **Không đổi hệ token UI.** `scripts/ui/design_tokens.gd` và mọi thứ nó
  phục vụ giữ nguyên; palette của world vẫn hardcode như
  `0001-design-system-v2.md` đã cố ý quyết. Lượt này không kéo world vào
  light/dark.
- **Không sửa những bất nhất đã ghi nhận nhưng ngoài phạm vi**: `return`
  trùng lặp chết ở `drill_host.gd:237-238`, `_prompt_for` thiếu nhánh cho
  `conjugate`/`decline`/`identify_case`, và `drills[].kind` gần như là
  metadata chết. Ghi nhận, không hấp thụ.
- **Không làm `vocab_recall` chấm được.** Nó vẫn là một kind trong
  `LLM_KINDS` mà `grade()` không phục vụ; lượt này chỉ dùng nó làm
  counterexample. Sửa nó là việc riêng.

## Deferred

- **Desktop sign-in** (Google loopback) — giữ nguyên trong backlog
  `AGENT_JOURNAL.md` §7.3; kích hoạt khi có yêu cầu riêng.
- **`ContentDB.MAX_LESSON = 20`** — phải sửa khi promote bài 21+; lượt này
  không promote bài nào. Kích hoạt: cụm curation tiếp theo.
- **Thêm loại bài tập thứ tư** (dịch cả câu, chấm LLM) — có nguyên liệu
  (89 câu + `/grade` đã chạy), nhưng cần bàn riêng về ngưỡng accuracy cho
  câu dài. Kích hoạt: sau khi ba loại này chạy ổn định.
- **Tối ưu vẽ nếu khung hình tụt** — kích hoạt khi có số đo thật, không
  phải khi dự đoán.

## Amendment — 2026-09-17: nét mặt, và đầu 14 px

Chủ dự án yêu cầu thêm **mắt, mũi, miệng** cho nhân vật, và chọn **mỗi nhân
vật một nét riêng** để nhìn mặt là phân biệt được, không phải đọc tên.

Điều này sửa một con số của Decision item 1 và bổ sung một yêu cầu mới:

- **Đầu từ 11 px lên ~14 px đường kính** (`HEAD_RADIUS` 5.5 → 7.0 ở cả
  `player.gd` lẫn `place_art.gd`). Tỉ lệ đầu thành ~17,5% chiều cao, tức
  **lệch khỏi "tỉ lệ người lớn" mà Decision 1 đã chốt** — ~5,5 đầu thay vì
  ~7,3. Đây là đánh đổi có ý thức: ở 11 px thì hai mắt, mũi và miệng cộng
  lại không đủ chỗ để đọc. Ghi lại đây để người đọc sau không tưởng nhầm
  rằng item 1 vẫn đang được giữ nguyên.
- **Bảy khuôn mặt khác nhau**: người chơi và sáu NPC, mỗi nhân vật một tổ hợp
  mắt/mũi/miệng riêng. Đây là tiêu chí *thẩm mỹ*: không probe nào chứng minh
  được "nhìn là phân biệt được", chỉ người đọc ảnh render mới phán được.

**Hệ quả lên acceptance.** `qa_art()` đang assert `player_head_diam == 11.0`
và `player_proportions_ok`; cả hai phải đổi theo con số mới, nếu không gate
sẽ đỏ vì lý do sai. Phần "bảy khuôn mặt" chỉ có người đọc ảnh kiểm được —
đúng như ghi chú "Cannot be observed" sẵn có của plan.

**Không đổi:** chiều cao 80 px, sáu màu y, bốn tư thế, và mọi thứ khác của
ADR này.
