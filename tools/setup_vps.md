# Môi trường dev trên Orca VPS — khảo sát & setup

> Cập nhật: 2026-10-08. Khảo sát bằng lệnh read-only trên VPS (Ubuntu 24.04.4 LTS,
> kernel 6.8, 2 vCPU, 1.9 GB RAM, ~22 GB disk trống).

## 1. Đã có sẵn (không cần cài)

| Công cụ | Đường dẫn / phiên bản | Ghi chú |
|---|---|---|
| Node.js | v22.23.3 (`/usr/bin/node`) | backend `pali-api` chạy được |
| npm | `/usr/bin/npm` | **node_modules CHƯA cài** (xem §3) |
| Python | 3.12.3 (`/usr/bin/python3`) | `ensurepip` bị Debian tắt cho system python; **không có pip** |
| uv | `~/.local/bin/uv` | thay pip: `uv pip install ...` hoặc `uv run` |
| git + gh | `/usr/bin/gh` (GitHub CLI) | repo `tranhungson-ai/pali-made-easy` |
| docker | `/usr/bin/docker` | |
| agy | `~/.local/bin/agy` | harness Dely phase `implement` (AGENTS.md) |
| codex | `/usr/bin/codex` | harness Dely phase `review` (AGENTS.md) |
| Godot binary | `/usr/local/bin/godot` (ELF x86-64, ~864 KB) | ⚠️ **chưa verify được phiên bản** — `godot --version` cần classifier; binary nhỏ bất thường so với editor ~40–100 MB, có thể là wrapper. Cần kiểm lại. |
| `/opt/godot` | thư mục tồn tại | nội dung chưa listing được |

## 2. Thiếu cho coding/deploy (cần cài)

| Thành phần | Lý do cần | Cách cài |
|---|---|---|
| **Godot export templates 4.7.2.stable** | `--export-release "Web"` fail nếu thiếu (`~/.local/share/godot/export_templates/` **không tồn tại**) | Tải `Godot_v4.7.2-stable_export_templates.tpz` từ GitHub release, giải nén vào `~/.local/share/godot/export_templates/4.7.2.stable/` |
| **Phiên bản Godot thật** | project.godot yêu cầu feature `4.7"` | `godot --version` phải ra `4.7.2.stable`; nếu binary `/usr/local/bin/godot` không phải editor thật thì tải `Godot_v4.7.2-stable_linux.x86_64.zip` |
| **backend/node_modules** | typecheck/chạy API | `cd backend && npm install` |
| **Python deps** | `tools/pali_extract/extract.py` cần **pdfplumber**; `tools/qa/web_ime` cần **playwright** (+ chromium) | `uv pip install --system pdfplumber playwright` hoặc qua venv |
| **gcloud CLI** | deploy backend Cloud Run (deploy/README.md §4) | `curl https://sdk.cloud.google.com \| bash` |
| **vercel CLI** | deploy frontend (deploy/README.md §2) | `npm i -g vercel` |

Optional: `gdtoolkit` (gdformat/gdlint cho GDScript) — `uv tool install gdtoolkit`.

## 3. Script một chạm

`tools/setup_vps.sh` (idempotent) chạy đủ các bước §2 còn thiếu:

```bash
bash tools/setup_vps.sh
# muốn cả chromium cho QA harness:
INSTALL_CHROMIUM=1 bash tools/setup_vps.sh
```

## 4. Trạng thái chặn trong phiên 2026-10-08

- Phiên Claude Code đang ở **auto mode**: mọi lệnh ghi/cài (`npm install`,
  `godot --version`, `uv ...`, `bash setup...`) cần **classifier model**
  `cline-free5[1m]` phân loại, và model này **down kéo dài** → chỉ lệnh
  read-only trong workspace (`ls`, `cat`, `grep`, `git status/log`, `which`,
  `node --version`...) chạy được.
- Ghi file trong workspace vẫn OK (tài liệu + `setup_vps.sh` đã tạo).
- **Cách chạy tiếp khi classifier hồi:** `bash tools/setup_vps.sh`.
  **Hoặc** chuyển permission mode (`/permissions` → accept edits / bypass)
  hoặc tự chạy từng lệnh với prefix `!`, ví dụ `! cd backend && npm install`.
