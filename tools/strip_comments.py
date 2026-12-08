#!/usr/bin/env python3
"""Regenerate code-only/ from the commented MATLAB scripts.

Usage (from the repository root):
    python3 tools/strip_comments.py           rewrite code-only/S*.m
    python3 tools/strip_comments.py --check   exit 1 if code-only/ is out of date

The commented scripts in the repository root are the source of truth.
This tool removes comments and nothing else. MATLAB rules it follows:
  * %  starts a comment unless it is inside a '...' or "..." string
  * '  is a transpose, not a string quote, when it directly follows a
       name, a number, a closing bracket, a dot or another transpose
  * '' and "" inside a string are escaped quotes
  * text after a ... line continuation is a comment (the ... is kept)
  * a line holding only %{ opens a block comment, a line holding only %}
    closes it, and blocks nest
Lines that held only a comment are dropped, and so are blank lines. One
blank line is kept in front of each function. Trailing spaces are removed.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPTS = ["S1_LoadClean.m", "S2_Segment.m", "S3_SurfacePatches.m",
           "S4_MemberModel.m", "S5_Verify.m"]
TRANSPOSE_AFTER = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
                      "0123456789_)]}.'")


def strip_line(line):
    """Return (code, had_comment) for one line outside a block comment."""
    out = []
    i, n = 0, len(line)
    quote = None
    while i < n:
        c = line[i]
        if quote:
            out.append(c)
            if c == quote:
                if i + 1 < n and line[i + 1] == quote:
                    out.append(quote)
                    i += 1
                else:
                    quote = None
        elif c == "%":
            return "".join(out).rstrip(), True
        elif c == "." and line.startswith("...", i):
            rest = line[i + 3:].strip()
            return "".join(out) + "...", bool(rest)
        elif c == '"':
            quote = '"'
            out.append(c)
        elif c == "'":
            prev = out[-1] if out else ""
            if prev not in TRANSPOSE_AFTER or not prev:
                quote = "'"
            out.append(c)
        else:
            out.append(c)
        i += 1
    if quote:
        raise ValueError("unterminated string: " + line)
    return "".join(out).rstrip(), False


def strip_source(text):
    result = []
    depth = 0
    for raw in text.splitlines():
        bare = raw.strip()
        if bare == "%{":
            depth += 1
            continue
        if depth:
            if bare == "%}":
                depth -= 1
            continue
        code, _ = strip_line(raw)
        if code.strip() == "":
            continue              # blank or comment-only line: drop it
        if code.startswith("function") and result:
            result.append("")     # one blank line in front of each function
        result.append(code)
    return "\n".join(result) + "\n"


def main():
    check = "--check" in sys.argv[1:]
    stale = []
    for name in SCRIPTS:
        new = strip_source((ROOT / name).read_text(encoding="utf-8"))
        target = ROOT / "code-only" / name
        old = target.read_text(encoding="utf-8") if target.exists() else None
        if old != new:
            stale.append(name)
            if not check:
                target.parent.mkdir(exist_ok=True)
                target.write_text(new, encoding="utf-8")
        print(("stale    " if old != new else "current  ") + "code-only/" + name)
    if check and stale:
        sys.exit(1)


if __name__ == "__main__":
    main()
