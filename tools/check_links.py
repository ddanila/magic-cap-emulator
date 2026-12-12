#!/usr/bin/env python3
"""Check repository Markdown links and heading fragments without network access."""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
LINK = re.compile(r'\]\(<?([^\s)>]+)>?(?:\s+"[^"]*")?\)|^\s*\[[^]]+\]:\s*<?([^\s>]+)')


def scan(text):
    headings, links = set(), []
    fence = None
    for number, line in enumerate(text.splitlines(), 1):
        if fence:
            if re.fullmatch(re.escape(fence) + fence[0] + r"*", line.strip()):
                fence = None
            continue
        opening = re.match(r"^ {0,3}(`{3,}|~{3,})", line)
        if opening:
            fence = opening[1]
            continue
        heading = re.match(r"^ {0,3}#{1,6}\s+(.+)", line)
        if heading:
            title = re.sub(r"\[([^]]+)\]\([^)]+\)", r"\1", heading[1])
            base = re.sub(r"[^\w -]", "", title.strip().lower()).replace(" ", "-")
            slug, suffix = base, 0
            while slug in headings:
                suffix += 1
                slug = f"{base}-{suffix}"
            headings.add(slug)
        for match in LINK.finditer(re.sub(r"`[^`]*`", "", line)):
            links.append((number, match[1] or match[2]))
    return headings, links


def errors(root, files):
    docs = {p: scan(p.read_text(encoding="utf-8")) for p in files}
    for path, (_, links) in docs.items():
        for number, link in links:
            url = urlsplit(link)
            if url.scheme or url.netloc:
                continue
            target = path
            if url.path:
                parent = root if url.path.startswith("/") else path.parent
                target = (parent / unquote(url.path).lstrip("/")).resolve()
            if not target.is_relative_to(root) or not target.exists():
                reason = "missing local target"
            elif target in docs and url.fragment and unquote(url.fragment) not in docs[target][0]:
                reason = "missing heading"
            else:
                continue
            yield f"{path.relative_to(root)}:{number}: {reason}: {link}"


if __name__ == "__main__":
    names = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "*.md"], cwd=ROOT, text=True
    )
    files = [ROOT / name for name in names.split("\0") if name]
    failures = list(errors(ROOT, files))
    if failures:
        sys.exit("\n".join(failures))
    print(f"PASS: local links and headings in {len(files)} Markdown files")
