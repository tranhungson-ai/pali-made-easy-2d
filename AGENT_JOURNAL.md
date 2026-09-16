# AGENT JOURNAL — Pali Made Easy (bàn giao cho AI agent kế tiếp)

> Cập nhật: 2026-09-16 (HEAD `0ab6d29`). Đọc file này trước khi làm bất kỳ việc gì —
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
   `data/lessons_vi/PROGRAM.md`. **READY 11 bài (0–10)**:
   - Bài 0 GIỚI THIỆU (mẫu tự/phát âm, PDF 45–49, luôn mở)
   - Bài 1–5: nâng nguồn FINAL (`source.kind: "vi_final"`, text_vi nguyên văn sách)
   - Bài 6–10: curated bởi agy worker, đáp án **key_status "book"** nguyên văn từ
     phần Bài Giải (PDF 485–494)
   - Validator: `python tools/pali_extract/validate_content.py --lessons 0 … 10`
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
   giữ chấm cục bộ. Key chỉ nằm trong Cloud Run env, KHÔNG trong repo/web.
6. **Sửa lỗi chấm điểm key_status "book" & QA gate (commit `a76b814`):**
   - `scripts/systems/grading.gd:135` trước đó từ chối mọi bài tập `key_status: "book"` với `no_key` (`content_db.gd` hỗ trợ `"book"` từ commit `6435e8b` và `drill_host.gd` hỗ trợ từ commit `077773c` nhưng bỏ sót `grading.gd`). Toàn bộ bài 6–10 (118 bài tập) bị ảnh hưởng: trả lời đúng bị báo sai với đáp án rỗng, và do `drill_host.gd:234` chỉ chuyển LLM khi verdict là `wrong` nên `no_key` không bao giờ kích hoạt fallback. Đã sửa: `grading.gd` chấp nhận `"book"` cùng với `"authored"`.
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

## 4. Cấu trúc repo quan trọng

```
scenes/            Boot.tscn (main), ui/MainMenu.tscn + Journal, world/World,
                   drills/DrillHost + 4 drill, tests/QaProbe
scripts/autoload/  ContentDB (MIN_LESSON 0, MAX 20), SaveSystem (schema v2,
                   user://save_v1.json), GameState (punna/srs/Esc), CloudSync
                   (local-first, API base web = Cloud Run URL)
scripts/ui/        main_menu.gd, menu_art.gd, journal.gd, design_tokens.gd
scripts/systems/   grading.gd (local + LLM payload/merge), punna.gd, exercise_gen.gd
backend/           Express TS: /health, /auth/verify, /auth/code, /save, /leaderboard, /grade
data/lessons/      lesson_NN.json READY (game chỉ đọc sẵn .json; .draft bị bỏ qua)
data/raw_vi/       pages.jsonl — toàn sách FINAL decoded (771 trang)
tools/pali_extract/  extract.py (bản Anh), decode_vi.py, build_lessons_vi.py,
                     validate_content.py, SCHEMA.md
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
# deploy web (editor đóng)
... --export-release "Web" "D:/Project/Godot-Game/build/web/index.html"
cp vercel.json build/web/vercel.json && cd build/web && vercel deploy --prod --yes
# deploy backend
gcloud run deploy pali-api --source backend --region asia-southeast1 --project pali-made-easy --set-env-vars "..."
```

## 7. Việc kế tiếp (priority order)

1. **Mục 5 (CHỜ DUYỆT)** — thiết kế mở rộng world: thành phố mới (đề xuất
   Rājagaha — gắn bài 11–20 phụ âm/cách; Vesālī — 21–30 đại từ/thì), địa điểm
   học, điều kiện unlock theo bài hoàn thành, placement trong `world.gd`/
   `place_art.gd` procedural; trình duyệt → dispatch agy curation 5 bài/lần theo
   `AGY_PLAN_CURATE_06_10.md` làm template.
2. Curation tiếp tục các cụm 5 bài (11–15, 16–20, 21–25, … 36) cùng quy trình.
3. Backlog nhỏ: desktop sign-in (Google loopback flow) — hiện desktop dùng save
   cục bộ; `HINDSIGHT_API_URL` đã áp cho fix uv-flash (hiệu lực phiên ZCode kế).

## 8. Liên hệ trạng thái

- Hindsight: initiative `kp-cb4103113cdb492d9c4d8e8d2c4a52b3` — "Pali Made Easy web
  deployment (Vercel + Cloud Run)", còn sống (verify 2026-09-16).
- Auto-memory Claude Code:
  `C:\Users\VAN_BEAN\.claude\projects\D--Project-Godot-Game\memory\` (index `MEMORY.md`).
  File `pali-made-easy-web-deployment.md` mà bản nhật ký trước nhắc **không còn tồn
  tại** ở bất kỳ đâu — trạng thái deploy nay nằm ở §2 và §6 của file này.
- Mọi quyết định mới → cập nhật cả hai + commit file này.
