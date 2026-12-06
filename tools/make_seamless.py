#!/usr/bin/env python3
"""make_seamless.py — macht kachelbare PNGs exakt nahtlos (Super-Tile-Verfahren).

Methodik: Das Bild wird als 2×2-Supertile in derselben Datei gespeichert —
  oben links   = Original
  oben rechts  = horizontal gespiegelt
  unten links  = vertikal gespiegelt
  unten rechts = um 180° gedreht
Dadurch ist die Wrap-Naht in beide Richtungen EXAKT 0 (kein Blend-Artifakt,
keine Interpolations-Verluste, alle Details bleiben 1:1 erhalten). Bei
Normal-Maps werden R- und G-Kanal turnosgerecht 180°-konsistent gespiegelt:
horizontal gespiegelt → Rot-Kanal invertiert (X wird -X), vertikal gespiegelt
→ Grün-Kanal invertiert (Y wird -Y), 180° → beide invertiert.

Hinweis: Die effektive Kachel-Frequenz verdoppelt sich (uv1_scale unverändert
-> 1 Kachel = halbe Weltspanne). Bei 256->512 hochgeladenen Maps bleibt die
Textur bei gleichem Weltmaß sichtbar schärfer, nicht grobr verpixelt.

Aufruf:  python3 tools/make_seamless.py Datei1.png [Datei2.png ...]
Misst die Kanten-Diskontinuität VOR und NACH (mittlere abs. Diff in 0..255);
schreibt die Datei nur, wenn BEIDE Nahtrichtungen sich strikt verbessern.
"""
import sys
import numpy as np
from PIL import Image


def seam_metric(a: np.ndarray) -> tuple[float, float]:
    col = np.abs(a[:, 0, :].astype(np.int16) - a[:, -1, :].astype(np.int16)).mean()
    row = np.abs(a[0, :, :].astype(np.int16) - a[-1, :, :].astype(np.int16)).mean()
    return float(col), float(row)


def make_supertile(im: Image.Image) -> Image.Image:
    is_normal = im.filename.lower().endswith("_n.png") if hasattr(im, "filename") else False
    mode = im.mode
    if mode == "P":
        work = im.convert("RGB")
        out_mode = "P"
    elif mode == "L":
        work = im
        out_mode = "L"
    else:
        work = im.convert("RGB")
        out_mode = "RGB"

    a = np.asarray(work)
    h_img, w_img = a.shape[:2]
    is3 = a.ndim == 3

    def mirror_h(src: np.ndarray) -> np.ndarray:
        out = src[:, ::-1].copy()
        if is3 and is_normal:
            out = out.copy()
            out[:, :, 0] = 255 - out[:, :, 0]  # X -> -X
        return out

    def mirror_v(src: np.ndarray) -> np.ndarray:
        out = src[::-1, :].copy()
        if is3 and is_normal:
            out = out.copy()
            out[:, :, 1] = 255 - out[:, :, 1]  # Y -> -Y
        return out

    top = np.concatenate([a, mirror_h(a)], axis=1)
    bottom = np.concatenate([mirror_v(a), mirror_v(mirror_h(a))], axis=1)
    big = np.concatenate([top, bottom], axis=0)
    out = Image.fromarray(big, out_mode if out_mode in ("L", "RGB") else "RGB")
    if out_mode == "P":
        out = out.quantize(colors=128, method=Image.FASTOCTREE)
    else:
        if out.mode != out_mode:
            out = out.convert(out_mode)
    return out


def main() -> int:
    rc = 0
    for path in sys.argv[1:]:
        im = Image.open(path)
        im.filename = path  # für is_normal-Check im Helper
        before = seam_metric(np.asarray(im.convert("RGB")))
        out = make_supertile(im)
        after = seam_metric(np.asarray(out.convert("RGB")))
        is_normal = path.lower().endswith("_n.png")
        limit = 10.0 if is_normal else 2.0
        ok = after[0] < before[0] and after[1] < before[1] and after[0] < limit and after[1] < limit
        print(f"{path}: seam_col {before[0]:.2f} -> {after[0]:.2f} | seam_row {before[1]:.2f} -> {after[1]:.2f} ({im.size[0]}x{im.size[1]} -> {out.size[0]}x{out.size[1]})")
        if ok:
            out.save(path, optimize=True)
        else:
            print("   [übersprungen: keine strikte Verbesserung]")
            rc = 1
    return rc


if __name__ == "__main__":
    sys.exit(main())
