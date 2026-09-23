# Mở rộng world: Rājagaha và Vesālī — BẢN PROPOSAL (chờ chủ dự án duyệt, 2026-09-23)

> Trạng thái: **PROPOSAL — chưa phải ADR đã duyệt.** Rule `AGENT_JOURNAL.md` §5.8
> cấm tự triển khai mở rộng thành phố; file này tồn tại để trình duyệt. Không
> một dòng code/game nào thay đổi khi soạn nó. Số hiệu 0005 còn trống (đĩa dừng
> ở ADR 0004, merge PR #11 `16f7b78`).

## 1. Vấn đề & mục tiêu

**World phủ bài 0–15, nội dung sẽ vượt world.** Sāvatthī hiện có 16 NPC bài học
(bài 0–15) + 3 trạm + 6 công trình trên sân 2600 × 1500 px (`world.gd:33-36`).
Cụm 16–20 và 21–25 đã nằm chờ trong roadmap (`data/lessons_vi/PROGRAM.md`), và
`AGENT_JOURNAL.md` §7.1 đề xuất hai thành mới: **Rājagaha** và **Vesālī**.

**Mapping §7.1 đã lỗi thời một nửa.** Journal ghi "Rājagaha — gắn bài 11–20",
nhưng bài 11–15 **đã nằm trong Sāvatthī** từ ADR 0003 (5 NPC, `world.gd:257-266`).
Đề xuất lại cho nhất quán, theo cụm ngữ pháp thật của sách:

| Thành (đề xuất) | Bài | Cụm ngữ pháp (title_vi của draft) | Lý do gắn |
|---|---|---|---|
| Rājagaha | **16–20** | Compound (hợp từ) · Số từ · Passive · Denominative & Causative · Desiderative & Frequentative | Kinh thành Magadha — cung đình, sắc lệnh, kiểm kê: hợp từ kính danh (rāja-ṛṣi…), số từ đếm của cải/quân số, passive + causative đúng văn phong "vua truyền làm X" |
| Vesālī | **21–25** | Personal / Reflexive & Reciprocal / Demonstrative / Indefinite Relative Pronoun · Adjective | Thành cộng hoà Licchavi — diễn đàn và đại hội: đại từ (ta/ông/chúng ta trong tuyên bố), tính từ tán thán; kinh điển gắn trực tiếp (Ratana Sutta, Mahāparinibbāna) |

**Neo kinh điển (chính xác, dùng làm công trình/NPC, không bịa):**
- Rājagaha: **Veḷuvana** (Trúc Lâm — tinh xá đầu tiên, vua Bimbisāra dâng; tre
  đã có sẵn `TREE_FORMS` bamboo để reuse), **Gijjhakūṭa** (đỉnh Linh Thứu),
  cung vua **Bimbisāra**, hang **Pañcavaṇī** (kết tập lần nhất). *Cần kiểm
  chứng trước khi vẽ:* động vật Nāḷāgiri và kinh Sāmaññaphala cũng thuộc
  Rājagaha — có đưa vào không là quyết định nội dung, để ngỏ.
- Vesālī: **Mahāvana** (Đại Lâm), **Kūṭāgāra-sālā** (Trọng Đài Giảng Đường),
  cổng thành **Licchavi**, trụ **Ratana Sutta**, điểm **Gotamī** (ni đoàn đầu).
  *Cần kiểm chứng:* chi tiết "cái nhìn ngoái lại" ở cổng thành thuộc
  Mahāparinibbāna — nếu vẽ thì ghi chú nguồn trong caption.

Mục tiêu sau hai delivery: người chơi đi Sāvatthī → Rājagaha (sau cụm 11–15) →
Vesālī (sau cụm 16–20), và `ready_numbers` phủ 0–25.

## 2. Cơ chế unlock (hook vào code thật)

Seam đã có sẵn và **đã round-trip qua save schema v2**:
`GameState.current_region` (mặc định `"savatthi"`, `game_state.gd:20,46,275,302`).
Gate hiện tại của Sāvatthī (`world.gd:478-493`) chỉ ghi nhãn
`current_region = "savatthi_city"` và **không có scene nào đọc nó** — tức khái
niệm region đã nằm im chờ được dùng. Đề xuất:

1. **Điều kiện vào Rājagaha:** hoàn thành đủ bài 11–15 (đếm qua
   `completed_lessons`) **và** phí phước tượng tự `GATE_COST = 40`. Điều kiện
   vào Vesālī: đủ bài 16–20 + phí. Số bài yêu cầu lấy từ bảng hằng số theo
   region, không hardcode rải rác.
2. **Đường về:** mỗi thành mới có gate ngược về Sāvatthī (không tốn phí lần
   hai). Di chuyển không bắt buộc — mọi bài vẫn chơi được từ Sāvatthī qua
   fallback pool sẵn có.
3. **Scene:** `World.tscn` vẫn là một scene duy nhất; `_ready()` đọc
   `GameState.current_region` và build layout của region đó. Bỏ scene transition
   qua `change_scene_to_file` cho world; đổi region = rebuild.
4. **`MAX_LESSON = 20` (`content_db.gd:14`):** **không** phải sửa ở 0005 (bài
   20 chạm trần nhưng vừa khít). Sửa ở **0006** khi promote bài 21+ (rule
   §5.9), đồng thời mở `range(MIN, MAX+1)` ở `_candidate_paths` fallback —
   đường chính đã scan theo tên file nên không chặn.
5. `journal.gd:122` ("Vùng hiện tại") và `save` không cần đổi — region đã
   được in và lưu đúng.

## 3. Sơ đồ mỗi thành

**Kích thước: giữ nguyên 2600 × 1500, clamp ±1260 / ±710, camera zoom 1.3,
SPEED 190, INTERACT_RADIUS 64** — toàn bộ thông số đã được tinh chỉnh và kiểm
chứng ở ADR 0002/0003; thành thứ hai không phải thí nghiệm bố cục. Ground
4000 × 2800 reuse y nguyên.

**PlaceArt — reuse vs vẽ mới** (`place_art.gd`, 948 dòng, dispatch bằng
`match kind` trong `_draw`):

| Reuse nguyên trạng | Vẽ mới (kind mới + branch `_draw`) |
|---|---|
| 4 tư thế NPC (`npc`, `npc_anjali`, `npc_bowl`, `npc_sit`) + 7 khuôn mặt `character_id` | Rājagaha: `palace` (nhiều tầng, mái chóp), `hill` (Gijjhakūṭa — sườn đá), `cave` (Pañcavaṇī) |
| `hut`, `grove`, `shrine` (stupa 190 px), 4 dạng cây (`timber/palm/shrub/bamboo`), `gate` | Vesālī: `assembly_hall` (Kūṭāgāra — sàn cao, mái nhiều mái che), `pillar_edict` (trụ đá có cap) |
| Bảng màu đá/gỗ/mái có sẵn (`STONE*`, `WOOD*`, `ROOF`, `GOLD`) | bờ thành có tower nhỏ — nếu `gate` hiện tại đủ đẹp thì không |

Ước lượng: 4–5 kind mới mỗi thành, mỗi kind một hàm `_draw_*`, theo đúng quy
tắc tỉ lệ người (80 px) và `LABEL_TOP = -92`.

**Địa hình:** mỗi thành một "dấu ấn" riêng để phân biệt tức thì: Rājagaha =
nhiều đá/đồi (tường thành bao 3 phía + hill cluster tây-bắc), Vesālī = nhiều
nước/cây (đ hào hẹp bằng `ColorRect` không va chạm + Mahāvana = 30–36 cây
reuse công thức rừng Sāvatthī).

**Cấu trúc code:** tách layout khỏi engine. `world.gd` tách phần build
ground/walls/HUD/`_process`/`_activate` (dùng chung) khỏi bảng place
(region-specific data — chính header `world.gd:5-8` đã declares "layout is
data"). Đề xuất: `scripts/world/regions/{savatthi,rajagaha,vesali}.gd` trả
danh sách place; `world.gd` nhận hết từ `_ready`. Đây là refactor **trong
phạm vi 0005** và là phần rủi ro nhất — xem Câu hỏi mở 3.

## 4. NPC bài học + trạm drill

- **Rājagaha:** 5 NPC phủ bài 16–20. **Vesālī:** 5 NPC phủ bài 21–25. Caption
  theo đúng khuôn §3.12 `"<Vai trò> - Bài N — <chủ đề>"` (ngưỡng assertion 180
  px + đo nhãn thật bằng `font.get_string_size`, bài học ADR 0003).
- Vai trò: reuse 6 archetype (`acariya`, `acariya_elder`, `bhikkhu`,
  `bhikkhuni`, `samanera`, `upasaka`) — **không** đặt tên nhân vật kinh điển
  cho NPC bài học, theo đúng quyết định đã chốt ở ADR 0003 (Alternatives).
- **Trạm:** mỗi thành mới có **2 trạm** (cloze + form_choice) dùng lại y
  nguyên các scene `DrillHost/WordOrder/FormChoice` + `pending_kind_filter` —
  trạm vốn hoạt động cross-lesson qua ready_numbers/fallback (`world.gd:414-443`).
  word_order **không** có trạm mới: drill này không dùng `pending_lesson`
  (học theo bài 16), đặt trạm ở mỗi thành chỉ là trang trí — ghi thẳng vào
  Non-goals.
- Loại drill **mới** (nếu muốn cho thành): **ngoài phạm vi**, đánh dấu scope
  riêng — proposal này không mở mặt trận nội dung bài tập.
- Khoảng cách: mọi cặp interactable trong thành mới ≥ 180 px, tính cả nhãn đã
  đo rộng thật; không NPC nào đè `Area2D` của công trình khác (assertion đã
  có trong `qa_world()`, áp lại cho từng region).

## 5. Ràng buộc phải giữ (không được hồi quy)

1. **Touch 48px:** mọi Control mới qua `DesignTokens.apply_min_touch_size`;
   `qa_touch()` phải được nhân bản đo trên scene của **cả hai thành mới**,
   không chỉ MainMenu/World cũ (rule ADR 0004 decision 8).
2. **Renderer Compatibility** (WebGL2, `project.godot`) — không dùng tính
   năng Forward-Plus-only; mọi hình vẫn `_draw()` thủ tục.
3. **Save schema v2 round-trip:** không đổi key nào đang có; region mới chỉ là
   giá trị mới của `current_region` (đã round-trip sẵn).
4. **QA gate:** `tools/qa/run_headless.ps1` exit 0 là gate; mọi assertion mới
   **phải mutation-tested** (chỉ đỏ khi property vi phạm — bài học "probe
   không thể fail", `AGENT_JOURNAL.md` §8).
5. **Quy trình:** patch GDScript binary-mode (§5.1); gate thật là boot
   headless chứ không phải `hera script validate` (§5.2); commit `.uid` của
   script mới (§5.10).
6. **Pin dispatch hiện hành theo `AGENTS.md`:** implement = codex
   (`alitp-intl/qwen3.8-flash`, high), review = claude (`default`, max). (Rule
   §5.6/§7 nói "agy" là chữ cũ — `AGENTS.md` quản lý khối dely và thắng.)

## 6. Chia delivery (mỗi cái một dely run)

**ADR 0005 — Rājagaha + curate bài 16–20.** Thứ tự phụ thuộc:

1. **Curation dispatch trước** (không phụ thuộc code): 5 bài
   `data/lessons/lesson_16..20.json` theo template
   `AGY_PLAN_CURATE_06_10.md` + quy trình ADR 0003, chạy
   `validate_content.py --lessons 16..20`. **Bảng trang đo được cho dispatch
   prompt** (rule: start = trang chứa header `BÀI HỌC n` sớm nhất trong
   `pages.jsonl`, end = start(bài sau) − 1 — đã kiểm lại trên cụm 11–15):

   | Bài | Chủ đề | Trang PDF bài |
   |---|---|---|
   | 16 | Compound (hợp từ) | 124–127 |
   | 17 | Numerals (số từ) | 128–133 |
   | 18 | Passive | 134–140 |
   | 19 | Denominative & Causative | 141–152 |
   | 20 | Desiderative & Frequentative | 153–160 |

   *Đính chính sẵn cho reviewer:* header bài 16 nằm ở **124** nhưng
   ADR 0003 (Non-goals) ghi "16 bắt đầu ở PDF 125" — 124 nhiều khả năng là
   trang EN của cặp EN-trước-VN; curation phải chốt cả hai đầu như lesson
   §3.10. BÀI GIẢI cho 16–20 nằm quanh **PDF 508–514** (trang 510 chứa khuông
   "Bài 20"; đo lại theo khuông, đừng tin số câu 19 ở 508).
2. **Code song song:** refactor regions (mục 3) + dựng Rājagaha layout + gate
   2 chiều + 5 NPC + 2 trạm + assertion qa. Chạy **sau** bước 1 merge, vì
   assertion "mỗi bài ready có NPC đúng" chỉ đỏ-xanh trung thực khi 16–20 đã
   ready.
3. **Review ACCEPT → merge → bước human-gated:** export web + deploy Vercel +
   cập nhật `AGENT_JOURNAL.md` §3/§7 (theo thông lệ PR #6/§7).

**ADR 0006 — Vesālī + curate 21–25** (dải trang 161–190, bảng đầy đủ:
21: 161–166, 22: 167–174, 23: 175–178, 24: 179–184, 25: 185–190). Kèm
**đúng một việc hệ thống:** nâng `MAX_LESSON` ≥ 25 (rule §5.9) với
assertion `validate_shape` từ chối bài > MAX. Không gộp vào 0005: hai thành
độc lập, gộp thành một run là lặp lại bài học "task bundles hai quyết định"
(§7 journal).

## 7. Acceptance table dự kiến (0005)

| # | Requirement | Instrument | Counterexample |
|---|---|---|---|
| 1 | Mỗi bài ready 16–20 có đúng một NPC bài học ở Rājagaha và `_activate` mở đúng bài đó | Probe đi theo `_activate` → `pending_lesson` (không đọc meta), so với `ready_numbers ∩ 16..20` | Tráo `lesson` của hai NPC → đỏ (đếm-số-một-mình đã chứng minh là xanh giả ở ADR 0003) |
| 2 | Gate Rājagaha từ chối khi thiếu 1 trong các bài 11–15 hoặc thiếu 40 phước, và mở khi đủ | Dựng `completed_lessons` giả trong probe, gọi `_activate(gate)` 2 chiều, kiểm `current_region` + không tiêu phước khi từ chối | Xóa check `is_lesson_complete` → đỏ |
| 3 | `current_region = "rajagaha"` sống qua save→load→`_ready()` và build đúng layout region | Probe: đặt region, `save_progress`, reload, đọc lại | Đổi key `"current_region"` ở một phía `to_save`/`from_save` → đỏ |
| 4 | 25+ interactable của thành mới cách nhau ≥ 180 px theo **nhãn đo thật** | Reuse pattern assertion ADR 0003, chạy cho region rajagaha | Đặt 2 NPC cách 100 px → đỏ đúng cặp |
| 5 | Mọi Control trong scene 2 thành mới đạt `MIN_TOUCH_SIZE` | Nhân bản `qa_touch()` trên scene rajagaha | Bỏ helper ở 1 nút → đỏ nêu tên nút |
| 6 | Bài 16–20 vào `ContentDB` không sinh `load_errors` | Boot headless + đếm `load_errors`, assert rỗng và `ready_numbers ⊇ 0..20` | File lesson thiếu key schema → đỏ |

## 8. Rủi ro & CÂU HỎI MỞ cho chủ dự án

Rủi ro chính: (a) refactor `world.gd` đụng 514 dòng đã được QA kiềng ba chân —
giảm bằng cách giữ nguyên scene/kiến trúc cũ cho Sāvatthī nếu chọn phương án
2 ở câu 3; (b) ranh trang 124/125 của bài 16 — đã nêu để curation chốt;
(c) nhãn caption cụm mới dài hơn ("Denominative & Causative" → tiếng Việt
"danh động từ & sai sử") — đã có instrument đo rộng, chỉ cần không nới
assertion.

1. **Mapping:** chấp nhận Rājagaha = 16–20 / Vesālī = 21–25 như đề xuất, hay
   giữ chữ "Rājagaha 11–20" trong §7 (tức **dời** 5 NPC bài 11–15 khỏi
   Sāvatthī sang thành mới — làm lại phần việc đã merge của ADR 0003)?
2. **Điều kiện gate:** "hoàn thành đủ 5 bài cụm trước + 40 phước" như đề
   xuất, hay chỉ cần hoàn thành bài cuối cụm (15), hay không cần phước?
3. **Kiến trúc:** (a) refactor `world.gd` thành engine + bảng region
   (đề xuất), hay (b) `rajagaha.gd` copy-skeleton độc lập (nhanh hơn nhưng
   hai bản sao sẽ trôi nhau — đúng loại nợ repo này từng tự sửa)?
4. **Quy mô:** tách 0005/0006 hai delivery như đề xuất, hay gộp một run lớn?
5. **Kinh điển:** duyệt danh sách công trình mục 1; phần đánh dấu *cần kiểm
   chứng* (Nāḷāgiri, Sāmaññaphala, Gotamī-ở-Vesālī, cái-nhoái-lại-cổng) —
   vẽ, ghi chú, hay cắt?
