#!/usr/bin/env bash
# setup_vps.sh — cài phần mềm/dev-tools cần thiết để code dự án Pali Made Easy trên Orca VPS.
# Idempotent: chạy lại thoải mái. Ubuntu 24.04, đã có node22 + git + gh + docker + uv + agy + codex.
set -uo pipefail

log()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[x]\033[0m %s\n' "$*"; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"

# ---------------------------------------------------------------------------
log "1/6 Backend: npm install (Node ${node:-?})"
# ---------------------------------------------------------------------------
if (cd backend && npm install --no-audit --no-fund); then
  (cd backend && npm run typecheck) && log "backend typecheck OK" || warn "backend typecheck lỗi"
else
  err "npm install backend thất bại"
fi

# ---------------------------------------------------------------------------
log "2/6 Python tooling qua uv (pdfplumber cho tools/pali_extract, playwright cho tools/qa)"
# ---------------------------------------------------------------------------
if command -v uv >/dev/null 2>&1; then
  # uv tự tạo venv + quản lý package, không cần pip system (Ubuntu 24.04 tắt ensurepip).
  uv venv .venv --quiet 2>/dev/null || true
  uv pip install --python .venv/bin/python pdfplumber playwright \
    && log "pdfplumber + playwright đã cài (.venv)" \
    || warn "uv pip install lỗi"
  # Chromium cho QA harness web_ime (cần ~400MB; bỏ qua nếu không chạy QA):
  if [ "${INSTALL_CHROMIUM:-0}" = "1" ]; then
    .venv/bin/python -m playwright install chromium \
      && log "playwright chromium OK" || warn "playwright chromium lỗi"
  else
    warn "bỏ qua playwright chromium (đặt INSTALL_CHROMIUM=1 để cài)"
  fi
else
  err "không tìm thấy uv — cài trước: curl -LsSf https://astral.sh/uv/install.sh | sh"
fi

# ---------------------------------------------------------------------------
log "3/6 GDScript lint/format (gdtoolkit) — optional"
# ---------------------------------------------------------------------------
if command -v uv >/dev/null 2>&1; then
  uv tool install gdtoolkit --force >/dev/null 2>&1 \
    && log "gdformat/gdlint OK" || warn "cài gdtoolkit lỗi (không chặn)"
fi

# ---------------------------------------------------------------------------
log "4/6 Godot: kiểm tra binary + export templates"
# ---------------------------------------------------------------------------
if command -v godot >/dev/null 2>&1; then
  godot --version || warn "godot --version lỗi"
else
  err "không có godot trong PATH"
fi

GODOT_TPL_DIR="${HOME}/.local/share/godot/export_templates/4.7.2.stable"
if [ -d "$GODOT_TPL_DIR" ]; then
  log "export templates 4.7.2.stable đã có"
else
  warn "THIẾU export templates 4.7.2.stable — web export sẽ fail."
  warn "Tải từ https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
  warn "  tpz = zip: unzip vào $GODOT_TPL_DIR (diễn giải 'templates/' -> đích)."
fi

# ---------------------------------------------------------------------------
log "5/6 Deploy CLIs — optional (chỉ cần khi deploy)"
# ---------------------------------------------------------------------------
if ! command -v gcloud >/dev/null 2>&1; then
  warn "thiếu gcloud (Cloud Run backend) — https://cloud.google.com/sdk/docs/install"
fi
if ! command -v vercel >/dev/null 2>&1; then
  warn "thiếu vercel CLI (frontend) — npm i -g vercel"
fi

# ---------------------------------------------------------------------------
log "6/6 Tóm tắt"
# ---------------------------------------------------------------------------
echo "  node:        $(command -v node >/dev/null && node --version || echo 'thiếu')"
echo "  npm:         $(command -v npm >/dev/null && npm --version || echo 'thiếu')"
echo "  python3:     $(command -v python3 >/dev/null && python3 --version || echo 'thiếu')"
echo "  uv:          $(command -v uv >/dev/null && uv --version || echo 'thiếu')"
echo "  godot:       $(command -v godot >/dev/null && godot --version 2>&1 | head -1 || echo 'thiếu')"
echo "  gcloud:      $(command -v gcloud >/dev/null && echo OK || echo 'thiếu (optional)')"
echo "  vercel:      $(command -v vercel >/dev/null && echo OK || echo 'thiếu (optional)')"
echo "  backend deps:$([ -d backend/node_modules ] && echo OK || echo 'thiếu')"
echo "  venv:        $([ -d .venv ] && echo OK || echo 'thiếu')"
