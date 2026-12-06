#!/usr/bin/env python3
"""
Regeneriert `.godot/global_script_class_cache.cfg` manuell.

Nur nötig für Headless-Läufe mit einem PUREN Export-Template-Binary
(kein Editor-Build): Der Editor pflegt diese Datei automatisch, ein
Template tut das nicht — ohne sie fehlen `class_name`-Symbole im Parser
(„Identifier X not declared"), obwohl der Import-Cache existiert.

Aufruf (Repo-Wurzel):
    python3 tools/regen_class_cache.py

Format (von Godot 4.x gelesen, siehe README → „Ausführen“ → Hinweis):
    list=[{ "base": &"Node3D", "class": &"Foo", ... "path": "res://…" }]

Bekannte Einschränkung: `is_abstract` wird nur heuristisch aus einem
führenden `abstract` erkannt (GDScript < 4.x hatte kein abstract-Keyword);
`icon` wird immer "" gesetzt. Für Editor-Builds schlicht den Editor
einmal öffnen statt dieses Tools.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.join(ROOT, ".godot", "global_script_class_cache.cfg")

CLASS_RE = re.compile(r"^\s*class_name\s+([A-Za-z_]\w*)", re.MULTILINE)
EXTENDS_RE = re.compile(r"^\s*extends\s+([A-Za-z_]\w*)", re.MULTILINE)
TOOL_RE = re.compile(r"^\s*@tool", re.MULTILINE)
ABSTRACT_RE = re.compile(r"^\s*abstract\s+class_name\s+", re.MULTILINE)


def main() -> int:
    entries = []
    for dirpath, _dirs, files in os.walk(ROOT):
        if ".git" in dirpath or ".godot" in dirpath or ".cache" in dirpath:
            continue
        for name in sorted(files):
            if not name.endswith(".gd"):
                continue
            full = os.path.join(dirpath, name)
            try:
                src = open(full, "r", encoding="utf-8").read()
            except OSError:
                continue
            m = CLASS_RE.search(src)
            if not m:
                continue
            cls = m.group(1)
            ex = EXTENDS_RE.search(src)
            base = ex.group(1) if ex else "RefCounted"
            rel = os.path.relpath(full, ROOT).replace(os.sep, "/")
            entries.append({
                "base": base,
                "class": cls,
                "icon": "",
                "is_abstract": bool(ABSTRACT_RE.search(src)),
                "is_tool": bool(TOOL_RE.search(src)),
                "language": "GDScript",
                "path": "res://" + rel,
            })

    entries.sort(key=lambda e: e["path"])
    body = ", ".join(
        '{ "base": &"%s", "class": &"%s", "icon": "", "is_abstract": %s, '
        '"is_tool": %s, "language": "GDScript", "path": "%s" }' % (
            e["base"], e["class"],
            "true" if e["is_abstract"] else "false",
            "true" if e["is_tool"] else "false",
            e["path"],
        )
        for e in entries
    )
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    with open(CACHE, "w", encoding="utf-8") as f:
        f.write("list=[%s]\n" % body)
    print("[regen_class_cache] %d Einträge -> %s" % (len(entries), CACHE))
    return 0


if __name__ == "__main__":
    sys.exit(main())
