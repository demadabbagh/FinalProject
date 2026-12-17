"""Render every ```mermaid block in docs/diagrams/**/*.md to a PNG next to its .md file.

Usage: python3 render_diagrams.py <diagrams_dir> <mmdc_path>

Naming:
  - one diagram in the file  -> <file>.png
  - several diagrams         -> <file>-<N>-<section-heading>.png  (N = order in the file)

A block may set its maximum image size in px with a first line like:  %% render-size: 3200
"""
import pathlib
import re
import subprocess
import sys
import tempfile

root = pathlib.Path(sys.argv[1])
mmdc = sys.argv[2]

only = sys.argv[3] if len(sys.argv) > 3 else None  # optional: render one .md only
for old in root.rglob("*.png"):
    if only is None or old.name.startswith(pathlib.Path(only).stem):
        old.unlink()

block_re = re.compile(r"```mermaid\n(.*?)```", re.S)
heading_re = re.compile(r"^#{2,3} +(.+)$", re.M)


def slug(text: str) -> str:
    text = re.sub(r"^\d+\.\s*", "", text)
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


failures = []
count = 0
for md in sorted(root.rglob("*.md")):
    if md.name == "README.md" or (only and md.resolve() != pathlib.Path(only).resolve()):
        continue
    text = md.read_text(encoding="utf-8")
    matches = list(block_re.finditer(text))
    for i, m in enumerate(matches, 1):
        if len(matches) == 1:
            name = md.stem
        else:
            heads = [h for h in heading_re.finditer(text) if h.start() < m.start()]
            section = slug(heads[-1].group(1)) if heads else str(i)
            name = f"{md.stem}-{i}-{section}"
        with tempfile.NamedTemporaryFile("w", suffix=".mmd", delete=False, encoding="utf-8") as tmp:
            tmp.write(m.group(1))
        target = md.parent / f"{name}.png"
        width = re.search(r"%% render-size: (\d+)", m.group(1))
        cmd = [mmdc, "-i", tmp.name, "-o", str(target), "-b", "white", "-s", "2"]
        if width:
            cmd += ["--size", width.group(1)]
        res = subprocess.run(cmd,
            capture_output=True, text=True,
        )
        count += 1
        if res.returncode != 0 or not target.exists():
            failures.append((str(target.relative_to(root)), (res.stderr or res.stdout)[-600:]))
        else:
            print("ok  ", target.relative_to(root))

print(f"\n{count - len(failures)}/{count} rendered")
for name, err in failures:
    print("FAIL", name, "\n", err)
sys.exit(1 if failures else 0)
