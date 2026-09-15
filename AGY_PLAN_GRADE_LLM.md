# AGY_PLAN_GRADE_LLM.md — LLM grading (deepseek-v4.1-flash / OpenCode GO) cho câu trả lời tự do

Planner: ZCode 2026-09-15. Đọc trước `SCHEMA.md` không cần — hợp đồng kỹ thuật
này tự chứa. Worker không thấy hội thoại planner.

## Baseline

- Repo git `main` (HEAD = commit cuối của planner; tree sạch trừ file plan này
  — untracked, thuộc planner).
- Stack: backend TS trên Cloud Run (`backend/`, buildpack Node), game Godot
  (client gọi backend qua `cloud_sync._api_base`; web bake sẵn URL).
- Grading hiện tại (`scripts/systems/grading.gd`): match chính xác + gần đúng
  (sai dấu) + nhóm đồng nghĩa đại từ. Drill gọi `grading.gd` đồng bộ.
- OpenCode GO (đã probe THÀNH CÔNG): OpenAI-compatible,
  base `https://opencode.ai/zen/go/v1`, model `deepseek-v4.1-flash` (mô hình
  suy luận — có `reasoning_content`, phải cấp đủ `max_tokens`), key giữ ở
  **backend env** `GRADE_LLM_API_KEY` (planner đặt sau DONE — key KHÔNG nằm
  trong repo/web).

## Goal

Khi chấm cục bộ trả về "wrong" cho các kind dịch/tự luận (translate_pali_to_en,
translate_en_to_pali, answer_in_pali), drill hỏi backend `POST /grade`
(model deepseek-v4.1-flash) — model so câu trả lời với đáp án chuẩn, trả
`{verdict, accuracy, feedback}` — merit thưởng theo `accuracy` (0–1) qua
`punna.compute_reward`. Local grading là đường nhanh; LLM là fallback; lỗi
backend → giữ kết quả cục bộ (không treo drill).

## Allowed scope

- `backend/src/grade.ts` (mới: gọi OpenCode GO, parse JSON chặt),
  `backend/src/routes.ts` (route `POST /grade`, requireAuth),
  `backend/.env.example`
- `scripts/systems/grading.gd` (thêm API bất đồng bộ + đường fallback),
  `scripts/drills/drill_host.gd` (chọn đường: local → LLM → merge verdict),
- `scripts/autoload/game_state.gd` **KHÔNG đụng** trừ 1 dòng: hàm
  `register_drill_result` nhận thêm `accuracy` do LLM trả về (nếu vẫn
  chính xác như cũ thì không cần).

## Forbidden scope

`scenes/**`, `project.godot`, `scripts/systems/punna.gd`, `scripts/autoload/
content_db.gd`, `scripts/autoload/cloud_sync.gd` (chỉ đọc `_api_base` qua
getter sẵn có `CloudSync.api_base()`), `data/**`, `tools/**`, `backend/dist/**`
(được build lại). Không commit. Không chạy Godot/hera/vercel/gcloud/firebase.

## Execution envelope

- Tree sạch trừ file plan (untracked). Chỉ đụng Allowed scope. Không commit.
- Network: test cục bộ bằng `node`/`curl` với key thật ở biến môi trường
  tạm (`GRADE_LLM_API_KEY`) — KHÔNG hardcode key vào bất kỳ file nào.
- `backend` gates chạy qua `npm run build && npx tsc --noEmit` + chạy server
  cục bộ thử endpoint.

## Tasks

### T1 — `backend/src/grade.ts` + route `POST /grade`
- **Behaviour:** request `{prompt: string, expected: string[], given: string}`
  (kích thước ≤ 4 KiB, accepted ≤ 20 phần tử) → gọi OpenCode GO
  `chat/completions` model `deepseek-v4.1-flash`, temperature ≤ 0.3,
  max_tokens ≥ 512 (mô hình suy luận) → trả JSON:
  `{verdict: "correct"|"almost"|"wrong", accuracy: number∈[0,1], feedback: string(tiếng Việt, ≤ 200 ký tự)}`.
