"""Extract a LIMITED page range from the Vietnamese edition, for inspection.

The full book is 771 pages and pdfplumber needs minutes for it, so this samples a
range and reports whether Pali diacritics and Vietnamese text survive.

Run:  python tools/pali_extract/probe_vi_range.py [first] [last]
"""

from __future__ import annotations

import glob
import os
import sys

SRC_DIR = (r"C:\Users\VAN_BEAN\.dsh\attachments\v1\files\c7"
           r"\c7857738caec5d9aae80a047bbb7368ab61a208e9afd030ed341c52d14bf1b63")
OUT_DIR = r"D:\Project\Godot-Game\.tmp_pdf"

PALI = "āīūṅñṭḍṇḷṃĀĪŪÑṬḌḶṂ"
VIET = ("ăâđêôơưĂÂĐÊÔƯáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệ"
        "íìỉĩịóòỏõọốồổỗộớờởợúùủũụứừửữựýỷỵ")


def main() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass

    import pdfplumber

    first = int(sys.argv[1]) if len(sys.argv) > 1 else 11
    last = int(sys.argv[2]) if len(sys.argv) > 2 else 40

    pdf_path = glob.glob(os.path.join(SRC_DIR, "*.pdf"))[0]
    chunks = []
    with pdfplumber.open(pdf_path) as pdf:
        total = len(pdf.pages)
        for i in range(first - 1, min(last, total)):
            try:
                t = pdf.pages[i].extract_text() or ""
            except Exception as exc:
                t = ""
                print("page", i + 1, "failed:", exc)
            chunks.append("\n===== PAGE %d =====\n%s" % (i + 1, t))

    blob = "".join(chunks)
    path = os.path.join(OUT_DIR, "vi_%d_%d.txt" % (first, last))
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(blob)

    pali = sum(blob.count(c) for c in PALI)
    viet = sum(blob.count(c) for c in VIET)
    print("pages %d-%d of %d" % (first, last, total))
    print("chars            :", len(blob))
    print("pali diacritics  :", pali)
    print("vietnamese marks :", viet)
    print("U+FFFD           :", blob.count("\ufffd"))
    print("wrote:", path)


if __name__ == "__main__":
    main()