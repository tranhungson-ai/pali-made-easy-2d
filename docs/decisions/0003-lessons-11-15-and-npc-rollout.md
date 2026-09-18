# Bài 11–15 ready, và NPC cho bài 4–15

## Context

**Người chơi đang bị chặn ở bài 3.** `ContentDB` phục vụ 11 bài ready (0–10),
nhưng thế giới chỉ có **ba NPC bài học** — bài 1, 2, 3 (`world.gd:234-238`).
`pending_lesson` chỉ được set ở đúng một chỗ: `world.gd:_talk()`, tức là chỉ
khi người chơi bấm E vào một NPC bài học. Không có NPC bài 4–10, nên **không
có đường nào mở bài 4–10**: người chơi hoàn thành bài 3, `max_unlocked_lesson()`
lên 4, nhưng không có gì để bấm. Bảy bài đã curate xong nằm ngoài tầm với.

Đây là hệ quả của một giả định đã lỗi thời: khi ba NPC được đặt, chỉ có ba bài
tồn tại. Curation sau đó chạy nhanh hơn việc dựng thế giới, và không ai nối lại.

**Bài 11–15 chưa có nội dung.** `data/lessons/` dừng ở bài 10. Draft trong
`data/lessons_vi/lesson_11..15.draft.json` **không dùng được**: chúng có
`text_vi` rỗng và `pages: None` giống hệt draft 6–10 (mà curation 6–10 đã bỏ
qua, đọc thẳng `data/raw_vi/pages.jsonl`), và tệ hơn, `answer_key` của chúng
**trỏ lệch bài** — bài 14 trỏ sang bài 13, bài 15 trỏ sang bài 14. Tiêu đề
cũng là rác (`"6. Anh ấy tránh xa con chó dữ."`).

**Bản đồ trang đo được** (tìm tiêu đề `BÀI HỌC n` trong thân sách, bỏ mục lục
trang 13 khớp mọi bài):

| Bài | Trang PDF bài học | Trang PDF BÀI GIẢI | Chủ đề (§ sách) |
|---|---|---|---|
| 11 | 90–93 | 495 | §30 Chủ ngữ của một vị ngữ (Chủ Cách) |
| 12 | 94–99 | 499 | §31 Tính từ, danh từ bổ nghĩa, đại từ như tính từ |
| 13 | 100–107 | 501 | §40 Hô Cách, Đối Cách (dt. Nam tánh); mạo từ ca, hi |
| 14 | 108–115 | 503 | Sử dụng Cách, Xuất Xứ Cách (dt. Nam tánh) |
| 15 | 116–123 | 507 | Quá khứ Phân từ, Gốc động từ, các câu mẫu |

11–15 nằm gọn trong **PDF 90–123**; bài 16 bắt đầu ở 124 (EN) và 125 (VN).

**Đính chính bảng trang.** Bản đầu của bảng này ghi 91–94, 95–100, 101–106,
107–114, 115–124 — lệch **một trang ở cả hai đầu** của cả năm bài, và các bài
11, 12, 15 nuốt hẳn một trang của bài kế tiếp. Nguyên nhân: ranh giới được suy
ra bằng cách tìm tiêu đề tiếng Việt `BÀI HỌC n`, mà sách FINAL in **trang tiếng
Anh trước, trang tiếng Việt sau** — nên mỗi bài thật sự bắt đầu sớm hơn một
trang và kết thúc muộn hơn một trang so với lần đo đó. Reviewer của task 1 bắt
được bằng cách đối chiếu `source.pdf_pages` với nội dung trang; đây là bài học
về việc suy ranh giới từ một đầu thay vì đo cả hai.

**Giới hạn đã biết:** `ContentDB.MAX_LESSON = 20` (`content_db.gd:14`), nên bài
11–15 nằm trong tầm. `validate_content.py` đã hỗ trợ `key_status: "book"` và
`source.kind: "vi_final"` từ cụm 6–10.

**Bố cục sân hiện tại.** Sân trong 2600 × 1500 (biên ±1260 / ±710) đang có 12
điểm: 6 NPC (3 bài học + 3 trạm) và 6 công trình (Cetiya, giảng đường, thư
viện, chợ, cổng, rừng tịnh). Vùng còn trống: dải bắc, đông bắc, nam và đông
nam — đủ chỗ cho 12 NPC nữa nếu xếp cách nhau ≥ 180 px (ngưỡng thật dùng trong
assertion; xem phần đính chính ngưỡng bên dưới).

## Decision

**1. Curate bài 11–15 từ bản FINAL, đúng quy trình đã dùng cho 6–10.** Năm
bài mới `data/lessons/lesson_11..15.json`, `status: "ready"`, Pali nguyên văn
từ `data/raw_vi/pages.jsonl`, đáp án `key_status: "book"` chép từ phần BÀI GIẢI
(PDF 495–509). Không dùng draft trong `data/lessons_vi/`; chúng là đầu vào đã
hỏng và bản đồ trang ở trên thay thế chúng.

**2. Mười ba NPC bài học mới, mỗi bài một NPC.** Bài 4–10 (đã ready), bài
0, và bài 11–15 (sau khi task 1 xong), tổng cộng **16 NPC bài học** phủ bài
0–15. Tên theo lối hiện có — **vai trò + chủ đề bài** (`"Acariya — Tương Lai"`,
`"Bhikkhu — Quá Khứ"`) — chứ không dùng tên riêng nhân vật kinh điển.

