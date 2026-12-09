#!/usr/bin/env python3
"""Check texture dimension caps and file-level provenance coverage."""
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[1]
TEXTURES = ROOT / "assets" / "textures"
REGISTER = TEXTURES / "CREDITS_AND_LICENSES.md"


def png_size(path: Path) -> tuple[int, int]:
    with path.open("rb") as fh:
        header = fh.read(24)
    if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid or truncated PNG header")
    return struct.unpack(">II", header[16:24])


def cap_for(path: Path) -> int:
    rel = path.relative_to(TEXTURES).as_posix()
    if rel.startswith("shared/roads/"):
        return 1024
    if rel.startswith("shared/buildings/"):
        return 1024
    if rel.startswith(("shared/vehicles/", "shared/props/")):
        return 512
    # Existing PBR and root maps have stricter 512² maximums.
    return 512


def main() -> int:
    errors: list[str] = []
    if not REGISTER.is_file():
        print(f"FAIL: missing provenance register: {REGISTER.relative_to(ROOT)}")
        return 1
    register = REGISTER.read_text(encoding="utf-8")
    files = sorted(TEXTURES.rglob("*.png"))
    if not files:
        errors.append("no PNG texture files found")
    for path in files:
        rel = path.relative_to(TEXTURES).as_posix()
        provenance_row = next(
            (line for line in register.splitlines() if line.startswith(f"| `{rel}` |")),
            None,
        )
        if provenance_row is None:
            errors.append(f"{rel}: missing filename entry in CREDITS_AND_LICENSES.md")
        else:
            cells = [cell.strip() for cell in provenance_row.strip().strip("|").split("|")]
            if len(cells) != 4 or any(not cell for cell in cells[1:]):
                errors.append(f"{rel}: provenance row must include source, license, and purpose")
        try:
            width, height = png_size(path)
        except (OSError, ValueError) as exc:
            errors.append(f"{rel}: {exc}")
            continue
        cap = cap_for(path)
        if width > cap or height > cap:
            errors.append(f"{rel}: {width}x{height} exceeds {cap}x{cap} cap")
    if errors:
        print("Shared texture audit FAILED:")
        for error in errors:
            print(f" - {error}")
        return 1
    print(f"Shared texture audit OK: {len(files)} PNGs have provenance entries and meet size caps.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
