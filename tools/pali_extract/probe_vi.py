"""Probe the Vietnamese edition of Pali Made Easy.

Answers three questions before anything is built on top of it:
  1. Is there a usable text layer, or is it a scan?
  2. Do Pali diacritics survive extraction (the same trap as the English edition)?
  3. Is Vietnamese text present, so vocabulary can carry a Vietnamese gloss?

Run:  python tools/pali_extract/probe_vi.py
"""

from __future__ import annotations

import glob
import os
import sys

SRC_DIR = (r"C:\Users\VAN_BEAN\.dsh\attachments\v1\files\c7"
           r"\c7857738caec5d9aae80a047bbb7368ab61a208e9afd030ed341c52d14bf1b63")
OUT = r"D:\Project\Godot-Game\.tmp_pdf\vi_probe.txt"

PALI = "āīūṅñṭḍṇḷṃĀĪŪÑṬḌḶṂ"
VIET = ("ăâđêôơưĂÂĐÊÔƠƯáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệ"
        "íìỉĩịóòỏõọốồổỗộớờởợúùủũụứừửữựýỷỵ")


def main() -> None:
    import pdfplumber

    paths = glob.glob(os.path.join(SRC_DIR, "*.pdf"))
    if not paths:
        raise SystemExit("no PDF found")
    pdf_path = paths[0]
    print("pdf:", os.path.basename(pdf_path))

    lines = []
    with pdfplumber.open(pdf_path) as pdf:
        print("pages:", len(pdf.pages))
        total_pali = total_viet = empty = 0
        for i, page in enumerate(pdf.pages):
            try:
                text = page.extract_text() or ""
            except Exception as exc:
                text = ""
                print("  page", i + 1, "failed:", exc)
            if not text.strip():
                empty += 1
            total_pali += sum(text.count(c) for c in PALI)
            total_viet += sum(text.count(c) for c in VIET)
            lines.append("\n===== PAGE %d =====\n%s" % (i + 1, text))

    blob = "".join(lines)
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(blob)

    print("pages with no text:", empty)
    print("pali diacritics  :", total_pali)
    print("vietnamese marks :", total_viet)
    print("extracted chars  :", len(blob))
    print("U+FFFD           :", blob.count("\ufffd"))
    print("wrote:", OUT)


if __name__ == "__main__":
    main()