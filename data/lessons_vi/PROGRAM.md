# Chương trình học Pāḷi — thiết kế từ bản FINAL (Pāḷi Dễ Học, 771 tr.)

Ngày: 2026-09-15. Nguồn thay thế được duyệt: `(FINAL) PĀḶI DỄ HỌC 2024VIII18 -
Ānanda Maitreya - Sư Đức Hiền.pdf` → `tools/pali_extract/source/pali_du_hoc_final.pdf`.

## Sự thật kỹ thuật về nguồn

- Bản FINAL: **771 trang, song ngữ** (trang Anh ↔ trang Việt xen kẽ), **36 bài học**,
  **có phần đáp án "Bài Giải" từ PDF 477** (khác bản Anh cũ không có đáp án).
- Font thân bài không có ToUnicode → giải mã bằng `decode_vi.py` (glyph-ID map
  từ Cambria hệ thống — Word giữ nguyên glyph ID gốc). Text sau decode sạch cả
  Pali (49 861 dấu) lẫn tiếng Việt (11 402 dấu) trên toàn trang 51–769.
- Bản đồ bài (PDF): Bài 1→51 … Bài 20→153, Bài 21→161 … Bài 30→281,
  Bài 31→307 … Bài 36→407. Nội dung bài dừng ở PDF 476; đáp án 477–~555.

## Trạng thái pipeline

- `data/raw_vi/pages.jsonl` — toàn sách decoded (771 trang).
- `tools/pali_extract/build_lessons_vi.py` — tạo `data/lessons_vi/lesson_NN.draft.json`
  cho cả 36 bài (title_vi, grammar §N song ngữ, pages, con trỏ đáp án). Drafts
  **không** được game/validator nạp cho tới khi curated thành `lesson_NN.json`.
- `data/lessons/lesson_01..05.json` (curated từ bản Anh) vẫn là 5 bài đang chơi.
- Hợp đồng schema v1 giữ nguyên; cần mở rộng (xem dưới).

## Thiết kế chương trình tiếp theo (3 giai đoạn)

| Giai đoạn | Bài | Nội dung sách | Trạng thái đích |
|---|---|---|---|
| Sơ cấp (đang có) | 1–5 | Đt hiện tại (căn a/ā/e/o), đt khiếm khuyết, đại từ nhân xưng | **ready** (curated) |
| Sơ cấp 2 | 6–10 | Thì tương lai, Vận Cách (Danh từ Nam tánh), đt 'atthi/hoti' | **curate tiếp — ưu tiên slice tiếp theo** |
| Trung cấp 1 | 11–20 | Chủ ngữ/vị ngữ, tính từ, cách Hô/Đối/Sử dụng/Xuất Xứ/Chỉ định/Sở thuộc/Định sở, phân từ quá khứ, danh từ trung tánh | draft sẵn, curation theo cụm 5 bài |
| Trung cấp 2 (mới hoàn toàn) | 21–28 | Danh từ -vant/-mant/-in, Nữ tánh, Phụ âm -tar/-n, Đại từ (kiṃ, tad, amha, idaṃ…), Thì Điều kiện, Thì Quá khứ (3 loại), Tiền tố + Kết hợp Âm | curation mới |
| Trung cấp 3 | 31–36 | Cách sinh (causative), 7 phép chia, Bị động, Thành lập từ, Cú pháp | curation mới |

Giai đoạn đầu sau deploy: **Bài 6–10** (đóng vai trò vertical slice cho nguồn VI).
Kích cỡ lý tưởng mỗi cụm: 5 bài, ~20–70 trang PDF.

## Thay đổi hợp đồng cần cho nguồn VI

1. `source.kind`: `"vi_final"` + `pdf_pages` trỏ `data/raw_vi/pages.jsonl`
   (validator round-trip đọc đúng file nguồn theo `kind`).
2. `pdf_pages` hợp lệ khi nằm trong **51–476** (bài học) / 477–~555 (đáp án).
3. `key_status` thêm giá trị **`"book"`**: đáp án lấy nguyên văn từ phần
   "Bài Giải" (PDF 477+) — sách FINAL có sẵn đáp án, không cần tự soạn.
   Validator: round-trip đáp án "book" trong trang đáp án; vẫn cảnh báo
   mất dấu Pali.
4. Con trỏ đáp án: `answer_key: {lesson, trang}` (trang SÁCH) đã ghi trong
   draft — curation dùng nó nhảy tới đúng trang giải.

## Quy trình curation 1 bài (template)

draft (36 bài sẵn) → curation: tách `tables` từ khối Biến Cách, chọn
vocabulary (pos/tags), author câu drill (kind từ schema), đáp án "book"
từ Bài Giải nguyên văn → `validate_content.py --lessons N` → đặt
`status: "ready"` → game load được.

Curation có thể giao cho agy worker theo fast lane (1 cụm 5 bài mỗi dispatch)
với AGY_PLAN riêng — curation là công việc "author, not extract" nên cần
kèm digest + đáp án gốc trong prompt/plan.
