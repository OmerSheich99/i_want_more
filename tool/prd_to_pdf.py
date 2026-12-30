"""Convert a feature PRD (Markdown, Hebrew, RTL) to PDF for Moodle.

Supports the Markdown subset used in docs/prd: headings, paragraphs, bullet lists,
pipe tables, fenced code blocks, horizontal rules, **bold** and `code`.
Rendering is done by headless Chrome (no extra Python packages needed).

Usage: python tool/prd_to_pdf.py docs/prd/sprint-01/F1-meal-start-handwashing.md
Output: same path with .pdf (the intermediate .html goes to the system temp dir).
"""
import html
import re
import subprocess
import sys
import tempfile
from pathlib import Path

CHROME_CANDIDATES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]

CSS = """
@page { size: A4; margin: 16mm 14mm; }
body { font-family: Arial, 'Segoe UI', sans-serif; font-size: 10.5pt; line-height: 1.5;
       color: #1d1d1f; direction: rtl; }
h1 { color: #2b2f77; font-size: 20pt; border-bottom: 2px solid #4b55c4; padding-bottom: 6px; }
h2 { color: #2b2f77; font-size: 14pt; margin-top: 22px; border-bottom: 1px solid #d9dcf3;
     padding-bottom: 3px; break-after: avoid; }
h3 { font-size: 12pt; break-after: avoid; }
table { border-collapse: collapse; width: 100%; margin: 8px 0 12px; font-size: 9.5pt; }
th, td { border: 1px solid #c9cce6; padding: 4px 6px; vertical-align: top; text-align: right; }
th { background: #eceefb; color: #2b2f77; }
tr { break-inside: avoid; }
code { font-family: Consolas, monospace; font-size: 9pt; background: #f2f2f6; padding: 0 3px;
       direction: ltr; unicode-bidi: isolate; }
pre { background: #fafafc; border: 1px solid #d9dcf3; padding: 8px; font-size: 8.5pt;
      line-height: 1.25; break-inside: avoid; overflow: hidden; }
pre code { background: none; padding: 0; }
hr { border: none; border-top: 1px solid #d9dcf3; margin: 14px 0; }
ul { margin: 4px 0 10px; padding-right: 20px; }
td code { font-size: 8.5pt; }
td.id { white-space: nowrap; }
span.id { white-space: nowrap; }
img.diagram { display: block; max-width: 100%; margin: 8px auto; break-inside: avoid; }
"""


def inline(text: str) -> str:
    text = html.escape(text, quote=False)
    text = re.sub(r"`([^`]+)`", r"<code>\1</code>", text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    # Isolate "×2" (and "960×600dp") left-to-right; inside Hebrew text "×2"
    # would show as "2×".
    text = re.sub(r"\d*×(?:\d+(?:dp)?|n\b)", r'<bdi dir="ltr">\g<0></bdi>', text)
    return text


def split_row(line: str) -> list[str]:
    return [c.strip() for c in line.strip().strip("|").split("|")]


def cell_html(cell: str) -> str:
    """A list of IDs ("AC-1.8, AC-1.10") wraps only after a comma, never inside an ID."""
    if re.fullmatch(r"(?:(?:FR|NFR|AC|US)-[\d.]+)(?:, (?:FR|NFR|AC|US)-[\d.]+)+", cell):
        return ", ".join(f'<span class="id">{x}</span>' for x in cell.split(", "))
    return inline(cell)


def cell_class(cell: str) -> str:
    """Requirement IDs (FR-1.2, AC-1.13, NFR-1.10) must not wrap.

    A cell with Latin text and no Hebrew (file paths, class names) is laid out
    left-to-right, so the bidi algorithm does not reorder its parentheses and
    commas inside the RTL page. It stays right-aligned like the other cells.
    """
    attrs = ' class="id"' if re.fullmatch(r"(FR|NFR|AC|US)-[\d.]+", cell) else ""
    if re.search(r"[A-Za-z]", cell) and not re.search(r"[֐-׿]", cell):
        attrs += ' dir="ltr"'
    return attrs


def convert(md: str, base: Path) -> str:
    out: list[str] = []
    lines = md.splitlines()
    i = 0
    para: list[str] = []

    def flush_para():
        if para:
            out.append("<p>" + " ".join(inline(p) for p in para) + "</p>")
            para.clear()

    while i < len(lines):
        line = lines[i]
        s = line.strip()
        if s.startswith("```"):
            flush_para()
            block = []
            i += 1
            while i < len(lines) and not lines[i].strip().startswith("```"):
                block.append(lines[i])
                i += 1
            out.append('<pre class="diagram"><code>' + html.escape("\n".join(block)) + "</code></pre>")
        elif not s:
            flush_para()
        elif m := re.fullmatch(r"!\[(.*)\]\((.+)\)", s):
            flush_para()
            src = (base / m.group(2)).resolve().as_uri()
            out.append(f'<img class="diagram" src="{src}" alt="{html.escape(m.group(1))}">')
        elif s == "---":
            flush_para()
            out.append("<hr>")
        elif m := re.match(r"(#{1,3}) (.*)", s):
            flush_para()
            level = len(m.group(1))
            out.append(f"<h{level}>{inline(m.group(2))}</h{level}>")
        elif s.startswith("|"):
            flush_para()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                rows.append(lines[i])
                i += 1
            i -= 1
            header = split_row(rows[0])
            body = [split_row(r) for r in rows[2:]]
            t = ["<table><thead><tr>"] + [f"<th>{inline(c)}</th>" for c in header] + ["</tr></thead><tbody>"]
            for r in body:
                t += ["<tr>"] + [f"<td{cell_class(c)}>{cell_html(c)}</td>" for c in r] + ["</tr>"]
            t.append("</tbody></table>")
            out.append("".join(t))
        elif s.startswith("- "):
            flush_para()
            items = []
            while i < len(lines) and lines[i].strip().startswith("- "):
                items.append(f"<li>{inline(lines[i].strip()[2:])}</li>")
                i += 1
            i -= 1
            out.append("<ul>" + "".join(items) + "</ul>")
        else:
            para.append(s)
        i += 1
    flush_para()
    return "\n".join(out)


def main() -> None:
    src = Path(sys.argv[1]).resolve()
    title = src.stem
    body = convert(src.read_text(encoding="utf-8"), src.parent)
    doc = (f'<!DOCTYPE html><html lang="he" dir="rtl"><head><meta charset="utf-8">'
           f"<title>{html.escape(title)}</title><style>{CSS}</style></head><body>{body}</body></html>")
    html_path = Path(tempfile.gettempdir()) / f"{title}.html"
    html_path.write_text(doc, encoding="utf-8")
    pdf_path = src.with_suffix(".pdf")
    chrome = next(c for c in CHROME_CANDIDATES if Path(c).exists())
    subprocess.run([chrome, "--headless", "--disable-gpu", "--no-pdf-header-footer",
                    f"--print-to-pdf={pdf_path}", html_path.as_uri()], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(pdf_path)


if __name__ == "__main__":
    main()
