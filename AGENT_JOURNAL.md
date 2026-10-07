# AGENT JOURNAL — Pali Made Easy (bàn giao cho AI agent kế tiếp)

> Cập nhật: 2026-09-23 (PR #12 `c4edfbf` — bridge bàn phím điện thoại trên web: IME shim trong head_include + harness `tools/qa/web_ime/`, đã deploy, chờ verify thiết bị thật; ADR 0004 — điều khiển cảm ứng trên màn hình + chuyển renderer Compatibility + 48px touch targets; PR #9 `cb96776` — đảo chuỗi chấm LLM + loại model chấm sai; PR #8 `d1b058c` — thông báo save hỏng + trạm cloze; PR #7 `3e1a44a` — mở tiến trình, bỏ xoá phước, caption bài cho NPC; PR #6 `abad621` — chấm đồng nghĩa + trạng thái đăng nhập; PR #5 `8e3bf36` — bài 11–15 + NPC; PR #3 `7259d23` — Sāvatthī). Đọc file này trước khi làm bất kỳ việc gì —
> nó là hợp đồng hiện trạng + quy tắc bắt buộc. Văn phong Việt trộn thuật ngữ Anh là chủ đích.

## 1. Dự án là gì

**Pali Made Easy** — game 2D Godot 4.7.2 học tiếng Pali cho người Việt, world mở
(Sāvatthī), drills spaced-repetition (Leitner), phi thương mại cá nhân.
UI 100% tiếng Việt. Repo: `D:\Project\Godot-Game` (git `main`, private GitHub
`tranhungson-ai/pali-made-easy`).

## 2. Stack live (đã deploy, đã verify)

| Thành phần | URL / nơi |
|---|---|
| Frontend (Godot web export, threads) | **https://pali-made-easy.vercel.app** |
| Backend (Node/TS, Cloud Run) | https://pali-api-742310641350.asia-southeast1.run.app |
| GCP project | `pali-made-easy` (billing `01CFA4-7354E0-BEC73A`, region asia-southeast1, Firestore (default)) |
| GitHub | `tranhungson-ai/pali-made-easy` (PRIVATE) |
| Nguồn nội dung | `tools/pali_extract/source/pali_du_hoc_final.pdf` (bản FINAL Việt 771tr, đã decode) |

## 3. Đã hoàn thành (theo thứ tự thời gian)

1. **Vòng kiểm chứng hera** (live-editor bridge): tạo node → chạy → verify → dọn.
   Skill: `.agents/skills/hera-godot/`. Editor phải do NGƯỜI mở (`Open-Project.cmd`).
2. **Deploy hạ tầng**: web export threads + COOP/COEP trên Vercel; backend Cloud Run +
   Firestore; Google Sign-In. Chi tiết deploy xem §6.
3. **Nội dung**: pipeline tiếng Việt — `decode_vi.py` (font Cambria subset thiếu
   ToUnicode → giải mã bằng glyph-ID map font hệ thống, 771 trang đọc được 100%),
   `build_lessons_vi.py` → draft 36 bài (`data/lessons_vi/`), thiết kế lộ trình
   `data/lessons_vi/PROGRAM.md`. **READY 16 bài (0–15)**:
   - Bài 0 GIỚI THIỆU (mẫu tự/phát âm, PDF 45–49, luôn mở)
   - Bài 1–5: nâng nguồn FINAL (`source.kind: "vi_final"`, text_vi nguyên văn sách)
   - Bài 6–10: curated bởi agy worker, đáp án **key_status "book"** nguyên văn từ
     phần Bài Giải (PDF 485–494)
   - Bài 11–15: curated theo cùng quy trình (ADR 0003). **Bảng trang đính chính:**
     sách FINAL in **trang EN trước trang VN**, nên mỗi bài rộng hơn một trang ở
     mỗi đầu so với cách đo bằng tiêu đề tiếng Việt — 11: PDF 90–93, 12: 94–99,
     13: 100–107, 14: 108–115, 15: 116–123; đáp án ở BÀI GIẢI PDF 495–509
   - Validator: `python tools/pali_extract/validate_content.py --lessons 0 … 15`
4. **Tính năng game**: giao diện trang đầu parchment/lotus/spine ngũ sắc (mẫu:
   `design/menu_mock.html`, đã duyệt; vẽ procedural trong `scripts/ui/menu_art.gd`);
   **Esc** → lưu + sync leaderboard rồi về menu; công đức **tổng chỉ cộng dồn**
   (dâng phước ghi sổ `spent`, dư = total − spent; leaderboard = lifetime);
   lặp drill thưởng ×0.8ⁿ⁻¹ (save **schema v2**, `completed_drills` bool→số lần);
   leaderboard hiện **email đầy đủ**; drill **tiếng Việt trước** (answer_vi/
   given_vi/vi-gloss) + nhận **đồng nghĩa đại từ** (`grading.gd
   GLOSS_SYNONYM_GROUPS`).
5. **Chấm điểm LLM**: khi chấm cục bộ sai + đã đăng nhập + kind ∈
   {translate_pali_to_en, translate_en_to_pali, answer_in_pali, vocab_recall} →
   `POST /grade` → `{verdict, accuracy 0–1, feedback VN}` → phước theo
   `compute_reward(accuracy)`. Chuỗi failover: **deepseek-v4.1-flash** (OpenCode GO,
   base `https://opencode.ai/zen/go/v1`) → **qwen3.8-flash** (token-plan Aliyun) →
   **OpenRouter** (`GRADE_LLM_OR_MODELS`, thử lần lượt) → giữ chấm cục bộ.
   Key chỉ nằm trong Cloud Run env, KHÔNG trong repo/web.
   - **Sửa chuỗi failover (PR #4, merge `20edabf`, deploy revision `pali-api-00010-4cj`):**
     chuỗi từng chết hoàn toàn và im lặng — mọi request rơi về chấm cục bộ. Ba nguyên nhân
     đo được: (a) `grade.ts` không gửi header `x-opencode-session` mà OpenCode GO bắt buộc
     (`400 MissingSessionID`; có header thì `200`), và vì `callProvider` trả `null` cho **mọi**
     lỗi nên primary chết mà chuỗi không báo gì; (b) chỉ có một fallback là qwen, lúc đó đã hết
     hạn mức tuần (`429`); (c) biến `GRADE_LLM_MUSE_MODEL` có trên Cloud Run nhưng code không
     đọc, và model đó trả `500`. Đã thêm header (uuid mới mỗi request), thêm tầng OpenRouter với
     hai model đo được — `inclusionai/ling-3.0-flash-sante:free` (3/3 verdict đúng, 2.5s) và
     `nex-agi/nex-n2.5-mini:free` (2/3, 1.8s, khác nhà nên không chết chung) — và bỏ biến muse.
   - **Bài học lặp lại:** `callProvider` trả `null` cho mọi lỗi khiến `400` trông y hệt sự cố
     nhà cung cấp. Khi một tầng "im lặng", nghi ngờ cấu hình trước khi nghi ngờ dịch vụ.
6. **Sửa lỗi chấm điểm key_status "book" & QA gate (commit `a76b814`):**
   - `scripts/systems/grading.gd:135` trước đó từ chối mọi bài tập `key_status: "book"` với `no_key` (`content_db.gd` hỗ trợ `"book"` từ commit `6435e8b` và `drill_host.gd` hỗ trợ từ commit `077773c` nhưng bỏ sót `grading.gd`). Toàn bộ bài 6–10 (118 bài tập) bị ảnh hưởng: trả lời đúng bị báo sai với đáp án rỗng, và do `drill_host.gd:258` chỉ chuyển LLM khi verdict là `wrong` nên `no_key` không bao giờ kích hoạt fallback. Đã sửa: `grading.gd` chấp nhận `"book"` cùng với `"authored"`.
   - Các assertion `content` và `punna` trong QA probe vốn là snapshot cứng bị lỗi thời, che lấp lỗi thật duy nhất (`pool`). Đã chuyển thành kiểm tra bất biến (invariant); `pwsh -File tools/qa/run_headless.ps1` exit 0 (`QA PROBE PASS`).
   - `is_lesson_unlocked()` và `max_unlocked_lesson()` trong `game_state.gd` giờ tuân theo `ContentDB.ready_numbers`, người chơi hoàn thành hết bài ready không bị chuyển đến bài chưa có nội dung.
7. **Design System v2 & tương phản màu chữ (dely/design-system-v2):**
   - Đưa hệ thống token tập trung vào `scripts/ui/design_tokens.gd` (nguồn duy nhất từ `notebooklm-debate/public/index.html`), hỗ trợ palette hai chế độ sáng/tối (light/dark ground).
   - Tách biệt vai trò font: `ROLE_PALI` (Literata Italic/SemiBold với fallback `pali_font.tres`), `ROLE_UI` (Be Vietnam Pro), `ROLE_DISPLAY` (Literata SemiBold), giải quyết triệt để vấn đề tofu box tiếng Pali.
   - Sửa tương phản đạt chuẩn WCAG AA (≥ 4.5:1 chữ thường, ≥ 3:1 chữ lớn) trên nền parchment sáng `#F6E7D7` và tối `#1A110C`: dùng `ink` và `ink_soft` cho chữ, `nila` cho phản hồi "gần đúng" và ô khuyết bảng chia, `bad` cho lỗi/báo sai, `ok` cho đúng; giữ `kim` cho viền/focus/trang trí.
   - Gộp danh sách màu cờ Phật giáo về một nguồn `FLAG_TOKEN_KEYS` duy nhất tra cứu trực tiếp qua palette active.
   - Chốt nhánh bằng `c35aeea`, đã merge vào `main` qua PR #2 (merge commit `0ab6d29`):
     - `qa_probe.gd` thêm `qa_palettes()` — probe tương phản WCAG AA (≥ 4.5:1 chữ
       thường, ≥ 3:1 chữ lớn) cho 7 cặp màu trên **cả hai** palette, kèm assert
       light/dark phải khác nhau ở `ground`/`surface`/`ink`/`ink_soft`; expose
       `qa_ok_palettes` + `qa_palettes_report`.
     - Token hoá hoa sen: thêm `lotus_heart`/`lotus_petal` vào cả hai palette,
       `menu_art.gd` hết hardcode `#C98A4B`/`#D9A94E`.
     - Placeholder `ink_faint` → `ink_soft` ở `drill_host.gd` + 4 drill + label
       Status của menu (đủ tương phản).

8. **Pin dely đổi sang `claude` (2026-09-16):** khối managed trong `AGENTS.md` chuyển
   review phase từ `omp` (`cline-pass/cline-free/deepseek-v4.1-flash`) sang
   `claude` / `default` / `max`; implement vẫn `agy` / `gemini-3.8-flash-high` / high.
   Thêm `CLAUDE.md` chỉ chứa `@AGENTS.md` để Claude Code nạp cùng nội dung.
9. **Thế giới Sāvatthī theo tỉ lệ người & ba trạm ôn tập mới (dely/savatthi-art-and-review-drills, ADR 0002):**
   - **Nhân vật & NPC tỉ lệ người lớn:** Người chơi và 6 NPC cao ~80 px, mặc cà sa nguyên thuỷ (`antaravāsaka` + `uttarāsaṅga` vắt vai trái, để lộ vai phải), đầu trọc (từ task 5 đầu nới lên ~14 px và mỗi nhân vật có mắt/mũi/miệng riêng — xem mục dưới), da tay chân màu da. Sáu NPC phân biệt trực quan bằng 4 tư thế (`npc` buông tay, `npc_anjali` chắp tay, `npc_bowl` ôm bình bát, `npc_sit` ngồi thiền kiết già) và 6 màu y/trang phục qua `PlaceArt.tint` (Acariya: saffron; Bhikkhu: ochre; Upasaka: trắng `is_lay`; Ācariya già trạm điền khuyết: deep saffron; Bhikkhunī trạm xếp câu: nâu đỏ; Sāmaṇera trạm trắc nghiệm biến tố: pale saffron).
   - **Công trình & cảnh quan đúng tỉ lệ:** Bảo Tháp Cetiya cao ~190 px, đế ~120 px với đầy đủ ba tầng đế, khối trống tròn, bán cầu `aṇḍa`, hộp `harmikā`, chóp 7 tầng ô và finial; 2 Tăng xá (huts) mở rộng kích thước thật ≥ 240 × 190 px với nền đá, bậc tam cấp, chấn song cửa sổ, cột hiên và lu nước/chổi; cây cảnh quan có 4 dáng phân biệt (`timber`, `palm`, `shrub`, `bamboo`).
   - **Mở rộng khuôn viên Sāvatthī:** Sân trong nới từ 1600 × 880 lên 2600 × 1500 px (ground `ColorRect` 4000 × 2800 px, player clamp ±1260 / ±710 px), camera zoom điều chỉnh về 1.3; tường bao bao quanh có khe hở cổng đông thật sự rộng 160 px; khu rừng tịnh phía nam ~800 × 500 px gồm 36 cây 4 dáng với lối đi ở giữa dẫn tới cội cây ôn trí nhớ.
   - **Ba loại bài tập mới & dây kết nối trạm:**
     - Sinh tự động từ dữ liệu 11 bài ready: `cloze` (che từ dài nhất không lặp lại từ 89 câu Pali ≥ 3 từ), `word_order` (xáo từ tất định theo id), `form_choice` (trắc nghiệm chọn dạng biến tố từ bảng với 224 items qua 32 bảng paradigm, loại trừ cột nghĩa tiếng Việt/nhãn).
     - Hai scene click mới: `WordOrder.tscn` và `FormChoice.tscn`. Trạm cloze mở `DrillHost` qua dây truyền `GameState.pending_kind_filter`. Cả ba loại bài tập đều chấm được qua `grading.gd SHORT_KINDS`.
   - **Kiểm chứng độc lập & probe biết chuyển đỏ:** `qa_probe.gd` bổ sung `qa_art()` (kiểm tra kích thước nhân vật, tháp, cây, y phục) và mở rộng `qa_world()` (xác nhận 6 NPC với ≥ 5 màu y và ≥ 4 tư thế, 3 trạm mở đúng scene, trạm cloze có bộ lọc và chặn cấp tiến độ bài rỗng, clamp khớp hình hộp va chạm tường thật, 2 nhà ≥ 240 × 190 px, 36 cây trong rừng nằm đúng vùng `FOREST_RECT`, spawn người chơi không đè địa điểm). Toàn bộ các assertion của `qa_world()` đã được kiểm chứng biết chuyển đỏ (RED) qua mutation testing.
   - **Khắc phục sau review (task 3 remediation):**
     - Guard `drill_host.gd:_finish()`: chỉ cấp phước và gọi `complete_lesson` khi `_attempted > 0`, triệt tiêu lỗ hổng trạm cloze tự động thăng cấp bài học khi queue rỗng.
     - Trạm cloze trong `world.gd`: kiểm tra `_has_cloze_exercises(lesson)` trước khi chuyển scene; hiển thị toast thông báo nếu bài hiện tại chưa có câu cloze thay vì mở màn hình trống.
     - Dời spawn người chơi về `Vector2(0, 0)` để cách xa vùng tương tác của Thư viện (`Vector2(-200, 50)`).
     - Probe `qa_world()` đối chiếu trực tiếp hình hộp va chạm của tường biên (`StaticBody2D`) với `PLAY_HALF_EXTENTS`, duyệt 36 cây trong `FOREST_RECT`, kiểm tra ≥ 4 tư thế NPC và assert trạm cloze không thăng cấp bài rỗng.
   - **Nét mặt, định danh nhân vật & hai sửa đổi cấu trúc (task 4, 5, 6):**
     - `npc_sit` vẽ lại thành người ngồi thật (đùi, đầu gối, bàn chân, tay hai đoạn có khớp) — bản trước render ra "tượng bán thân trên bệ", và **không probe nào thấy**: chỉ render ảnh rồi nhìn mới phát hiện.
     - `pending_kind_filter` giờ **được tiêu thụ đúng một lần**: `drill_host.gd` đọc rồi xoá ngay trong `_ready`, nên bộ lọc không rò sang phiên drill sau. Trước đó nó chỉ an toàn vì cả hai nơi mở `DrillHost` tình cờ ghi đè — an toàn theo quy ước, không theo cấu trúc.
     - **Đầu lên ~14 px** (`HEAD_RADIUS` 5.5 → 7.0 ở cả `player.gd` và `place_art.gd`), tức ~17,5% chiều cao thay vì ~13,75%. Đây là **đánh đổi có ý thức, đã ghi thành amendment trong ADR 0002** vì nó lệch khỏi "tỉ lệ người lớn" mà Decision 1 chốt — ở 11 px không đủ chỗ cho mắt + mũi + miệng.
     - **Bảy khuôn mặt riêng**: người chơi + 6 NPC, mỗi nhân vật một tổ hợp mắt/mũi/miệng. `get_character_id()` là **khoá dispatch của lệnh vẽ** (`_draw_npc_face(head_pos, get_character_id())`).
     - **`character_id` được set tường minh** tại 6 chỗ `_place_npc` trong `world.gd`. Trước task 6 biến này luôn rỗng, nên `get_character_id()` tự suy danh tính bằng ngưỡng màu (`tint.g > 0.65` phân biệt Sāmaṇera/Acariya, `tint.r < 0.75` phân biệt trưởng lão/Bhikkhu) — nghĩa là **mặt là một hàm của màu y**: chỉnh **kênh đỏ** (`tint.r`, thành phần đầu của `Color(0.70, 0.28, 0.08)`) của áo trưởng lão từ 0.70 sang 0.78 là ông mất lông mày trắng và mặc mặt Bhikkhu, trong khi probe vẫn xanh toàn bộ. Giờ heuristic màu chỉ còn là fallback cho `PlaceArt` dựng ngoài world.
     - Probe `qa_art()` **đọc 6 `PlaceArt` từ scene World thật** thay vì chép cứng cấu hình của `world.gd` — chính bản chép cứng đó là thứ khiến lỗi trên vô hình.
     - Assertion đổi tên `npc_faces_distinct_ok` → **`npc_identities_distinct_ok`**, vì nó kiểm **danh tính** phân biệt chứ không kiểm **hình vẽ** khác nhau. Hình dáng mặt chỉ người đọc ảnh render phán được — ghi ở cột "Cannot be observed" của plan.
   - **Ghi nhận các bất nhất ngoài phạm vi (chưa sửa):** `vocab_recall` trong `LLM_KINDS` không có nhánh xử lý trong `grade()`, lệnh `return` trùng lặp chết tại `drill_host.gd:243-244`, `_prompt_for` thiếu nhánh cho `conjugate`/`decline`/`identify_case`, `form_choice_count == 224` là exact-equality sẽ vỡ khi nội dung đổi, và ba khuôn mặt yếu đã được review ghi nhận: mặt người chơi trùng nhánh fallback `_:` của `_draw_npc_face`, mặt Bhikkhu nhoè thành hình chữ Y ở ~18 px, mặt Acariya đọc thành "có râu mép".

10. **Bài 11–15 ready & 16 NPC bài học (dely/lessons-11-15-npc, ADR 0003):**
   - **Curate bài 11–15** từ FINAL, cùng quy trình cụm 6–10, đáp án `key_status: "book"`
     chép từ BÀI GIẢI PDF 495–509. Draft trong `data/lessons_vi/` **không dùng được**
     (text_vi rỗng, `pages: null`, `answer_key` lệch bài) — bỏ qua, không sửa.
   - **Đính chính bảng trang:** lần đo đầu lệch một trang ở **cả hai đầu** của cả năm
     bài, vì sách FINAL in **trang EN trước trang VN** còn ranh giới được suy từ tiêu đề
     tiếng Việt `BÀI HỌC n`. Bảng đúng: 11: 90–93, 12: 94–99, 13: 100–107, 14: 108–115,
     15: 116–123.
   - **16 NPC bài học phủ bài 0–15** (trước đó chỉ có bài 1–3). Đây là **sửa lỗi chặn
     tiến trình**, không phải trang trí: `pending_lesson` chỉ được set trong
     `world.gd:_talk()`, nên không có NPC nghĩa là không có đường vào — người chơi mắc
     kẹt ở bài 3 dù bài 4–10 đã ready, và bài 0 (Mẫu tự, luôn mở) cũng không vào được.
   - **Ba assertion của `qa_world()` được sửa** sau khi review bắt lỗi:
     `expected_lesson_npcs` suy từ `ContentDB.ready_numbers` thay vì hằng số; thêm
     assertion ánh xạ (đếm đủ **không** bắt được hai NPC hoán đổi bài cho nhau — mutation
     chứng minh nó xanh); và thêm assertion khoảng cách vốn **chưa từng tồn tại** dù
     acceptance table của plan viện dẫn nó.
   - **Hai khiếm khuyết cũ lộ ra khi thêm nội dung:** bảng Sandhi bài 12 bị loại oan
     (cột `Dạng kết hợp` chứa Pali thật nhưng không khớp allowlist — sửa bằng cách thêm
     **cụm** `dạng kết hợp` **và** cho phép kiểm ô từ chối ô chứa `+`), và
     `form_choice_exact_ok` là magic number `== 224` (đổi thành ngưỡng sàn).
   - **Task 4 — bài 0 mở nhầm bài 1 (integration review bắt, Blocking).** `pending_lesson`
     dùng `0` làm cả "bài 0" lẫn "chưa set", nên NPC bài 0 rơi vào nhánh
     `pending_lesson > 0` và mở `max_unlocked_lesson()` — lái game thì thấy drill
     tiêu đề "Bài 1". Đã tách sentinel `UNSET_LESSON = -1` (migration: save cũ lưu
     `0` nay đọc thành `-1`), sửa cả **sáu** nơi đọc (`drill_host` + 5 drill), và
     thêm `lesson_activation_ok` — assertion **đi theo đường `_activate()`** thay vì
     đọc meta `lesson`, vì chính việc đọc meta là thứ khiến lỗi này lọt.
     Kèm hai sửa: `spacing_ok` giờ đo bề rộng nhãn thật (`font.get_string_size`)
     và `_place`/`_place_npc` căn giữa bằng `label.get_minimum_size().x` — 11/25
     nhãn render rộng hơn 160 px (tới 262 px) nên tâm lệch, sửa **thế giới** chứ
     không nới assertion; và `lesson_caption_keywords` suy từ dữ liệu thay vì
     literal thủ công thứ ba.
   - **Ghi nhận sau review task 3 (chưa sửa):** assertion "tập lesson bằng
     `ready_numbers`" mà plan chỉ định làm instrument **không bắt được hoán vị** — thứ
     thật sự bắt là các check sequence/caption mà implementer tự thêm; ngưỡng khoảng
     cách suy từ Label khai báo 160 px trong khi **11/25 label render rộng hơn, tới
     262 px**, nên một overlap thật vẫn xanh; và `lesson_caption_keywords` là literal
     thủ công thứ hai phải bảo trì — thêm bài 16 hợp lệ vẫn làm gate đỏ, đúng loại lỗi
     mà việc suy `expected_lesson_npcs` từ ContentDB tồn tại để diệt.

11. **Chấm đồng nghĩa tiếng Việt & trạng thái đăng nhập (PR #6, merge `abad621`):**
   - **Bug chấm sai đồng nghĩa (một dòng).** `grading.gd:_gloss_variants` kiểm
     `text.to_lower().contains(phrase)` nhưng `replace` trên **chuỗi gốc**, nên
     `answer_vi` viết hoa đầu câu ("Ông ấy trú ngụ.") **không sinh được biến thể
     nào** — người trả lời "Anh ấy trú ngụ." bị chấm `wrong`. Sửa: `lower.replace`.
     Đo được: **737/737** hoán đổi đại từ trên 170 gloss chấm `correct`, và
     **410/410** bài giữ nguyên exact/almost/wrong.
   - **Trạng thái đăng nhập.** Chưa đăng nhập giờ được nhấn bằng token `son` kèm
     một dòng nói rõ ích lợi (đăng nhập mở đường chấm dễ dãi hơn cho câu trả lời
     tự do); đã đăng nhập hiện **email thật** (lưu trên `CloudSync.get_email()`,
     không còn tự giải mã JWT hay với vào biến private). Email **không** vào save,
     không vào log, không gửi lên server (canary test của review).
   - **Hai gate mới, đã chứng minh biết đỏ:** `son`/`ground` + `son`/`surface`
     vào `text_pairs` của `qa_palettes()` (7 → 9 cặp); và một case chấm đồng nghĩa
     trong `qa_run_grading()` (`syn=correct/wrong`).
   - **Quyết định sản phẩm (không đổi):** LLM **không** chấm mọi câu. Chỉ gọi khi
     chấm cục bộ trả `wrong` **và** đã đăng nhập — nên người chưa đăng nhập vẫn
     chơi trọn vẹn, chỉ không có LLM đỡ các câu diễn đạt tự do.
   - **Đã deploy web (`pali-made-easy.vercel.app`)** cùng lượt: export từ `main`
     `7f566a2`, `index.pck` **2.222.700 bytes** (bản cũ 17/09 là 2.087.144), Vercel
     alias vào domain chính, và bản live khớp byte-for-byte với bản local. Trước đó
     bản live là build **17/09** nên menu vẫn ghi "11 bài học sẵn sàng" dù
     `ContentDB` đã có 16 — con số đó đến từ build cũ, **không** phải hardcode.
   - **Ghi nhận chưa sửa:** khớp đại từ theo **substring** nên `'Họ đi học.'`
     không nhận `'Bọn họ đi học.'` (đo được 0/737 hiện nay) — đổi sang khớp theo
     ranh giới từ sẽ đổi hành vi cả bốn nhóm, cần thiết kế riêng. Và một ghi chú
     hành vi: trao đổi `/auth/code` thất bại nay xoá phiên cũ còn hiệu lực
     (tự phục hồi bằng một cú bấm), review xếp non-blocking.

12. **Mở tiến trình, không còn xoá phước, và NPC nói rõ bài (PR #7, merge `3e1a44a`):**
   - **Bỏ cổng tuần tự.** `is_lesson_unlocked` từ `n <= 1 or completed_lessons.has(n-1)`
     xuống còn `ContentDB.ready_numbers.has(n)`; người chơi vào thẳng bài 12 từ save mới
     được. Cổng *readiness* giữ nguyên — bài chưa ready vẫn bị từ chối (`unready_guarded`).
   - **Nút "Bắt đầu" ẩn khi đã có save** (chủ dự án chọn bỏ hẳn đường chơi lại, không
     thêm hộp thoại xác nhận). `_on_start()` gọi `reset_progress()` là đường duy nhất
     còn lại, nay bị chặn bởi `has_usable_save()`; `menu_wipe_prevented` chứng minh bài
     đã hoàn thành sống sót qua `_on_start()`.
   - **16 NPC bài học có caption nêu số bài** (`"Ācariya - Bài 0 — Mẫu tự"`, …). Lần đầu
     chỉ ra 15 vì caption bài 0 không khớp khuôn `"X - Bài N"` mà 15 cái kia được viết
     lại từ đó — sửa ở `044d144`. `spacing_ok` vẫn xanh dù nhãn dài ra.
   - **Hồi quy do chính thay đổi này gây ra, review bắt được (Important 1).**
     `max_unlocked_lesson()` đi lên qua `is_lesson_unlocked` nên trả **15**, mà **bảy**
     call site dùng nó làm fallback khi không có bài pending — nên mọi trạm dưới sân mở
     **Bài 15** cho người đã hoàn thành **không gì**. Đo được: baseline bài 1 vs candidate
     bài 15. Sửa ở `49741b8` bằng `fallback_lesson()` = bài ready thấp nhất **chưa hoàn
     thành**, `max_unlocked_lesson()` uỷ quyền lại kèm comment. Probe nay báo
     `fresh_fallback_lesson: 1` / `mid_course_fallback_lesson: 6`.
     **Bài học brief:** brief nêu tên hàm nhưng **không** liệt kê call site của nó.
   - **Save đọc không được từng khoá cứng menu (Important 2).** `has_save()` là
     `FileAccess.file_exists`, nên save hỏng vẫn ẩn Start **và** `_on_continue()` trả về
     im lặng — không đường vào, không đường lùi. Nay save không load được coi như **không
     có save** (`has_usable_save()`) và `_on_continue()` có đường thất bại hiện ra.
   - **Còn nợ, cố ý không sửa lượt này (review xếp non-blocking):**
     `_on_continue()` đặt thông báo lỗi **rồi** gọi `_refresh()` nên bị ghi đè — người
     chơi được vào nhưng không được nói vì sao; assertion `corrupt_recovery_visible`
     hiện **tự chứng nhận rỗng**, đúng loại "gate xanh không đo gì" đã ghi ở mục 10.
     Sửa là đảo hai dòng, nên đi kèm lần chạm tới file đó. Và fallback của **trạm cloze**
     giờ đưa người mới về Bài 1 — bài này sinh **0** câu cloze nên trạm chỉ báo toast
     chứ không mở; nên chọn bài chưa xong **có** cloze, hoặc top-up như
     `word_order_drill._pick_items()`.

13. **Thông báo lỗi save không bị xoá, và trạm điền từ mở được cho người mới (PR #8, merge `d1b058c`):**
   - **Hai món nợ của PR #7.** `_on_continue()` đặt thông báo lỗi rồi gọi `_refresh()`
     — mà `_refresh()` ghi đè `Status.text`; và trạm cloze rơi vào Bài 1 (sinh **0** câu
     cloze) nên chỉ hiện toast. Chủ dự án chọn: trạm mở **bài ready thấp nhất chưa xong
     mà có cloze**, phiên chơi một bài, không top-up từ bài khác.
   - **Đảo hai dòng là chưa đủ — review bắt được.** `_on_sync_state_changed` →
     `_refresh()` ghi lại `Status` khi có callback cloud đang bay, và bản web tự khởi
     động một cái trong `_ready()`. Đo được ở bản trung gian: `status_after` = thông báo
     lỗi, `status_after_sync` = chuỗi tóm tắt trở lại. Nay thông báo nằm trong field
     `_notice` mà `_refresh()` áp lại, và **mọi writer của `Status.text` đều sở hữu
     `_notice`**.
   - **Assertion tự chứng nhận rỗng.** `corrupt_recovery_visible` cũ là
     `not Status.text.is_empty()` — luôn đúng vì `_refresh()` luôn ghi tóm tắt. Nay so
     nội dung với `Strings.t(Strings.ERR_SAVE_LOAD_FAILED)`, chuỗi đưa vào
     `strings_vi.gd:113` nên probe không còn chứa tiếng Việt. Đúng thứ tự + sai chữ
     trước đây **xanh**, nay đỏ (exit 1).
   - **Vòng phải REPLAN_OR_SPLIT.** Remediation đầu sửa Minor 4 bằng cách thay
     `completed_lessons.clear()` bằng một phép tự gán — no-op — nên Test C mất trạng thái
     "người mới" mà comment của nó vẫn khẳng định, và **thừa hưởng** trạng thái từ thứ tự
     chạy (hiện rỗng chỉ vì `qa_no_repeat()` tình cờ kết thúc bằng `reset_progress()`).
     Review đo hệ quả: với `{1,2,3,4,5}` thừa hưởng, `fallback_lesson()` trả 6 — bài
     **có** cloze — nên bản pick hỏng mở được trạm và probe **PASS, exit 0**; đúng cái
     regression nhánh này sinh ra để chặn đi qua an toàn. Control route
     `REPLAN_OR_SPLIT`, chủ dự án duyệt vòng mới; instrument quyết định chạy cả hai
     chiều: trước `9898572` PASS exit 0 → sau `a9148da` FAIL exit 1.
   - **Ba vòng review, một reviewer độc lập:** CHANGES_REQUESTED → CHANGES_REQUESTED
     (reviewer tự rút lại Minor 4 cũ của chính nó là yếu) → **ACCEPT**. `world.gd` được
     xác nhận byte-identical với candidate đã accept — implementer có sửa tạm file này
     để dựng mutation rồi `git checkout`, nên đây là thứ đáng kiểm riêng.
   - **Ghi nhận, không sửa:** `status_not_resurrected` chứng nhận đường failed-path,
     không chứng nhận "câu trả lời bảng xếp hạng còn trên màn hình" — đúng với điều nó
     tuyên bố nhưng hẹp hơn cái tên. `ERR_SAVE_FAILED` vẫn chưa dùng; `_sign_in_requested`
     vẫn không bao giờ được gán `true` nên poll GIS token là dead code (cả hai có trước).

14. **Đảo chuỗi chấm LLM, và loại model chấm sai thành đúng (PR #9, merge `cb96776`):**
   - **Thứ tự mới:** OpenRouter → OpenCode (`deepseek-v4.1-flash`) → qwen. Lý do: qwen
     cạn quota, nên mỗi request tới tầng 2 tốn một round-trip thất bại trước khi rơi
     xuống model trả lời được. Thay đổi nằm ở `backend/src/grade.ts`.
   - **Spike đo 4 model trước khi viết code** (36 mẫu/model, đúng system prompt và
     payload của backend):
     | model | JSON hợp lệ | verdict đúng | latency median |
     |---|---|---|---|
     | `nex-agi/nex-n2.5-pro:free` | 36/36 | **36/36** | 2.4s |
     | `inclusionai/ling-3.0-flash-sante:free` | 36/36 | 31/36 | 2.2s |
     | `nex-agi/nex-n2.5-mini:free` | 32/36 | **18/36** | 1.8s |
     | `dots-studio/dots-3-note-preview:free` | 1/8 | 1/8 | 13.1s |
   - **`nex-n2.5-mini` đang là model dự phòng trong production và chấm sai.** Với
     "Con chó đang chạy ngoài sân." so đáp án "Ông ấy trú ngụ trong tịnh xá.", 12 lần
     chạy cho ra **2 lần `correct`, 4 lần `almost`** — học viên sai hoàn toàn mà được
     khen. `dots-3-note-preview` trả chuỗi **rỗng** 7/8 lần. Cả hai bị loại.
     `GRADE_LLM_OR_MODELS` nay = `nex-agi/nex-n2.5-pro:free,inclusionai/ling-3.0-flash-sante:free`.
     **Không truy hồi được** nex-mini đã chấm bao nhiêu câu sai: backend không log
     provider trước thay đổi này.
   - **Thêm log `[grade] served by <tier> <model>`** ở cả ba tầng — đây là instrument
     duy nhất chứng minh tầng nào phục vụ, vì failover im lặng khiến việc đảo thứ tự
     không kiểm chứng được ngoài production. Log **không** chạm key, nội dung request,
     hay câu trả lời của model.
   - **Guard 503 ở `routes.ts` chỉ kiểm hai key đầu** — với OpenRouter lên tầng 1, một
     deployment chỉ có `GRADE_LLM_OR_API_KEY` sẽ trả 503 dù chấm được. Đã bổ sung.
   - **Review `ACCEPT`**, tái hiện độc lập thứ tự bằng stub `fetch`: baseline
     `opencode → qwen`, candidate `openrouter ×2 → opencode → qwen`; early return của
     OpenRouter không rò sang tầng sau; `x-opencode-session` chỉ còn ở OpenCode.
   - **Deploy `--update-env-vars "^@^GRADE_LLM_OR_MODELS=..."`** — delimiter `^@^` để
     gcloud không tách giá trị chứa dấu phẩy. Đã verify: 13 env var, không có biến rác.
   - **Đã đóng ở PR #10 (`6a480a8`):** thêm `console.log('[grade] all tiers failed')`
     trước `return null`. Trước đó không có log khi **mọi** tầng fail, nên "chuỗi rơi
     hết" không phân biệt được với "log hỏng". `--numstat` là `1 0` — một dòng thêm,
     không dòng nào xoá. Review đo bằng stub `fetch`: mọi tier fail → **đúng 1 dòng**
     cho 4 lần gọi provider (đặt trong nhánh fail của từng tầng sẽ thành 4 dòng), và
     dòng này **không bao giờ** xuất hiện cùng `served by`.
   - **Đổi model tầng 1 lần nữa (2026-09-19, revision `pali-api-00013-xvv`):**
     `GRADE_LLM_OR_MODELS` = `deepseek/deepseek-v4-flash-0731:free,nex-agi/nex-n2.5-pro:free`
     — `sante` bị thay, deepseek lên trên nex. Đo được deepseek **chậm hơn** (`median
     9.1s` so với `2.4s` của nex) và có **~14% lần lỗi kết nối** (`URLError` ở 19.1s,
     không phải HTTP), nhưng nó **vẫn trả 200 đúng lúc nex và sante trả 429** — tức
     không nằm chung nhóm hạn mức `free-models-per-day-high-balance`. Chủ dự án chọn
     đổi lấy khả năng sống sót khi hai model kia cạn quota.
   - **Hạn mức thật của OpenRouter free: `1000 request/ngày`, reset `00:00 UTC`.**
     Đo được lúc cạn (`X-RateLimit-Remaining: 0`). Đây là con số cần theo dõi: nếu
     người chơi thật dùng hết, mọi request rơi xuống tầng 2 và **dòng log
     `served by openrouter` sẽ vắng mặt** — đó là dấu hiệu nhận biết, không cần đọc
     dashboard. Log production đầu tiên (19/09) cho thấy 5× `opencode`, 1× `qwen`,
     1× `all tiers failed`, **0× openrouter** vì quota đã cạn.
   - **Các spike cũng đốt quota này** (~160–200 request cho 4 vòng đo). Khi đo model
     OpenRouter, nhớ rằng mỗi lần chạy 36 mẫu là 36 request trừ vào 1000/ngày.

15. **Điều khiển cảm ứng trên màn hình & chuyển renderer Compatibility (dely/touch-controls, ADR 0004):**
   - **Chơi được trên điện thoại qua trình duyệt web:** World bổ sung D-pad 8 hướng neo góc trái dưới (~240×240 px, lượng hoá góc thành action qua hàm thuần `TouchControls.pad_actions_for`), nút E góc phải dưới gửi xung action qua `Input.parse_input_event` (giữ 1 frame trước khi thả); nút Menu ở góc trên phải xuất hiện ở mọi cảnh trừ MainMenu/Boot, gọi chokepoint `GameState.return_to_menu()`. Desktop mặc định ẩn toàn bộ lớp cảm ứng (`auto-hide`).
   - **Chuyển renderer sang Compatibility (WebGL2):** Cấu hình `[rendering] renderer/rendering_method="gl_compatibility"` trong `project.godot`, xoá bỏ rào cản WebGPU trên Safari iOS (trước đó mặc định Forward Plus). Toàn bộ hình ảnh vẽ bằng thủ tục `_draw()` nên không đổi pixel nào.
   - **Neo HUD World (responsive):** Chuyển `_prompt` sang neo đáy-giữa (`Control.PRESET_CENTER_BOTTOM`), `_toast` phía trên prompt, punna giữ nguyên trên-trái, khắc phục lỗi vỡ bố cục trên màn hình dọc độc lập với cảm ứng.
   - **Tùy chọn cảm ứng (cộng dồn save):** Thêm key `"touch_ui"` (0=auto, 1=bật, 2=tắt) trong save dictionary round-trip, kèm nút cycle chuyển đổi trực quan tại MainMenu.
   - **Điểm chạm tối thiểu 48px:** Thêm token `MIN_TOUCH_SIZE := Vector2(48, 48)` và helper `apply_min_touch_size` trong `design_tokens.gd`, áp dụng cơ học cho toàn bộ nút tại 6 drill (`DrillHost`, `FormChoice`, `WordOrder`, `VocabRecall`, `VocabMatch`, `Memory`, `Table`), `Journal`, và — theo đúng chữ "menu" của decision 8, bổ sung ở bản remediation integration review — bảy nút MainMenu (vòng lặp `_apply_style`, phủ cả nút TouchUiButton thêm lúc chạy); riêng nút Menu của lớp cảm ứng được nâng tối thiểu lên 88×48.
   - **QA gate thứ 13 (`qa_ok_touch`):** Kiểm chứng toàn bộ 7 assertion trong `qa_touch()` (chokepoint menu, d-pad actions, interact pulse, ma trận visibility, renderer compatibility, save persistence, và bố cục HUD không đè D-pad + nút đủ 48px — từ bản remediation, row 7 dựng thêm `MainMenu.tscn` và đo cả nút E/Menu của layer TouchControls, báo tên đúng nút vi phạm trong `failed_drills`). Đã kiểm chứng chuyển đỏ và mutation testing chỉ đúng drill/nút bị thiếu helper.
   - **Deploy web (2026-09-23):** sau merge PR #11 bản live vẫn là build 18/09 (thời
     PR #8) — phát hiện bằng đường dẫn file `autoload/TouchControls` (grep identifier
     trong pck luôn 0, không được đọc absence làm bằng chứng — memory `godot-pck-inventory`).
     Export headless từ `17380d9` (tree identical với `16f7b78` — hai commit
     proposal/revert triệt tiêu nhau), `index.pck` **2.238.776 bytes**,
     `vercel deploy --prod` verify khớp byte-for-byte với local
     (`sha256 969b8f7d…`). Bản live nay có đủ touch controls + Compatibility.

16. **Bridge IME web mobile — bàn phím điện thoại gõ được vào ô trả lời (dely/mobile-ime-bridge, PR #12, merge `c4edfbf`):**
   - **Bug người dùng báo (Android + GBoard):** bàn phím ảo mở, gõ không hiện ký tự.
     Root cause tái hiện headless (Playwright + CDP, Pixel 7 emulation): Godot 4.7.2
     web export focus một `div.ime` ẩn (contenteditable) cho bàn phím ảo nhưng chỉ
     bridge **composition** events vào `LineEdit`; các `input` events commit trực tiếp
     của bàn phím mobile (`insertText`, `deleteContentBackward`, `deleteWordBackward`,
     `insertParagraph`, `insertFromPaste`) bị rơi — chữ nằm lại trong div rồi bị xoá.
   - **Fix không đụng engine:** shim JS (nguồn duy nhất `tools/qa/web_ime/ime_shim.js`)
     nhúng vào `html/head_include` của `export_presets.cfg` (script Google Sign-In giữ
     byte-nguyên vẹn): insert* → phát lại composition sequence trên chính div;
     delete* → synthetic `Backspace`/`Delete` keydown+keyup trên canvas (biến thể xoá
     từ kèm Ctrl); `insertParagraph` → synthetic `Enter` (= `ui_accept` **toàn cục** —
     Minor residual risk, review ghi nhận). Listener capture mức document, guard chống
     double-insert (cờ `composing` + skip `insertCompositionText`) — mutation bỏ guard
     đã quan sát RED đúng assertion `B_composition_no_double` (double-insert
     `…sáchsách`, exit 1) ở cả implementer lẫn reviewer độc lập.
   - **Harness QA versioned `tools/qa/web_ime/`** (`.gdignore` — pck game grep
     `web_ime` = 0 hit): repro project Godot cùng options export với game, server
     COOP/COEP, driver Playwright hai chế độ `--expect stock` (đỏ: 1/7, xác nhận bug
     hiện diện) / `--expect shim` (xanh: 7/7 + focus), `check_embedded.py`,
     `--boot-check` (game boot 0 pageerror). Driver re-query `div.ime` mỗi dispatch —
     bài học: Godot rebuild div sau `text_submitted`, reference cũ hoá stale (một
     FAIL giả trong bản nháp v4 do chính hiệu ứng này).
   - **Review ACCEPT** (codex `oc/mimo-v2.6-flash-free` qua 9Router, effort high —
     delivery đầu của cặp pin mới implement=agy / review=codex): reviewer tái hiện độc
     lập R1–R6, mọi gate pass (`QA PROBE PASS`, boot headless 0 lỗi). Findings:
     Minor — synthetic Enter nhắm `ui_accept` toàn cục; Out of scope — noise
     `ERROR: 22 resources still in use` lúc exporter teardown (exit vẫn 0).
   - **Giới hạn instrument (ghi ở cả hai báo cáo):** headless Chromium không đo được
     GBoard candidate-bar / iOS autofill trên thiết bị thật — verify thủ công sau
     deploy bởi chủ dự án là bước BẮT BUỘC (xem §7 mục 7).
   - **Đã merge (PR #12, `c4edfbf`, 2026-09-23) + deploy web cùng lượt:** export từ
     main đã merge, `check_embedded.py` PASS; `index.pck` **2.238.776 bytes** sha256
     khớp bản deploy buổi sáng (mọi thay đổi của delivery nằm trong
     `index.html`/head_include nên pck không đổi); live `index.html` khớp
     byte-for-byte với local (sha256 `44c7882f…`, chứa `__godotImeShim`),
     Last-Modified 07:58 GMT. **Còn nợ: verify GBoard thiết bị thật (§7 mục 7).**

17. **Bridge IME v3.1–v3.2 — sửa double-delete và nuốt xoá (dely/ime-shim-v3):**
   - **Hai triệu chứng mới báo trên thiết bị (Android + GBoard) sau PR #12:** Telex
     mất ký tự trước (`aa` → `aâ`), và mọi từ viết cách nhau bằng dấu cách đều bị
     tự động viết hoa. Cả hai đều do bàn phím ảo và `div.ime` tranh nhau quyền sở
     hữu vùng text.
   - **Host attributes:** shim áp `autocapitalize="none"`, `autocorrect="off"`,
     `spellcheck="false"`, `autocomplete="off"` lên `div.ime` (qua MutationObserver,
     `focusin`, `touchstart`) — chặn auto-cap theo ngữ cảnh câu.
   - **Stateless host:** bỏ shadow mirror (drift khi Godot tự clear hoặc submit),
     `div.ime` luôn được làm rỗng sau mỗi thao tác đã bridge.
   - **Ba thiết kế bị review bác, cùng một nguyên nhân cấu trúc:** cờ reset bằng
     `setTimeout(0)` (timer, không phải sự kiện) → cờ event-scoped bị stale → cờ +
     reset từ `focusin`. Nguyên nhân gốc: *"input delete không có `beforeinput` thì
     phải bridge"* và *"input delete sau một `beforeinput` đã bridge thì phải bỏ"*
     không thể cùng đúng nếu không có biến nhớ lịch sử gesture — mà mọi biến như
     vậy đều drift.
   - **Bài học instrument:** hai row probe đầu tiên mô phỏng bằng `dispatchEvent`
     tổng hợp một chuỗi browser thật **không bao giờ phát ra** (một `input` delete
     sau `beforeinput` đã `preventDefault`). Phải dùng CDP `Input.dispatchKeyEvent`
     (phím thật) mới xác lập được tiền đề — xem `finding-in-this-repo-the-dangerous-
     defect-is-a-probe-that-cannot-fail`, đây là ví dụ thứ sáu.
   - **v3.2 — browser-faithful, không còn biến trạng thái nào:** `beforeinput`
     delete **luôn** `preventDefault()` + synthetic key + clear host (rỗng hay đầy);
     `input` delete **luôn** synthetic key + clear host. Sau `preventDefault()` trình
     duyệt không phát `input` cho gesture đó, nên mọi `input` delete quan sát được
     là gesture độc lập. `composing`/`syntheticComposition` giữ nguyên (không phải
     state của delete).
   - **A0 (tiền đề) chứng minh trên browser thật:** `WITH_SHIM_SEQUENCE=[beforeinput]`
     `defaultPrevented=True`, không có `input`; `WITHOUT_SHIM_SEQUENCE=[beforeinput,input]`.
     Reviewer tái hiện độc lập bằng CDP.
   - **Probe hồi quy:** `tools/qa/web_ime/probe_late_delete.py` viết lại theo chuỗi
     browser-faithful; candidate `5/5` xanh, baseline `9b30e5e` `1/5` (A2–A5 đỏ),
     mutation-test từng row đỏ đúng kỳ vọng. Driver 13/13 (shim) và 1/13 (stock),
     embedding, `--boot-check`, `run_headless.ps1` đều exit 0.
   - **Review ACCEPT** (codex `oc/mimo-v2.6-flash-free`, effort high): không Blocking,
     không Important. Một Minor: host orphan nhân tạo bị xoá khi engine rỗng — dưới
     hợp đồng stateless host không có đường insert/composition nào tạo ra trạng thái
     đó. Out of scope: GBoard candidate-bar và auto-cap trên thiết bị thật.

18. **Bridge IME v4–v8 + counter replan — Telex giữ ký tự trước (dely/ime-telemetry):**
   - **Phần auto-cap đã merge và deploy** (PR #13, `26fc814`): bốn host attribute ở
     mục 17 chặn được việc tự động viết hoa theo ngữ cảnh câu. Nửa còn lại của lỗi —
     Telex mất ký tự trước — là phần ghi ở đây.
   - **Chẩn đoán quyết định (`?imeshim=0`, contenteditable trần):** GBoard vốn đã làm
     đúng. Với host trần nó phát `beforeinput insertText d=a` → `deleteContentBackward
     tr=0:1` → `input insertText data=â`. `getTargetRanges()` là chính cơ chế GBoard
     dùng cho thay thế Telex, và nó chỉ có giá trị khi `div.ime` còn giữ *đủ ngữ cảnh
     từ*. Vòng lặp tự bridge của shim đã làm rỗng `div.ime`, nên GBoard không còn gì
     để thay và `tr` suy ra về `0:0`. Lỗi nằm ở shim, không ở GBoard.
   - **Bốn thế kế bridge-delete liên tiếp bị bác, cùng một lỗi:** mỗi cái *đoán* trạng
     thái thay vì *đọc* nó. v5 bridge ở cả hai pha → hai Backspace, mất ký tự trước
     (`xaa` → `â`). v6 dùng cờ boolean → rò sang gesture sau, rồi reset quá tay sinh
     bản trùng. v7 so host với `hostAfterBridge` → host không đổi thì so sánh vô
     nghĩa. v8 chỉ bridge ở `beforeinput`, không bao giờ bridge `input` delete.
   - **Tiền đề của v8 là quan sát từ thiết bị, không phải từ probe:** mọi log GBoard
     thật đều cho thấy mỗi `input` delete đi kèm `beforeinput` delete ngay trước.
     "Standalone input delete" mà suite yêu cầu là cấu trúc tổng hợp. Đổi lại được
     chấp nhận một cách tường minh: nếu có `input`-only delete thật thì mất keystroke
     đó, thà bỏ một ký tự khác.
   - **Counter là dụng cụ falsify tiền đề đó, và nó bị tìm ra thiếu hai lần** vì sống
     *bên trong* các handler đang bridge — nên nó thừa hưởng mọi guard của chúng, mỗi
     guard thêm vào logic bridge âm thầm trừ khỏi counter. Vá lại counter chỉ chuyển
     lỗ hổng đi đâu đó khác. Cách sửa được duyệt là **tách quan sát khỏi can thiệp**:
     hai listener capture-phase khai báo *trước* handler bridge, không mang guard nào
     (không `composing`, không `isImeTarget`, không `noShim`, không whitelist loại).
   - **Review chặn vì chính observer vi phạm hợp đồng của nó:** nó gọi `logEvent` +
     `updateOverlay`, tức ghi `overlay.textContent` — "không được sửa DOM" trong khi
     đo chính thứ nó sắp đo. Thêm nữa, listener capture trên `window` gọi
     `stopPropagation()` chặn event trước khi tới `document`. Sửa: chuyển observer
     lên `window` capture, bỏ hết side effect ra khỏi nó, chuyển vẽ overlay sang
     ticker 100 ms. Bằng chứng trước/sau: `mutationCount 3 → 0`, `delta 0 → 1`.
   - **Bài học instrument (lần thứ ba trong chuỗi này):** một row có thể xanh trên cả
     một mutant đã xóa hẳn tín hiệu. Row `M1` đo mutation *đồng bộ* nên vẫn xanh khi
     ticker bị xoá hoặc hỏng; phải đọc trực tiếp overlay mới chứng minh được tín hiệu
     còn sống cho người đọc trên điện thoại (99.5 ms, log cap 41 dòng).
   - **Kết quả cuối:** probe 28/28 exit 0 (baseline 27/28 exit 1, `M2` đỏ), stock red
     1/13, shim 13/13 + G1–G4, embedding 3/3 byte-accurate, `--boot-check` exit 0,
     `run_headless.ps1` `QA PROBE PASS`. Review re-review **ACCEPT** (codex
     `oc/mimo-v2.6-flash-free`, effort high), không Blocking, không Important, một Minor
     về độ nhạy của `M1`. Ứng viên `a121a30`.
   - **Đã merge và deploy (PR #14 → `0a53dfd`, 2026-09-26):** boot gate 16 bài /
     410 bài tập / 9 input actions / 0 lỗi; export exit 0; shim embed byte-accurate
     và Google Sign-In nguyên vẹn; `check_embedded.py` trên `index.html` tải từ
     production PASS; `index.pck` live 2240056 byte — khớp chính xác bản local, và
     `/`, `index.js`, `index.wasm` đều 200.
   - **✅ Xác nhận trên thiết bị (chủ dự án, 2026-09-26, sau deploy):** thử trên
     điện thoại và **không thấy lỗi nào** — Telex giữ được ký tự trước, backspace xoá
     đúng một ký tự, không còn tự viết hoa theo từ. Cả hai triệu chứng đã báo đều
     hết. Chuỗi v4–v8 đóng được ở đây.
   - **Còn lại, chỉ thiết bị thật mới trả lời được:** tiền đề của v8. Bốn mục hành
     vi đã được xác nhận, nhưng người dùng **chưa báo đã đọc counter** trên overlay
     `?imelog=1`. Nên ghi đúng mức: hành vi đúng, tiền đề thì *chưa* được kiểm
     chứng — không phải đã xác nhận. Nếu sau này gặp lỗi backspace nuốt, mở
     `?imelog=1` và đọc dòng `[independent-del: N types=…]`: `N > 0` nghĩa là có
     `input` delete không kèm `beforeinput` và keystroke đó **đang bị bỏ rơi** — lúc
     đó phải đổi thiết kế bridge chứ **không** sửa counter, vì counter đã được chứng
     minh đúng. Không có instrument nào trong repo thay được manual check này.
19. **UI scale đọc được trên điện thoại (ADR 0005, nhánh `dely/mobile-ui-scale`):**
   chữ và vùng chạm scale theo bề rộng CSS, desktop giữ nguyên.
   - **Phán của chủ dự án, giữ nguyên trong code:** `CAP = 3.6` không đổi. Vì
     `css_per_logic = factor × css_w / 1280`, ngưỡng 44 CSS px chỉ đạt được khi
     `css_w ≥ 327` (ở `css_w = 320` đo được **43.2**, thấp hơn 1.8%) và chữ ~18 CSS px
     chỉ đạt khi `css_w ≥ 400` (ở `css_w = 320` là **14.4**, vẫn gấp 2.8× baseline
     5.1). ADR 0005 mục 3 và Consequences phát biểu đúng ba số này thay vì một
     ngưỡng tròn.
   - **Chín màn dùng margin responsive** từ một helper
     (`DesignTokens.get_responsive_horizontal_margin`, 58 px ở 1280, 18 px ở 366).
     Assertion `margin_responsive_ok` đo **node `MarginContainer` thật** trên từng
     scene ở cả hai viewport và so **bằng** với helper — không dùng ngưỡng `≤20 / ≥50`.
     `MainMenu` là màn thứ chín, thêm ở task 8.
   - **Bẫy `MarginContainer`:** nó ghi đè `offset_left` của con mỗi lần layout, nên
     bù scrollbar phải nằm ở `margin_left`, không phải `offset_left`. Nhánh bù đó
     đo được `v_bar_w=0` ở cả 18 tổ hợp màn × viewport chuẩn; reviewer dựng thêm
     viewport tổng hợp 366×300 để chứng minh nó chạy đúng khi `v_bar_w = 8`.
   - **Bài học detector (xem §8):** lượt implementer đầu của task 8 đảo thứ tự
     detector `_qa_detect_child_size_expand` theo yêu cầu "hình học trước, cờ hiệu
     fallback" nhưng **xoá hẳn** vòng lặp kiểm con thay vì hạ xuống làm fallback →
     false-green. Cùng một mutant chạy trên detector cũ đỏ, trên detector mới xanh.
     Khắc phục ở `0d4c743`. **Bài học chung: yêu cầu "đảo thứ tự" phải kèm ràng buộc
     "không xoá" — nếu không, cách rẻ nhất để làm xanh là xoá điều kiện.**
   - **`desk_diff` / `mobile_diff` đo trục y — đã đo lại 2026-09-29, KHÔNG phải
     lỗi, đừng nới.** Reviewer task 8 và Control đều tưởng ngưỡng 2 px trục y quá
     nhạy, vì `Control` rỗng chỉ `SIZE_EXPAND` ngang thêm vào `VBoxContainer` sẽ dịch
     cụm nội dung **8 px** theo chiều dọc (`separation` 16 px, `ALIGNMENT_CENTER`
     chia đôi) và assertion đỏ. Đo thật trên cả 8 màn × 2 viewport: **không màn nào
     tràn** (`content_h` lớn nhất là FormChoice 579 px trong 785 px ở mobile, còn
     206 px dự phòng), và mọi `diff.y` chỉ dao động **−0.5 … 0.0 px** — biên thật
     cách ngưỡng 2 px **bốn lần**. Kết luận: thêm một hàng con **là** thay đổi bố cục
     dọc, và dịch 8 px là trung thực. Assertion đang bắt đúng thứ cần bắt. **Khi
     thêm UI vào một màn và thấy `desk_diff` đỏ, đó là tín hiệu thật — sửa bố cục,
     đừng nới ngưỡng.** Nhánh "nội dung tràn thì coi như đạt" đã có sẵn và đúng ở
     profile `366×300` (`low_vp_diff`), nên **không** thêm nhánh vào block 1280/366 —
     đó sẽ là code chết, vì tràn không thể xảy ra ở hai viewport đó.
   - **Giới hạn còn thật (chỉ thiết bị thật mới trả lời được):** chưa có profile
     `WebKit`/`iOS Safari`; chưa kiểm trên điện thoại thật; harness headless không
     render được ảnh, nên số geometry đo được (MainMenu hẹp lại 116 logic px ở 1280,
     31 px ở 366) **không** thay cho cảm giác đọc. Đây là phần còn nợ của chủ dự án.
   - **Đã merge và deploy (PR #15 → `6b6db87`, 2026-09-29):** boot headless 0 lỗi;
     export web exit 0; `check_embedded.py` PASS — shim IME embed nguyên vẹn;
     `index.pck` live **2269468** byte, khớp chính xác bản local; `/`, `index.js`,
     `index.wasm` đều 200. Review integration **ACCEPT** (codex
     `oc/mimo-v2.6-flash-free`, effort high), không Blocking, không Important.
   - **Bẫy Vercel mới (2026-09-29):** `vercel deploy --prod` trả `Not authorized` dù
     `vercel whoami` ra `tranhungson-ai` và project đã link. Nguyên nhân là
     `build/web/.env.local` còn `VERCEL_OIDC_TOKEN` **cũ từ 2026-09-15** — CLI ưu
     tiên token đó hơn phiên đăng nhập. Sửa: `env -u VERCEL_OIDC_TOKEN vercel deploy
     --prod`. Cần làm lại lần thứ hai dạng `vercel deploy --prod` (không `--yes`) để
     promote. **Đã xử lý 2026-09-29:** xoá dòng `VERCEL_OIDC_TOKEN`, giữ lại dòng
     `# Created by Vercel CLI`. `vercel ls` chạy sạch sau đó, không cần `env -u`. File
     nằm trong `build/` (đã gitignore) nên thay đổi này chỉ là local.
20. **World scale unification + yard trees (2026-10-06, PR #16):**
    - Tất cả công trình có mái (hut, shrine, library, market, hall, gate, grove)
      giờ đọc `size_hint` và dựng trong hộp `240×190`. Trước đây năm cái hard-
      code pixel và vẽ giữa 36×32 và 120×190 — đó là nguyên nhân "cái to cái bé".
    - 20 cây yard, đủ 4 dạng `TREE_FORMS`, clearance ≥ 40px với NPC/structure,
      đếm trong assertion `yard_trees_ok` và `yard_trees_clearance_ok`.
    - Phát hiện quan trọng từ review: assertion cũ `hut_size_ok` chỉ đọc biến
      `size_hint`, không đo rect vẽ thật, nên không phát hiện được vẽ sai.
      Replaced bằng hai assertion mới: `scenery_sizes_ok` (kiểm biến) và
      `scenery_rects_ok` (kiểm rect vẽ khớp 240×190 ±2 và position trong khung).
    - Merge commit `b60ea4f`. Boot headless sạch, `check_embedded.py` PASS.
      `index.pck` live 2277564 byte, khớp local. Review integration ACCEPT
      (codex `oc/mimo-v2.6-flash-free`, effort high).
21. **Cây lớn gấp đôi NPC (2026-10-06, PR #17):**
    - Cây năm ở `s = 1.0` (`place_art.gd:165,185`) nên timber ~51px, palm ~60px,
      bamboo ~42px, shrub ~26px — tất cả nhỏ hơn người ~80px. Tăng `s = 3.1`:
      timber ~160px, palm ~186px, bamboo ~130px, shrub ~81px.
    - Phát hiện qua review: assertion `tree_height_ok` đầu tiên có
      `if yt.kind == "shrub": continue`, nên khi xoá skip đó thì probe đỏ ngay —
      shrub ~73px không qua ngưỡng 100px. Skip che lỗ hổng. Khắc phục ở
      `5072832`: assertion dùng `min_height := 60.0 if yt.kind == "shrub" else
      100.0`, shrub vẫn được đo ở chuẩn riêng.
    - `min_yard_tree_clearance` tăng từ 40.6px lên 61.3px sau khi dời 7 tọa độ
      yard tree. Merge commit `acdbe6a`. Boot sạch, `index.pck` live 2277836 byte.
22. **Collision nhà cửa (2026-10-06, PR #18):**
    - Trước đây shrine, table, library, market, gate dùng `Area2D` với vòng kích
      hoạt 26px — người chơi đi xuyên qua được. Hai hut và grove dùng
      `StaticBody2D` nhưng với `RectangleShape2D` đặc nên cửa cũng bị bịt.
    - Sửa: mọi công trình trừ grove giờ có `StaticBody2D` tạo thành từ các
      `RectangleShape2D` đoạn tường, chừa khe cửa 80px ở mặt dưới (gate chừa khe
      80px theo trục ngang). Grove giữ đặc, không có cửa.
    - Assertion mới `scenery_collision_ok`: tổng chiều rộng shape con bằng
      `size_hint.x`, và hit-test tại giữa mặt dưới phải **trống** (cửa mở thật).
    - Merge commit `6c4fd9f`. Boot sạch, `index.pck` live 2281068 byte.
    - Đổi LLM chấm câu trả lời: `GRADE_LLM_API_BASE` trỏ `https://9router.
      tranhungson.id.vn/v1`, `GRADE_LLM_MODEL=cline-free5`. Hai tier cũ (OpenRouter,
      Qwen fallback) bị tắt bằng cách làm rỗng key/model. Cloud Run revision
      `pali-api-00014-wq4`.
23. **Nút trạng thái LLM ở Menu chính (2026-10-07, PR #19):**
    - `MainMenu` có thêm nút "Trạng thái LLM". Bấm vào → `GET /llm-status` →
      hiện `LLM hoạt động · cline-free5 · <ms> ms` hoặc `LLM lỗi · <reason>` trong
      dòng Status. Handler có hai bọc: `http.timeout = 15.0` và `AbortSignal.timeout(10_000)`
      phía server.
    - Route `/llm-status` không cần auth, gọi thử model với `max_tokens: 16`, đo
      độ trễ, và **không bao giờ** trả API key (kiểm bằng `String(e)` trên lỗi
      fetch chỉ ra `TypeError: fetch failed`, không chứa header).
    - Reviewer yêu cầu hai sửa: timeout cho `fetch` (đã thêm `AbortSignal`), và
      assertion tự động không đo được hành vi handler (đã mở rộng: đọc source qua
      `FileAccess.get_file_as_string`, kiểm endpoint, `CloudSync.api_base()`,
      `Status.text`, và cả hai nhánh chuỗi).
    - Assersion `menu_llm_status_ok`: node tồn tại + text + signal + kiểm tĩnh
      handler + `cloud_sync.gd` có `api_base()`. Mutation D/E/A/B đều đỏ.
    - Pin reviewer đổi sang `cline-free5` trong cùng delivery vì 9router 429 cho
      `oc/mimo-v2.6-flash-free`. AGENTS.md ghi rõ.
    - Merge commit `a6adf36`. Boot sạch, `index.pck` live 2283932 byte. Cloud Run
      revision đang phục vụ 100% traffic, `/llm-status` phản hồi
      `{ok:true, model:"cline-free5", ms:2394}`.
24. **YSort cho nhà cửa (2026-10-07, PR #20):**
    - Bug: hut, shrine, table, library, market, gate được vẽ **sau** player trong
      thứ tự `add_child`, nên artwork của landmarks luôn che mất người chơi. Godot
      vẽ node con thứ tự thêm vào, sau đè lên trước.
    - Sửa: thêm node `YSort` (set `y_sort_enabled = true`) vào World, đưa player,
      mọi `PlaceArt` của landmark, NPC và cây vào YSort. `PlaceArt` giờ là
      sibling của body collision — body giữ `CollisionShape2D` để chặn, art vẽ
      riêng ở đúng `art.position = centre`.
    - Assertion mới `ysort_covers_landmarks_and_player`: mọi con có meta "art"
      phải thuộc YSort, và YSort có cả player lẫn landing art. Mutation A/B/C
      (đưa art ra khỏi YSort, đưa player ra khỏi YSort, bỏ hẳn node YSort) đều
      đỏ.
    - Merge commit `2bb11a8`. Boot sạch, `index.pck` live 2286688 byte.

## 4. Cấu trúc repo quan trọng

```
scenes/            Boot.tscn (main), ui/MainMenu.tscn + Journal, world/World,
                   drills/DrillHost + 4 drill cũ + WordOrder + FormChoice, tests/QaProbe
scripts/autoload/  ContentDB (MIN_LESSON 0, MAX 20), SaveSystem (schema v2,
                   user://save_v1.json), GameState (punna/srs/pending_kind_filter/return_to_menu),
                   TouchControls (d-pad 8 hướng/pulse interact/menu btn/touch_ui),
                   CloudSync (local-first, API base web = Cloud Run URL)
scripts/ui/        main_menu.gd, menu_art.gd, journal.gd, design_tokens.gd
scripts/world/     player.gd (80 px, cam zoom 1.3), place_art.gd (figures, stupa, huts, 4 tree forms, tint),
                   world.gd (2600x1500 yard, 36-tree forest, 16 NPC bài học (bài 0–15) + 3 NPC trạm
                   = 19 NPC; với 6 công trình là 25 điểm tương tác)
scripts/drills/    drill_host.gd (pending_kind_filter), word_order_drill.gd, form_choice_drill.gd,
                   memory_drill.gd, vocab_drill.gd, table_drill.gd
scripts/systems/   grading.gd (local + LLM payload/merge, short kinds), punna.gd, exercise_gen.gd (cloze, word_order, form_choice)
backend/           Express TS: /health, /auth/verify, /auth/code, /save, /leaderboard, /grade
data/lessons/      lesson_NN.json READY (game chỉ đọc sẵn .json; .draft bị bỏ qua)
data/raw_vi/       pages.jsonl — toàn sách FINAL decoded (771 trang)
tools/pali_extract/  extract.py (bản Anh), decode_vi.py, build_lessons_vi.py,
                     validate_content.py, SCHEMA.md
tools/qa/          run_headless.ps1 (QA gate) + web_ime/ (harness bridge IME mobile:
                     repro project, server COOP/COEP, driver Playwright --expect
                     stock|shim, ime_shim.js = nguồn shim duy nhất, .gdignore)
design/            menu_mock.html (bản nháp giao diện đã duyệt)
deploy/README.md   checklist human-gated từng bước
```

## 5. Quy tắc BẮT BUỘC (gotchas cấm quên)

1. **Patch GDScript bằng python phải binary-mode** (`"rb"`/`"wb"`) — CR lẻ làm
   script **chết muộn** (màn mầu khi vào bài học; boot không bắt được vì drill
   nạp muộn). Bắt lỗi bằng `--write-movie` chạy thẳng scene.
2. `hera script validate` / `--check-only --script` **mù autoload** — gate thật =
   boot headless (`--quit-after 40`) + chạy scene trực tiếp.
3. Export web: cần editor **đóng**; thư mục đích tồn tại sẵn; đối số là ĐƯỜNG DẪN
   FILE (`build/web/index.html`); `exclude_filter` đã loại `backend/*`,
   `build/*`…; `build/.gdignore` chống import churn; **copy `vercel.json` vào
   `build/web/` trước mỗi deploy**; sau export: `cd build/web && vercel deploy
   --prod --yes`.
4. Deploy backend: `gcloud run deploy pali-api --source backend --region
   asia-southeast1 --project pali-made-easy --set-env-vars "…"` (envs: CORS_ORIGIN,
   GOOGLE_CLIENT_ID/SECRET/REDIRECT_URI, GRADE_LLM_MODEL/API_KEY, GRADE_LLM_FALLBACK_*).
   Key Qwen lấy `QWEN_API_KEY` từ `D:/Project/notebooklm-debate/.env`; key OpenCode
   GO từ `C:/Users/VAN_BEAN/.zcode/v2/config.json` (provider "OpenCode GO").
   **Key không bao giờ commit vào repo.**
5. Hera: `hera game` cần `--pid <pid>` khi game đã đổi scene khỏi scene gốc;
   save scene NGAY sau mỗi batch mutation (editor từng crash mất thay đổi);
   không bao giờ tự mở editor.
6. agy fast lane (`/plan-to-agy`): pin `--model gemini-3.8-flash-high`; `--yolo`
   cho task chạy build/test; `--timeout` dùng Go duration (`45m`); timeout cut →
   resume `--conversation <id>`; envelope có thể `status:ERROR` dù
   `structured_output.outcome:DONE` — **phán quyết theo structured_output**, rồi
   verify độc lập gates.
7. **Thói quen: commit + push sau MỌI đợt thay đổi** (yêu cầu của chủ dự án).
8. **MỤC 5 KHÔNG tự triển khai**: mở rộng thành phố/địa điểm mới + bài 11–36 cần
   trình thiết kế (thành phố nào theo kinh điển — ví dụ Rājagaha/Vesālī, địa
   điểm, điều kiện unlock, gắn cụm bài nào) và **chờ chủ dự án duyệt**.
9. **Giới hạn `ContentDB.MAX_LESSON` = 20 (chưa sửa):** `data/lessons_vi/` có draft đến bài 36 và roadmap làm đến 36. Khi promote bài 21+ vào `data/lessons/`, `validate_shape` sẽ từ chối (`number out of range`) do hằng số `MAX_LESSON = 20`. Cần điều chỉnh `MAX_LESSON` khi mở rộng vượt bài 20.
10. **File `.uid` của Godot phải commit cùng script mới.** Repo đang track 75 file
    `.uid`; `scripts/ui/design_tokens.gd.uid` từng bị bỏ sót khỏi nhánh
    design-system-v2 và chỉ được thêm sau (`0ab6d29`). Thấy `.uid` untracked trong
    `git status` là thiếu sót cần bù, không phải rác.

## 6. Lệnh thường dùng

```bash
# boot kiểm chứng (0 lỗi = gate)
"D:/Project/tools/godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Project/Godot-Game" --quit-after 40
# chấm nội dung
python tools/pali_extract/validate_content.py --lessons 0 1 2 3 4 5
# deploy web (editor PHẢI đóng — kiểm bằng: tasklist | grep -i godot)
... --export-release "Web" "D:/Project/Godot-Game/build/web/index.html"
cp vercel.json build/web/vercel.json && cd build/web && vercel deploy --prod --yes
# kiểm chứng bản live khớp bản local: curl -sI .../index.pck | grep -i content-length
# deploy backend
gcloud run deploy pali-api --source backend --region asia-southeast1 --project pali-made-easy --update-env-vars "^@^GRADE_LLM_OR_MODELS=model-a:free,model-b:free"   # xem cảnh báo bên dưới
```

**Cảnh báo về `--set-env-vars`/`--update-env-vars`:** gcloud tách danh sách bằng
dấu phẩy, mà `GRADE_LLM_OR_MODELS` **có dấu phẩy trong giá trị** — truyền kiểu
đó sẽ âm thầm tách thành hai biến rác và tầng OpenRouter không chạy.

**Cách đúng (đã dùng ở PR #9, không cần file tạm chứa secret):** đặt delimiter
tuỳ chỉnh bằng tiền tố `^X^` — gcloud dùng `X` thay dấu phẩy để ngăn cách **các
biến**, nên dấu phẩy **trong giá trị** được giữ nguyên:

```bash
gcloud run deploy pali-api --source backend --region asia-southeast1 \
  --project pali-made-easy \
  --update-env-vars "^@^GRADE_LLM_OR_MODELS=nex-agi/nex-n2.5-pro:free,inclusionai/ling-3.0-flash-sante:free"
```

`--update-env-vars` chỉ đụng đúng biến được nêu, giữ nguyên các biến còn lại —
khác `--set-env-vars`/`--env-vars-file` là **thay toàn bộ** env. Sau deploy luôn
verify lại: `gcloud run services describe ... --format=json` rồi đếm số env var
và kiểm tra không có biến rác (13 biến là đúng hiện nay).

Chỉ dùng `--env-vars-file <yaml>` khi thật sự cần thay cả loạt; khi đó phải liệt
kê **đủ mọi biến** và **xoá file ngay sau khi deploy** vì nó chứa secret.

## 7. Việc kế tiếp (priority order)

1. **Mục 5 (CHỜ DUYỆT)** — thiết kế mở rộng world: thành phố mới (đề xuất
   Rājagaha — gắn bài 11–20 phụ âm/cách; Vesālī — 21–30 đại từ/thì), địa điểm
   học, điều kiện unlock theo bài hoàn thành, placement trong `world.gd`/
   `place_art.gd` procedural; trình duyệt → dispatch agy curation 5 bài/lần theo
   `AGY_PLAN_CURATE_06_10.md` làm template.
2. Curation tiếp tục các cụm 5 bài (16–20, 21–25, … 36) cùng quy trình — 11–15 đã
   xong ở ADR 0003. Nhớ đính chính bảng trang khi đo cụm mới: sách in trang EN trước
   trang VN.
3. Sửa các bất nhất ngoài phạm vi đã ghi nhận: bổ sung nhánh chấm cho `vocab_recall`
   hoặc dọn khỏi `LLM_KINDS`, dọn dead `return` ở `drill_host.gd:243-244`, và bổ sung
   `_prompt_for` cho `conjugate`/`decline`/`identify_case`.
   Kèm ba việc nhỏ mà review của ADR 0002 để lại: ~~`form_choice_count == 224`~~ (đã
   sửa ở ADR 0003), ba khuôn mặt còn
   yếu (mặt người chơi trùng nhánh fallback `_:`, mặt Bhikkhu nhoè thành hình chữ Y,
   mặt Acariya đọc thành "có râu mép"), và `qa_art()` còn để lại một `World` sống qua
   `queue_free()` — review đo không thấy tác động nên cố ý giữ nguyên.
4. **Nợ của PR #7, sửa khi chạm tới file (review xếp non-blocking):** đảo hai dòng
   trong `_on_continue()` (`main_menu.gd`) để thông báo lỗi không bị `_refresh()`
   ghi đè, và làm `corrupt_recovery_visible` thật sự đo thứ nó tên; fallback của
   trạm cloze nên chọn bài chưa xong **có** cloze thay vì Bài 1 (Bài 1 sinh 0 cloze
   nên trạm chỉ toast).
5. Backlog nhỏ: desktop sign-in (Google loopback flow) — hiện desktop dùng save
   cục bộ; `HINDSIGHT_API_URL` đã áp cho fix uv-flash (hiệu lực phiên ZCode kế).
6. **Phát hiện từ đợt cảm ứng ADR 0004 (để lại cho cleanup/bank-consistency pass):**
   - **Bốn input actions chết (dead actions):** phát hiện `open_journal`, `pause`, `submit_answer`, `reveal_answer` được đăng ký trong `scripts/systems/input_setup.gd:19-29` nhưng không có nơi nào poll hoặc lắng nghe. Cần dọn dẹp trong đợt cleanup tương lai (theo ADR 0004 Non-goals).
   - **Các nút Back cũ bỏ qua chokepoint `return_to_menu()`:** nút Back tại `scripts/drills/drill_host.gd:138` và `scripts/ui/journal.gd:63` hiện gọi thẳng `change_scene_to_file("res://scenes/ui/MainMenu.tscn")` trần mà không lưu tiến trình trước qua `GameState.return_to_menu()`. Cần chuẩn hoá trong đợt bank-consistency pass tương lai (theo ADR 0004 Deferred).
7. **Verify thiết bị thật cho fix IME (sau khi deploy PR của dely/ime-shim-v3):**
   chủ dự án thử trên Android + GBoard (thiết bị đã báo lỗi): gõ thường, gõ Telex có
   dấu, chọn từ candidate bar, backspace, xoá từ, Enter/"done" phải bấm được
   "Kiểm tra", paste nếu tiện. iOS Safari nếu có thiết bị. Harness headless KHÔNG
   thay được bước này (Limits trong cả handoff implementer lẫn review — xem §3.16).
   **Ba mục PHẢI kiểm riêng, đây là lý do delivery này tồn tại:** `aa` phải ra `â`
   (không mất ký tự trước); backspace/xoá từ phải xoá **đúng một** ký tự mỗi lần
   (không double, không nuốt); và **không tự động viết hoa** từng từ sau dấu cách.
   Nếu device vẫn lỗi: thu thập thiết bị/bàn phím/trieệu chứng trước khi sửa tiếp.
   **Mục thứ tư, chỉ đọc được trên máy:** mở `?imelog=1` và gõ thật, rồi đọc dòng
   `[independent-del: N types=…]` trên overlay. Nếu `N` vẫn 0 thì tiền đề của v8
   giữ được trên GBoard thật; nếu `N > 0` thì có `input` delete không kèm
   `beforeinput` và keystroke đó **đang bị bỏ rơi** — khi đó đổi lại thiết kế bridge,
   đừng sửa counter (xem mục 18).
   **Trạng thái 2026-09-26 (sau deploy PR #14 → `0a53dfd`):** ba mục hành vi đầu đã
   được chủ dự án xác nhận là hết lỗi. **Mục thứ tư vẫn mở** — chưa có ai đọc
   counter trên máy thật, nên hành vi đúng chưa đồng nghĩa tiền đề của v8 đã được
   xác nhận. iOS Safari và candidate-bar vẫn chưa ai thử.

## 8. Liên hệ trạng thái

- Hindsight, ba initiative:
  - `kp-cb4103113cdb492d9c4d8e8d2c4a52b3` — "Pali Made Easy web deployment
    (Vercel + Cloud Run)", verify 2026-09-16.
  - `kp-7008cb9bf906484b947ab16b043cc929` — "Sāvatthī at human proportion, with
    three review stations": delivery của ADR 0002, merge `7259d23` ngày
    2026-09-17.
  - `kp-b8cb7908731143f5a6c1d53a5fc58551` — "Mobile web IME bridge delivery
    (dely/mobile-ime-bridge)", capture 2026-09-23 — fix bàn phím điện thoại
    không hiện ký tự + harness `tools/qa/web_ime/` (xem §3.16). Đã mở rộng
    2026-09-24 cho `dely/ime-shim-v3` (mô hình browser-faithful, không gesture
    state — xem §3.17), rồi 2026-09-26 cho `dely/ime-telemetry` (v4–v8 + counter
    tách khỏi logic bridge — xem §3.18); id giữ nguyên vì Hindsight hợp nhất vào page
    cũ.
- Hindsight document `finding-in-this-repo-the-dangerous-defect-is-a-probe-that-
  cannot-fail` — lớp lỗi nguy hiểm nhất ở repo này không phải code hỏng mà là
  **assertion xanh không thể chuyển đỏ**. Ghi lại năm ví dụ thật (hằng số chết
  `DEFAULT_HUT_SIZE`, `fc_meaning_leak` dùng chung vị từ với generator, `qa_world()`
  pin bài 6, `npc_faces_distinct_ok` mù với hình vẽ, `qa_art()` chép cứng cấu hình)
  và bốn cách chống: mutation-test mọi assertion mới, đừng để ngưỡng sàn thay cho
  ngưỡng trần, ghi thẳng giới hạn vào cột "Cannot be observed" thay vì bịa
  instrument, và render ảnh — bốn lỗi trong delivery này chỉ nhìn mới thấy.
- Auto-memory Claude Code:
  `C:\Users\VAN_BEAN\.claude\projects\D--Project-Godot-Game\memory\` (index `MEMORY.md`).
  File `pali-made-easy-web-deployment.md` mà bản nhật ký trước nhắc **không còn tồn
  tại** ở bất kỳ đâu — trạng thái deploy nay nằm ở §2 và §6 của file này.
- Mọi quyết định mới → cập nhật cả hai + commit file này.