**Bài 0 vào phạm vi sau khi task 2 review xong.** Nó cùng loại lỗi với bài
4–10: `lesson_00.json` có 10 từ vựng, 2 bảng và 10 bài tập, và
`is_lesson_unlocked(0)` luôn trả `true` (`n <= 1`), nhưng không NPC nào trỏ
vào nó nên cũng không vào được. Bản đầu của item này chốt 15 NPC phủ bài 1–15,
tức bỏ sót đúng loại lỗ hổng mà cả quyết định này tồn tại để bịt. Vì bài 0 phủ
trọn dải `ready_numbers` (0–15), assertion ánh xạ ở task 3 so với **toàn bộ**
`ContentDB.ready_numbers`, không trừ bài nào — nên một bài ready mà thiếu NPC
sẽ đỏ mà không cần ai nhớ cập nhật con số.

**3. Xếp NPC theo thứ tự bài, không rải ngẫu nhiên.** Bài 0–15 đi theo một
tuyến đọc được trong sân, để người chơi thấy mình đang tiến ở đâu. Mỗi NPC
giữ đủ khoảng cách với nhau và với công trình sẵn có, và không NPC nào đè lên
vùng tương tác của công trình khác.

**Đính chính ngưỡng khoảng cách.** Bản đầu của item này ghi **≥ 200 px**, một
con số tròn chưa từng được kiểm là khả thi với bố cục sẵn có — cặp
`Acariya — Bài 1` ↔ `Sāmaṇera — Biến tố` vốn cách đúng **180 px** từ trước
delivery, nên 200 sẽ đỏ ngay. Ngưỡng cuối cùng là **180 px**, suy từ hình học
(Label rộng 160 px cộng biên, và vượt xa khoảng cách cần cho hai vòng va chạm
bán kính 26), cộng ba phép kiểm bề rộng nhãn đo thật bằng
`font.get_string_size`.

**4. `qa_world()` phải đếm được 16 NPC bài học, và biết fail.** Assertion hiện
tại đếm 6 NPC tổng; nó phải phân biệt NPC bài học với NPC trạm, đỏ lên khi một
bài trong `ready_numbers` thiếu NPC, **và đỏ khi hai NPC tráo bài cho nhau** —
đếm đủ số không bắt được hoán vị, và phải đi theo đường `_activate()` chứ
không chỉ đọc meta `lesson` trên node.

## Alternatives considered

**Chỉ thêm NPC cho bài 4–10, để 11–15 chờ.** Loại: người chủ dự án đã chọn
curate trước rồi đặt đủ, và làm nửa vời sẽ phải sửa `world.gd` hai lần cùng một
chỗ.

**Đặt NPC cho bài 11–15 ngay bây giờ, chúng báo "bài chưa mở" cho tới khi
curate.** Loại: thế giới sẽ có năm NPC chết, và người chơi gặp một trạm không
làm gì được — đúng loại ma sát mà việc này đang muốn dẹp.

**Dùng tên riêng nhân vật kinh điển (Anāthapiṇḍika, Visākhā, Sāriputta…).**
Loại: chủ dự án chọn lối vai trò + chủ đề. Thêm nữa, gán một nhân vật kinh điển
vào một bài ngữ pháp là quyết định nội dung cần tra cứu, không phải việc đặt
tên.

**Sửa `build_lessons_vi.py` để draft 11–15 đúng.** Loại: draft 6–10 cũng hỏng
y hệt và curation 6–10 đã chạy tốt mà không cần chúng. Sửa pipeline là việc
riêng, không chặn được gì ở đây.

## Consequences

- **`ContentDB` phục vụ 16 bài (0–15)**, `ready_numbers` mở rộng sau task 1.
  `MAX_LESSON = 20` vẫn đủ, không phải sửa.
- **Chuỗi tiến trình trở nên liền mạch**, và đây là thứ đáng kiểm chứng độc
  lập: từ bài 3, người chơi phải đi được tới bài 15 mà không gặp NPC nào trỏ
  vào bài không tồn tại.
- **`qa_world()` là chỗ dễ hỏng nhất.** Nó đang đếm 6 NPC; nếu chỉ đổi con số
  mà không phân biệt bài học với trạm, nó sẽ xanh trong khi một bài thiếu NPC —
  và nếu chỉ đếm số mà không so ánh xạ, nó sẽ xanh khi hai NPC tráo bài. Cả hai
  đã xảy ra thật trong lượt này.
- **Sân trở nên đông.** 25 điểm tương tác trên 2600 × 1500 là mật độ cao; nếu
  nhìn rối thì cách xử lý là giãn bố cục, không phải bỏ NPC.
- **Không cải thiện:** chất lượng curation. Task 1 tuân theo quy trình đã dùng
  cho 6–10 và validator quyết định; nó không làm nội dung 11–15 tốt hơn hay
  tệ hơn 6–10.

## Non-goals

- **Không curate bài 16–36.** Ngoài phạm vi; 16 bắt đầu ở PDF 125.
- **Không thêm thành phố hay địa danh mới.** Rājagaha/Vesālī vẫn nằm ở mục
  chờ duyệt của `AGENT_JOURNAL.md` §7.
- **Không thêm loại bài tập mới**, không đổi cách chấm, không đụng backend.
- **Không sửa draft hỏng trong `data/lessons_vi/`** — chúng bị bỏ qua, không
  bị xoá; việc dọn chúng là lượt riêng.

## Deferred

- **Cụm curation 16–20** — kích hoạt khi 11–15 đã ready và chạy ổn.
- **Dọn draft hỏng `lesson_*.draft.json` trong `data/lessons_vi/`** — kích
  hoạt khi có người thực sự đọc chúng và bị nhầm.
- **Sửa `build_lessons_vi.py` để draft đúng** — kích hoạt nếu vòng curation
  sau cần draft làm điểm xuất phát.