- **Direction:** system prompt tiếng Việt: "Bạn là giáo viên Pali cho người
  Việt học Pali. So câu trả lời của học viên với đáp án chuẩn (một câu Pali
  hoặc nghĩa tiếng Việt). Ghi nhận biến thể đại từ (ông ấy/anh ấy/cô ấy/nó,
  tôi/mình) và cách diễn đạt tương đương. Chỉ trả JSON
  {\"verdict\":\"correct|almost|wrong\",\"accuracy\":0-1,\"feedback\":\"...\"}."
  — lấy `verdict`: accuracy ≥ 0.9 → "correct", 0.5–0.9 → "almost", < 0.9…
  (định nghĩa: chép từ rule; clamp + default theo verdict khi model thiếu
  trường). Lỗi upstream/timeout (20s) → HTTP 503 `{fallback: true}` — client
  giữ verdict cục bộ. **`GRADE_LLM_API_KEY` unset → 503 fallback luôn** (giờ
  smoke không cần key). `requireAuth`: chỉ người chơi đã đăng nhập.
- **Files:** như Allowed scope. **Focused verification:** `npm run build &&
  npx tsc --noEmit` exit 0; chạy server với key unset: `POST /grade` → 503
  `{fallback:true}` (không cần key thật để pass gate).

### T2 — Client: đường LLM fallback trong drill
- **Behaviour:** bài dịch/kể đáp án mà local grading trả "wrong" (không phải
  correct/almost) → drill hiện "Đang kiểm tra…", gọi `POST {api}/grade` (async,
  HTTPRequest, timeout client 25s); response correct → đếm đúng +
  `award_punna(compute_reward(accuracy, ...), source)`; almost → phán
  "gần đúng" + điểm theo accuracy; 503/lỗi mạng → giữ kết quả local (thoải
  mái, không chặn chơi). Chỉ chạy khi `CloudSync.is_authenticated()` (còn lại:
  local như cũ, không chờ).
- **Direction:** thêm vào `grading.gd` một hàm tạo payload + một hàm merge
  kết quả (static, thuần); mọi I/O nằm trong `drill_host.gd` (HttpRequest,
  callback). Kết quả LLM KHÔNG ghi đè verdict local khi local đã là
  correct/almost (chỉ đổi khi local là wrong). Feedback hiển thị ở dòng
  status của drill (≤ 200 ký tự).
- **Files:** `scripts/systems/grading.gd`, `scripts/drills/drill_host.gd`.
- **Focused verification:** boot sạch (worker KHÔNG chạy Godot — gate này
  planner chạy sau DONE: `--headless --quit-after 40` 0 lỗi).

## Acceptance

| Requirement | Instrument | Counterexample |
| --- | --- | --- |
| /grade trả đúng shape + clamp | curl smoke (planner) | LLM trả văn xuôi không JSON → 503/shape sai → RED |
| Key không lộ | `grep -r "OPENCODE\|sk-ikzKU" backend/src scripts build/web` → rỗng | key nằm trong client/web → RED |
| T2 không chờ khi chưa đăng nhập / backend chết | planner boot + chơi local không đăng nhập | drill chờ HTTP → RED |
| Không phá grading cũ | validator 0–10 xanh + boot sạch | RED |
| Merit theo accuracy | planner smoke: /grade "anh ấy đi" vs "ông ấy đi" → accuracy ≥ 0.9, verdict correct | gán cứng 0/1 → RED |

## Stop conditions

- NEEDS_REPLAN: OpenCode GO trả shape khác chuẩn OpenAI khi gọi thật; drill
  flow không nhét được HTTPRequest async mà không đụng forbidden scope.
- BLOCKED: tsc fail sau 2 lần; registry/network chặn; 2 lần fix gate fail.

## Closure gates

Từ `D:\Project\Godot-Game\backend`: `npm run build && npx tsc --noEmit` → 0.
Từ `D:\Project\Godot-Game`: `python tools/pali_extract/validate_content.py
--lessons 0 1 2 3 4 5` → 0 (không hồi quy). File tồn tại theo Allowed scope.
`git_state`: `main`, chỉ dirty trong allowed scope + plan file.

## RULES (binding)

1. Follow the plan literally. No redesign, rename, refactor, or "improvement"
   beyond it. Record any deviation in `deviations` as it happens; an empty
   list means none.
2. The contract contradicts the code, is ambiguous, or work outside the
   allowed scope becomes necessary: STOP, return `NEEDS_REPLAN`, one precise
   statement per item in `blockers`. Do not improvise an alternative.
3. Environment, dependency, or authority blocks you, or verification fails
   after at most 2 fix attempts: return `BLOCKED` with the failing output in
   `summary`; preserve the candidate (no revert, no commit).
4. Never stash, reset, merge, force-push, or clean. Touch only allowed scope.
   Commit only if the execution envelope authorizes it.
5. A residue claim of nothing left must name the check that returned empty
   (e.g. `git status --porcelain` output). Fill `git_state` and `residue`.
