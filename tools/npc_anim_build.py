#!/usr/bin/env python3
"""Phase 88 — Generator der NPC-Animationsbibliothek.

Einzige Quelle der Wahrheit fuer Posen und Clips. Erzeugt
`scripts/npc/anim_pose_lib.gd` (reine Daten, keine Logik) und prueft die
Daten dabei:

  * jede Pose ist vollstaendig und symmetrisch aufgebaut (Seiten werden
    automatisch gespiegelt, wenn nur die linke Seite angegeben ist),
  * jeder Clip verweist nur auf existierende Posen, Zeiten sind streng
    steigend, Dauerlaeufer schliessen den Loop (letzter Key = erster),
  * Richtungen sind nicht null, Winkel liegen im Bereich +-180 Grad,
  * Masken und Ereignisse verweisen auf gueltige Ziele.

Aufruf:
    python3 tools/npc_anim_build.py            # schreibt die .gd-Datei
    python3 tools/npc_anim_build.py --check    # nur pruefen

Koordinaten (Modellraum der Scitizia-Figuren): +X = links, +Y = oben,
+Z = vorn. Euler-Winkel sind [pitch, yaw, roll] in Grad:
    pitch + = nach vorn beugen, yaw + = nach links drehen,
    roll  + = nach rechts neigen.
Glieder werden ueber RICHTUNGEN beschrieben (Oberarm/Unterarm bzw.
Oberschenkel/Unterschenkel im Brust- bzw. Beckenrahmen), nicht ueber
Euler-Winkel — so sind Posen unabhaengig von den lokalen Knochenachsen.
"""
import os
import sys

REF_HIP_Y = 0.958   # Beckenhoehe der Referenzfigur (cody.glb) in Metern

# key, GLB-Knochenname, Eltern-Key
BONES = [
    ("hips", "Quadril", None),
    ("spine", "Coluna", "hips"),
    ("chest", "Peito", "spine"),
    ("neck", "Pescoco", "chest"),
    ("head", "Cabeca", "neck"),
    ("sh_l", "Ombro_E", "chest"),
    ("arm_l", "Braco_E", "sh_l"),
    ("forearm_l", "Antebraco_E", "arm_l"),
    ("hand_l", "Mao_E", "forearm_l"),
    ("sh_r", "Ombro_D", "chest"),
    ("arm_r", "Braco_D", "sh_r"),
    ("forearm_r", "Antebraco_D", "arm_r"),
    ("hand_r", "Mao_D", "forearm_r"),
    ("thigh_l", "Coxa_E", "hips"),
    ("shin_l", "Canela_E", "thigh_l"),
    ("foot_l", "Pe_E", "shin_l"),
    ("thigh_r", "Coxa_D", "hips"),
    ("shin_r", "Canela_D", "thigh_r"),
    ("foot_r", "Pe_D", "shin_r"),
]
BONE_KEYS = [b[0] for b in BONES]
BONE_NAMES = [b[1] for b in BONES]
BONE_PARENT = [BONE_KEYS.index(b[2]) if b[2] is not None else -1 for b in BONES]
# Knochen, deren Ruhe-Richtung aus dem Kindgelenk berechnet wird
DIR_CHILD = {
    "arm_l": "forearm_l", "forearm_l": "hand_l",
    "arm_r": "forearm_r", "forearm_r": "hand_r",
    "thigh_l": "shin_l", "shin_l": "foot_l",
    "thigh_r": "shin_r", "shin_r": "foot_r",
}
EULER_KEYS = ["hips", "spine", "chest", "neck", "head", "sh_l", "sh_r", "hand_l", "hand_r"]
SIDE_PAIRS = [("sh_l", "sh_r"), ("arm_l", "arm_r"), ("hand_l", "hand_r"),
              ("leg_l", "leg_r"), ("foot_l", "foot_r")]

POSES = {}
CLIPS = {}


# ------------------------------------------------------------
# Hilfen
# ------------------------------------------------------------

def _mirror_euler(e):
    return (e[0], -e[1], -e[2])


def _mirror_dir(d):
    return (-d[0], d[1], d[2])


def _mirror_limb(a):
    """Glieder sind flache 6er-Tupel (oben xyz, unten xyz)."""
    return (-a[0], a[1], a[2], -a[3], a[4], a[5])


def _mirror_value(key, v):
    if key == "root":
        return (-v[0], v[1], v[2])
    if key == "foot_l" or key == "foot_r":
        return v if isinstance(v, str) else _mirror_euler(v)
    if key.startswith("leg_"):
        return _mirror_limb(v)
    if key.startswith("arm_"):
        return _mirror_limb(v)
    return _mirror_euler(v)


def _side_key(key, side):
    """arm_l -> (arm_l, arm_r) fuer die linke Seite, sonst umgekehrt."""
    if key.endswith("_l"):
        return key, key[:-2] + "_r"
    if key.endswith("_r"):
        return key[:-2] + "_l", key
    return key, key


def pose(name, base="stand", **kw):
    """Pose anlegen. `base` liefert die nicht angegebenen Knochen.

    Wird nur die linke Seite (_l) angegeben, spiegelt der Generator die
    rechte automatisch. `_r` explizit angeben fuer asymmetrische Posen.
    """
    if name in POSES:
        raise ValueError("Pose doppelt: " + name)
    src = {}
    if base is not None:
        if base not in POSES:
            raise ValueError("Basis-Pose fehlt: " + base)
        src = dict(POSES[base])
    for key, val in kw.items():
        if key not in ("root", "foot_l", "foot_r") and key not in EULER_KEYS \
                and not key.startswith("arm_") and not key.startswith("leg_"):
            raise ValueError("Unbekannter Pose-Schluessel %s in %s" % (key, name))
        src[key] = tuple(val) if not isinstance(val, str) else val
    # Seiten spiegeln
    for lk, rk in SIDE_PAIRS:
        if lk in kw and rk not in kw:
            src[rk] = _mirror_value(lk, src[lk])
        elif rk in kw and lk not in kw and lk in src:
            pass
    POSES[name] = src
    return name


def mirror_pose(name, new_name):
    """Gespiegelte Kopie (links <-> rechts, inkl. Becken/Wirbelsaeule)."""
    src = POSES[name]
    out = {}
    for key, val in src.items():
        mk = _side_key(key, "l")[1] if key.endswith("_l") else (
            _side_key(key, "r")[0] if key.endswith("_r") else key)
        out[mk] = _mirror_value(key, val)
    POSES[new_name] = out
    return new_name


def pose2(name, **kw):
    """Leicht variierte zweite Pose (fuer Dauerlaeufer mit Bewegung)."""
    return pose(name + "_2", base=name, **kw)


def clip(name, cat, keys, loop=False, mask="full", events=None):
    if name in CLIPS:
        raise ValueError("Clip doppelt: " + name)
    norm = []
    for k in keys:
        if len(k) == 2:
            norm.append((float(k[0]), k[1], "smooth"))
        else:
            norm.append((float(k[0]), k[1], k[2]))
    CLIPS[name] = {
        "cat": cat, "loop": loop, "mask": mask, "keys": norm,
        "events": dict(events or {}),
    }
    return name


def mirror_clip(name, new_name):
    """Clip spiegeln: Posen werden gespiegelt, Zeiten bleiben."""
    src = CLIPS[name]
    keys = []
    for t, p, e in src["keys"]:
        if p not in POSES:
            raise ValueError("Pose fehlt: " + p)
        mp = p + "_m"
        if mp not in POSES:
            mirror_pose(p, mp)
        keys.append((t, mp, e))
    CLIPS[new_name] = {"cat": src["cat"], "loop": src["loop"], "mask": src["mask"],
                       "keys": keys, "events": dict(src["events"])}
    return new_name


# ------------------------------------------------------------
# Masken
# ------------------------------------------------------------

def _mask(groups):
    out = {}
    for keys, w in groups:
        for k in keys:
            out[k] = w
    return out


ALL = BONE_KEYS
UPPER = ["spine", "chest", "neck", "head", "sh_l", "arm_l", "forearm_l", "hand_l",
         "sh_r", "arm_r", "forearm_r", "hand_r"]
ARMS = ["sh_l", "arm_l", "forearm_l", "hand_l", "sh_r", "arm_r", "forearm_r", "hand_r"]
HEAD = ["neck", "head"]
LOWER = ["hips", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
MASKS = {
    "full": _mask([(ALL, 1.0)]) | {"root": 1.0},
    "upper": _mask([(["spine"], 0.6), (["chest"], 0.8), (HEAD, 1.0), (ARMS, 1.0)]),
    "upper_no_head": _mask([(["spine"], 0.6), (["chest"], 0.8), (ARMS, 1.0)]),
    "arms": _mask([(ARMS, 1.0)]),
    "head": _mask([(HEAD, 1.0)]),
    "torso": _mask([(["spine", "chest"], 1.0)]),
    "lower": _mask([(LOWER, 1.0)]) | {"root": 1.0},
}

# ------------------------------------------------------------
# Posen
# ------------------------------------------------------------

STAND_ARM = (0.16, -1.0, -0.04, 0.10, -1.0, 0.16)
STAND_LEG = (0.05, -1.0, 0.03, 0.03, -1.0, -0.05)

# --- Grundhaltung -----------------------------------------------------
pose("stand", base=None, arm_l=STAND_ARM, leg_l=STAND_LEG, foot_l="flat")
pose("breath", chest=(1.6, 0, 0), sh_l=(0, 0, 2.0))
pose("stand_relaxed", hips=(0, 0, 1.5), chest=(-1.5, 0, -1.0), head=(0, 4, 0),
     arm_l=(0.20, -1.0, -0.08, 0.14, -1.0, 0.10), leg_l=(0.08, -1.0, 0.04, 0.05, -1.0, -0.06))

# --- Idle -------------------------------------------------------------
pose("crossed_1", hips=(0, -4, 0), chest=(-2, -2, 0), head=(2, -5, 0),
     arm_l=(0.22, -0.80, 0.52, -0.92, 0.30, 0.38), arm_r=(-0.22, -0.80, 0.52, 0.92, 0.10, 0.34))
pose2("crossed_1", hips=(0, -3, 1.0), chest=(-1, -1, 0), head=(3, -3, 0),
      arm_l=(0.22, -0.80, 0.52, -0.92, 0.32, 0.38), arm_r=(-0.22, -0.80, 0.52, 0.92, 0.12, 0.34))
pose("hips_1", arm_l=(0.55, -0.75, -0.25, -0.60, -0.76, 0.24), chest=(-3, 0, 0), head=(0, 6, 0), hips=(0, 0, -1.5))
pose2("hips_1", chest=(-4, 2, 0), head=(-2, 4, 0), hips=(0, 2, -1.0))
pose("pockets_1", arm_l=(0.20, -0.98, -0.12, -0.25, -0.90, 0.36), chest=(1, 0, 0), head=(4, 0, 0))
pose2("pockets_1", chest=(2, 0, 0.8), head=(5, -3, 0))
# Handy in der rechten Hand
pose("phone_1", neck=(10, -4, 0), head=(20, -6, 0), chest=(4, 0, 0),
     arm_r=(-0.20, -0.82, 0.50, 0.42, 0.78, 0.46), arm_l=(0.22, -0.92, 0.18, -0.10, -0.80, 0.55))
pose2("phone_1", neck=(8, -3, 0), head=(16, -5, 0), chest=(3, 0, 0),
      arm_r=(-0.20, -0.82, 0.50, 0.42, 0.80, 0.44))
pose("phone_up", neck=(0, 0, 0), head=(-2, 8, 0), chest=(0, 0, 0),
     arm_r=(-0.22, -0.85, 0.42, 0.40, 0.70, 0.50), arm_l=(0.22, -0.92, 0.18, -0.10, -0.80, 0.55))
# Rauchen (rechte Hand)
pose("smoke_low", arm_r=(-0.25, -0.85, 0.35, 0.35, 0.55, 0.75), head=(0, 6, 0))
pose("smoke_mouth", neck=(-4, 0, 0), head=(-6, -3, 0), chest=(-2, 0, 0),
     arm_r=(-0.25, -0.45, 0.85, 0.45, 0.85, 0.15))
# Trinken (rechte Hand)
pose("drink_low", arm_r=(-0.25, -0.85, 0.35, 0.35, 0.50, 0.78))
pose("drink_mouth", neck=(-8, 0, 0), head=(-14, 0, 0), chest=(-4, 0, 0),
     arm_r=(-0.20, -0.35, 0.90, 0.35, 0.90, 0.10), hand_r=(-25, 0, 0))
# Strecken
pose("stretch_1", chest=(-9, 0, 0), hips=(-3, 0, 0), head=(-8, 0, 0), sh_l=(0, 0, 8),
     arm_l=(0.35, 0.90, 0.15, -0.25, 0.95, -0.10), leg_l=(0.08, -1.0, 0.02, 0.05, -1.0, -0.03))
pose2("stretch_1", chest=(-11, 0, 0), hips=(-4, 0, 0), head=(-10, 3, 0), sh_l=(0, 0, 9),
      arm_l=(0.38, 0.90, 0.10, -0.30, 0.94, -0.12))
# Umsehen (nur Kopf/Hals — Maske head)
pose("look_l", neck=(0, 18, 0), head=(-2, 38, 0))
pose("look_r", neck=(0, -18, 0), head=(-2, -38, 0))
pose("look_up", neck=(-8, 0, 0), head=(-14, 0, 0))
# Gewicht verlagern
pose("shift_l", root=(0.035, 0, 0), hips=(0, 0, 4), chest=(0, 0, -3), head=(0, 0, -2),
     leg_l=(0.02, -1.0, -0.02, 0.01, -1.0, -0.03), leg_r=(-0.08, -0.97, 0.22, -0.02, -0.97, -0.24))
mirror_pose("shift_l", "shift_r")
# Muede (Haende auf den Oberschenkeln)
pose("tired_1", root=(0, -0.06, 0), spine=(28, 0, 0), chest=(20, 0, 0), neck=(10, 0, 0), head=(14, 0, 0),
     arm_l=(0.05, -0.85, 0.50, 0.0, -0.92, 0.38), leg_l=(0.10, -0.96, 0.20, 0.05, -0.97, -0.18))
pose2("tired_1", root=(0, -0.075, 0), spine=(30, 0, 0), chest=(22, 0, 0), head=(16, 0, 0),
      leg_l=(0.10, -0.96, 0.22, 0.05, -0.97, -0.20))
# An die Wand lehnen (Ruecken zur Wand, rechter Fuss angestellt)
pose("lean_wall", root=(0, 0, -0.05), hips=(-4, 0, 0), spine=(-3, 0, 0), chest=(-5, 0, 0), neck=(4, 0, 0), head=(6, 8, 0),
     arm_l=(0.22, -0.80, 0.50, -0.92, 0.30, 0.34), arm_r=(-0.22, -0.80, 0.50, 0.92, 0.12, 0.30),
     leg_l=(0.06, -1.0, 0.02, 0.04, -1.0, -0.03),
     leg_r=(-0.05, -0.72, 0.68, 0.0, -0.80, -0.60), foot_r=(25, 0, 0))
pose2("lean_wall", chest=(-6, 0, 0), head=(5, -8, 0))
# Bettler stehend (Becher in beiden Haenden)
pose("beg_stand", chest=(8, 0, 0), neck=(6, 0, 0), head=(10, 0, 0),
     arm_l=(0.10, -0.80, 0.60, -0.45, -0.05, 0.90))
pose2("beg_stand", chest=(9, 0, 0), head=(9, 10, 0))
# Haende hinter dem Ruecken
pose("hands_back", chest=(-3, 0, 0), head=(0, 0, 0),
     arm_l=(0.12, -0.95, -0.30, -0.50, -0.55, -0.50))
pose2("hands_back", chest=(-4, 0, 0), head=(-2, 6, 0))
# Auf die Uhr schauen (links)
pose("watch_1", neck=(8, 8, 0), head=(18, 12, 0), arm_l=(0.25, -0.75, 0.60, -0.85, 0.30, 0.45))
pose2("watch_1", head=(20, 14, 0), arm_l=(0.25, -0.75, 0.60, -0.85, 0.32, 0.43))
# Weinen
pose("cry_1", chest=(12, 0, 0), neck=(10, 0, 0), head=(24, 0, 0),
     arm_l=(0.30, -0.40, 0.85, -0.45, 0.88, 0.05))
pose2("cry_1", chest=(16, 0, 0), head=(27, 0, 0))
# Telefonieren (rechte Hand am Ohr)
pose("phone_call", head=(0, 0, 6), arm_r=(-0.30, -0.40, 0.85, 0.55, 0.82, -0.18))
pose2("phone_call", head=(3, -4, 6), chest=(2, 0, 0))
# Klatschen
pose("clap_1", arm_l=(0.25, -0.60, 0.75, -0.70, 0.35, 0.60))
pose("clap_2", arm_l=(0.30, -0.60, 0.72, -0.35, 0.35, 0.85))
# Verbeugen
pose("bow", spine=(30, 0, 0), chest=(15, 0, 0), neck=(5, 0, 0), head=(10, 0, 0))
# Tanzen
pose("dance_1", root=(0.04, -0.05, 0), hips=(0, 0, -6), chest=(0, 0, 5), head=(0, 0, -4),
     arm_l=(0.60, 0.60, 0.40, 0.30, 0.90, 0.20), arm_r=(-0.50, -0.60, 0.50, -0.30, 0.20, 0.90),
     leg_l=(0.12, -0.95, 0.25, 0.05, -0.95, -0.25))
pose("dance_2", root=(0, -0.02, 0),
     arm_l=(0.45, -0.40, 0.60, 0.10, 0.50, 0.85), arm_r=(-0.45, -0.40, 0.60, -0.10, 0.50, 0.85),
     leg_l=(0.08, -0.97, 0.16, 0.04, -0.97, -0.16))
mirror_pose("dance_1", "dance_3")

# --- Sprechen / Soziales (Maske upper) --------------------------------
pose("talk_calm_1", head=(0, 4, 3), arm_r=(-0.25, -0.85, 0.45, 0.15, -0.25, 0.95))
pose("talk_calm_2", head=(2, -3, -2),
     arm_l=(0.25, -0.85, 0.40, -0.35, -0.15, 0.92), arm_r=(-0.25, -0.85, 0.40, 0.35, -0.15, 0.92))
pose("talk_calm_3", head=(-2, 5, 0), chest=(0, 3, 0), arm_r=(-0.30, -0.60, 0.75, 0.10, 0.55, 0.85))
pose("talk_angry_1", chest=(8, 0, 0), head=(-5, 0, 0), arm_l=(0.75, -0.25, 0.60, 0.55, 0.35, 0.75))
pose("talk_angry_2", chest=(10, -6, 0), head=(2, 6, 0),
     arm_r=(-0.20, -0.30, 0.93, -0.05, -0.10, 1.0), arm_l=(0.35, -0.90, 0.10, 0.10, -0.30, 0.95))
pose("talk_explain_1", head=(0, 0, 2), arm_l=(0.50, -0.65, 0.55, 0.45, 0.05, 0.90))
pose("talk_explain_2", head=(-3, 3, 0), chest=(-2, 0, 0), arm_l=(0.80, -0.45, 0.35, 0.75, -0.10, 0.65))
pose("listen_1", arm_l=(0.22, -0.80, 0.52, -0.92, 0.30, 0.38), arm_r=(-0.22, -0.80, 0.52, 0.92, 0.10, 0.34))
pose2("listen_1", head=(8, 0, 0), chest=(2, 0, 0))
pose("nod", neck=(6, 0, 0), head=(14, 0, 0), chest=(3, 0, 0))
pose("shrug", head=(-4, 0, 8), chest=(-2, 0, 0), sh_l=(0, 0, 12),
     arm_l=(0.45, -0.80, 0.25, 0.80, -0.25, 0.55))
pose("laugh_1", chest=(6, 0, 0), neck=(-6, 0, 0), head=(-12, 0, 0),
     arm_r=(-0.30, -0.85, 0.35, 0.75, -0.15, 0.60))
pose2("laugh_1", chest=(14, 0, 0), neck=(-4, 0, 0), head=(-8, 0, 0))
pose("point", chest=(2, 8, 0), head=(-3, 0, 0), arm_r=(-0.12, -0.08, 1.0, -0.04, 0.02, 1.0))
pose("facepalm", neck=(10, 0, 0), head=(22, 0, 0), chest=(6, 0, 0),
     arm_r=(-0.25, -0.35, 0.90, 0.45, 0.88, 0.05))
pose("handshake", chest=(4, 6, 0), arm_r=(-0.25, -0.55, 0.80, -0.05, -0.05, 1.0))
pose2("handshake", chest=(4, 6, 0), arm_r=(-0.25, -0.55, 0.80, -0.05, 0.06, 1.0))
pose("high_five", chest=(-2, 4, 0), head=(-6, 0, 0), arm_r=(-0.35, 0.45, 0.80, -0.10, 0.90, 0.40))
pose("wave_1", head=(0, 0, 4), arm_r=(-0.55, 0.70, 0.35, -0.20, 0.95, 0.15))
pose("wave_2", head=(0, 0, 4), arm_r=(-0.55, 0.70, 0.35, -0.78, 0.62, 0.15))

# --- Sitzen -----------------------------------------------------------
pose("sit_relaxed", chest=(-8, 0, 0), neck=(4, 0, 0), head=(4, 0, 0),
     arm_l=(0.20, -0.85, 0.45, -0.25, -0.55, 0.80))
pose2("sit_relaxed", chest=(-9, 0, 0), head=(2, 8, 0))
pose("sit_phone", neck=(10, -4, 0), head=(20, -6, 0), chest=(4, 0, 0),
     arm_r=(-0.20, -0.82, 0.50, 0.42, 0.78, 0.46), arm_l=(0.20, -0.85, 0.45, -0.25, -0.55, 0.80))
pose2("sit_phone", neck=(8, -3, 0), head=(16, -5, 0), chest=(3, 0, 0),
      arm_r=(-0.20, -0.82, 0.50, 0.42, 0.80, 0.44))
pose("sit_eat_1", arm_r=(-0.25, -0.80, 0.45, 0.35, 0.50, 0.78), head=(4, 0, 0))
pose("sit_eat_2", neck=(-3, 0, 0), head=(-4, 0, 0), arm_r=(-0.22, -0.40, 0.88, 0.42, 0.88, 0.10))
pose("sit_sleep_1", spine=(8, 0, 0), chest=(10, 0, 0), neck=(14, 0, 0), head=(30, 0, 6),
     arm_l=(0.22, -0.80, 0.52, -0.92, 0.30, 0.38), arm_r=(-0.22, -0.80, 0.52, 0.92, 0.10, 0.34))
pose2("sit_sleep_1", spine=(9, 0, 0), chest=(12, 0, 0), head=(33, 0, 6))
# Auf dem Boden sitzen (Knie angezogen) / Bettler sitzend (Schneidersitz)
pose("sit_bench_base", base=None, root=(0, -0.42, 0), hips=(-8, 0, 0), spine=(2, 0, 0), chest=(0, 0, 0),
     leg_l=(0.10, -0.42, 0.90, 0.05, -0.98, 0.16), foot_l="flat",
     arm_l=(0.20, -0.85, 0.45, -0.25, -0.55, 0.80))
pose2("sit_bench_base", root=(0, -0.43, 0), hips=(-9, 0, 0), leg_l=(0.12, -0.40, 0.91, 0.05, -0.98, 0.16))
pose("sit_ground", base=None, root=(0, -0.82, 0), hips=(-12, 0, 0), spine=(6, 0, 0), chest=(6, 0, 0),
     neck=(2, 0, 0), head=(4, 0, 0),
     leg_l=(0.12, 0.42, 0.90, -0.02, -0.88, 0.47), foot_l="flat",
     arm_l=(0.15, -0.65, 0.75, -0.15, -0.15, 0.97))
pose2("sit_ground", chest=(8, 0, 0), head=(8, 0, 0))
pose("beg_sit", base=None, root=(0, -0.84, 0), hips=(6, 0, 0), spine=(6, 0, 0), chest=(6, 0, 0),
     neck=(4, 0, 0), head=(8, 0, 0),
     leg_l=(0.80, 0.10, 0.60, -0.72, -0.12, 0.68), foot_l=(20, 0, 0),
     arm_l=(0.12, -0.55, 0.82, -0.30, 0.05, 0.95))
pose2("beg_sit", chest=(8, 0, 0), head=(10, 6, 0))

# --- Reaktionen -------------------------------------------------------
pose("hands_up_1", chest=(-5, 0, 0), head=(-4, 0, 0), root=(0, -0.03, 0),
     arm_l=(0.42, 0.60, 0.30, 0.12, 1.0, 0.08), leg_l=(0.08, -0.96, 0.14, 0.04, -0.96, -0.14))
pose2("hands_up_1", chest=(-7, 0, 0), head=(-5, 0, 0), root=(0, -0.04, 0),
      arm_l=(0.45, 0.58, 0.26, 0.20, 1.0, 0.02), leg_l=(0.08, -0.96, 0.16, 0.04, -0.96, -0.16))
pose("kneel", base=None, root=(0, -0.47, 0),
     leg_l=(0.10, -0.05, 1.0, 0.0, -1.0, 0.0), foot_l="flat",
     leg_r=(-0.06, -1.0, 0.10, 0.0, -0.08, -1.0), foot_r=(60, 0, 0),
     arm_l=(0.10, -0.80, 0.55, -0.20, -0.50, 0.85))
pose2("kneel", chest=(2, 0, 0), head=(2, 0, 0))
pose("kneel_hands_up", base="kneel", chest=(-4, 0, 0), head=(-4, 0, 0),
     arm_l=(0.42, 0.60, 0.30, 0.12, 1.0, 0.08))
pose2("kneel_hands_up", chest=(-6, 0, 0), arm_l=(0.45, 0.58, 0.26, 0.20, 1.0, 0.02))
pose("cower_1", root=(0, -0.40, 0), hips=(25, 0, 0), spine=(15, 0, 0), chest=(12, 0, 0),
     neck=(10, 0, 0), head=(22, 0, 0),
     leg_l=(0.16, -0.42, 0.89, -0.04, -0.92, -0.40),
     arm_l=(0.30, 0.80, 0.52, -0.55, 0.72, -0.25))
pose2("cower_1", root=(0, -0.34, 0), hips=(27, 0, 0), spine=(17, 0, 0), chest=(14, 0, 0), head=(25, 0, 0),
      arm_l=(0.32, 0.78, 0.50, -0.58, 0.70, -0.28))
pose("cower_stand_1", root=(0, -0.05, 0), hips=(6, 0, 0), spine=(8, 0, 0), chest=(12, 0, 0),
     neck=(8, 0, 0), head=(18, 0, 0),
     arm_l=(0.35, 0.55, 0.75, -0.60, 0.78, -0.15), leg_l=(0.10, -0.96, 0.20, 0.05, -0.97, -0.18))
pose2("cower_stand_1", root=(0, -0.06, 0), hips=(7, 0, 0), spine=(9, 0, 0), chest=(14, 0, 0), head=(20, 0, 0),
      arm_l=(0.36, 0.54, 0.74, -0.62, 0.76, -0.16), leg_l=(0.10, -0.96, 0.22, 0.05, -0.97, -0.20))
pose("panic_freeze", chest=(-8, 0, 0), neck=(-3, 0, 0), head=(-6, 0, 0), root=(0, -0.03, 0),
     arm_l=(0.30, -0.40, 0.75, -0.45, 0.88, -0.05), leg_l=(0.08, -0.96, 0.14, 0.04, -0.96, -0.14))
pose2("panic_freeze", chest=(-9, 0, 0), head=(-8, 0, 0), root=(0, -0.04, 0),
      arm_l=(0.31, -0.40, 0.74, -0.47, 0.87, -0.06))
pose("flinch_peak", root=(0, -0.07, 0), hips=(8, 0, 0), spine=(10, 0, 0), chest=(14, 0, 0),
     neck=(8, 0, 0), head=(16, 0, 0), sh_l=(0, 0, 10),
     arm_l=(0.40, -0.20, 0.90, -0.35, 0.90, 0.25), leg_l=(0.10, -0.95, 0.25, 0.04, -0.95, -0.28))
pose("hit_head_peak", root=(0, 0, -0.05), hips=(-3, 6, 0), spine=(-6, 4, 0), chest=(-10, 8, 0),
     neck=(-12, 8, 0), head=(-30, 26, 6),
     arm_l=(0.65, -0.35, 0.25, 0.75, 0.10, 0.45), leg_l=(0.06, -0.97, 0.10, 0.03, -0.97, -0.14))
pose("hit_head_mid", root=(0, -0.03, -0.02), chest=(8, 2, 0), neck=(4, 2, 0), head=(12, 6, 0),
     arm_l=(0.30, -0.90, 0.20, 0.20, -0.70, 0.60))
pose("hit_gut_peak", root=(0, -0.10, -0.06), hips=(10, 0, 0), spine=(30, 0, 0), chest=(22, 0, 0),
     neck=(8, 0, 0), head=(18, 0, 0),
     arm_l=(0.25, -0.70, 0.65, -0.85, -0.05, 0.50), leg_l=(0.10, -0.94, 0.30, 0.05, -0.94, -0.32))
pose("hit_gut_mid", root=(0, -0.05, -0.03), spine=(14, 0, 0), chest=(10, 0, 0), head=(8, 0, 0),
     arm_l=(0.22, -0.85, 0.45, -0.60, -0.30, 0.70), leg_l=(0.08, -0.96, 0.16, 0.04, -0.96, -0.18))
pose("hit_side_peak", root=(-0.05, 0, 0), spine=(0, 0, -16), chest=(0, 0, -12), neck=(0, 0, -6), head=(4, 0, -14),
     arm_r=(-0.70, 0.35, 0.30, -0.60, 0.70, 0.20), arm_l=(0.30, -0.85, 0.30, -0.50, -0.20, 0.80))
pose("hit_side_mid", root=(-0.02, 0, 0), spine=(0, 0, -6), chest=(0, 0, -4), head=(4, 0, -4),
     arm_r=(-0.40, -0.60, 0.30, -0.30, -0.10, 0.90), arm_l=(0.25, -0.88, 0.30, -0.40, -0.30, 0.80))
mirror_pose("hit_side_peak", "hit_side_peak_m")
mirror_pose("hit_side_mid", "hit_side_mid_m")
pose("stagger_1", root=(0, -0.04, -0.12), hips=(-6, 0, 0), chest=(-12, 6, 0), head=(-6, 0, 0),
     arm_l=(0.60, 0.30, 0.60, 0.50, 0.60, 0.50), arm_r=(-0.70, -0.30, 0.40, -0.80, 0.10, 0.50),
     leg_l=(0.08, -0.85, -0.45, 0.03, -0.80, -0.60), leg_r=(-0.06, -0.98, 0.10, -0.03, -0.98, -0.10))
pose("stagger_2", root=(0, -0.06, -0.22), hips=(4, 0, 0), chest=(8, -4, 0), head=(6, 0, 0),
     arm_l=(0.50, -0.50, 0.60, 0.40, 0.0, 0.80), arm_r=(-0.60, 0.20, 0.50, -0.50, 0.50, 0.60),
     leg_l=(0.06, -0.98, 0.08, 0.03, -0.98, -0.08), leg_r=(-0.08, -0.85, -0.45, -0.03, -0.80, -0.60))
# Niederschlag (ruecklings) + Aufstehen
pose("kd_back_air", base=None, root=(0, -0.18, -0.10), hips=(-38, 0, 0), spine=(-8, 0, 0), chest=(-8, 0, 0),
     neck=(10, 0, 0), head=(14, 0, 0),
     arm_l=(0.55, 0.30, 0.75, 0.35, 0.70, 0.60), leg_l=(0.10, -0.60, 0.75, 0.05, -0.90, 0.30), foot_l=(20, 0, 0))
pose("kd_back_lie", base=None, root=(0, -0.86, -0.35), hips=(-86, 0, 0), spine=(-3, 0, 0), chest=(-2, 0, 0),
     neck=(4, 0, 0), head=(8, 10, 0),
     arm_l=(0.90, -0.30, 0.10, 0.80, -0.50, 0.20), leg_l=(0.12, -0.97, 0.20, 0.08, -0.99, -0.05), foot_l=(30, 0, 0))
pose2("kd_back_lie", head=(10, 14, 0), arm_l=(0.92, -0.28, 0.08, 0.82, -0.48, 0.18))
pose("kd_sit_up", base=None, root=(0, -0.80, -0.25), hips=(-30, 0, 0), spine=(10, 0, 0), chest=(12, 0, 0),
     neck=(6, 0, 0), head=(6, 0, 0),
     arm_l=(0.30, -0.80, -0.45, 0.10, -0.95, -0.30), leg_l=(0.14, -0.30, 0.94, 0.06, -0.95, 0.30), foot_l="flat")
pose("kd_front_air", base=None, root=(0, -0.20, 0.12), hips=(40, 0, 0), spine=(6, 0, 0), chest=(6, 0, 0),
     neck=(-10, 0, 0), head=(-14, 0, 0),
     arm_l=(0.40, 0.60, 0.70, 0.25, 0.80, 0.55), leg_l=(0.10, -0.90, -0.40, 0.06, -0.80, -0.60), foot_l=(30, 0, 0))
pose("kd_front_lie", base=None, root=(0, -0.86, 0.30), hips=(86, 0, 0), spine=(2, 0, 0), chest=(2, 0, 0),
     neck=(-10, 20, 0), head=(-12, 50, 0),
     arm_l=(0.70, 0.65, 0.12, -0.10, 0.95, 0.10), leg_l=(0.10, -0.99, -0.05, 0.06, -0.99, -0.10), foot_l=(40, 0, 0))
pose2("kd_front_lie", head=(-12, 54, 0))

# --- Kampf -----------------------------------------------------------
GUARD_LEGS_L = (0.10, -0.90, 0.38, 0.04, -0.97, -0.22)
GUARD_LEGS_R = (-0.14, -0.92, -0.34, -0.06, -0.95, -0.28)
pose("guard_1", root=(0, -0.06, 0), hips=(0, -22, 0), chest=(2, -6, 0), neck=(0, 6, 0), head=(2, 24, 0),
     leg_l=GUARD_LEGS_L, leg_r=GUARD_LEGS_R,
     arm_l=(0.55, -0.50, 0.65, 0.05, 0.85, 0.50), arm_r=(-0.25, -0.80, 0.55, 0.25, 0.88, 0.40))
pose2("guard_1", root=(0, -0.075, 0), chest=(3, -6, 0),
      arm_l=(0.55, -0.52, 0.65, 0.05, 0.84, 0.52), arm_r=(-0.25, -0.82, 0.55, 0.25, 0.86, 0.42))
pose("punch_wind", root=(0, -0.07, -0.03), hips=(0, -30, 0), chest=(4, -14, 0), neck=(0, 10, 0), head=(4, 36, 0),
     leg_l=GUARD_LEGS_L, leg_r=GUARD_LEGS_R,
     arm_r=(-0.50, -0.45, -0.20, -0.10, 0.55, 0.80), arm_l=(0.50, -0.45, 0.72, 0.05, 0.80, 0.58))
pose("punch_hit", root=(0, -0.09, 0.12), hips=(4, 6, 0), chest=(6, 16, 0), neck=(0, -6, 0), head=(2, -16, 0),
     leg_l=(0.10, -0.88, 0.46, 0.04, -0.95, -0.30), leg_r=(-0.14, -0.90, -0.40, -0.06, -0.92, -0.36),
     arm_r=(-0.30, -0.06, 0.95, -0.33, 0.02, 0.94), arm_l=(0.45, -0.75, 0.30, 0.10, 0.85, 0.45))
pose("kick_chamber", root=(0, -0.03, 0), hips=(-4, -10, 0), chest=(-4, -4, 0), head=(2, 12, 0),
     leg_l=(0.06, -1.0, -0.04, 0.03, -1.0, -0.02), leg_r=(-0.08, 0.25, 0.95, 0.0, -0.85, -0.50), foot_r=(20, 0, 0),
     arm_l=(0.50, -0.60, 0.55, 0.20, 0.60, 0.75), arm_r=(-0.45, -0.75, 0.35, -0.10, 0.70, 0.70))
pose("kick_hit", root=(0, -0.02, 0.04), hips=(-10, -6, 0), chest=(-14, -4, 0), neck=(6, 0, 0), head=(8, 8, 0),
     leg_l=(0.06, -1.0, -0.06, 0.03, -1.0, -0.02), leg_r=(-0.06, 0.12, 1.0, -0.04, 0.02, 1.0), foot_r=(-20, 0, 0),
     arm_l=(0.50, -0.60, 0.50, 0.30, 0.20, 0.90), arm_r=(-0.60, -0.70, -0.10, -0.60, -0.40, 0.50))
pose("block", root=(0, -0.08, 0), hips=(4, -18, 0), chest=(10, -4, 0), neck=(6, 4, 0), head=(12, 16, 0),
     leg_l=(0.10, -0.90, 0.36, 0.04, -0.97, -0.20), leg_r=(-0.14, -0.92, -0.32, -0.06, -0.95, -0.26),
     arm_l=(0.32, -0.30, 0.90, -0.45, 0.85, 0.28), arm_r=(-0.32, -0.30, 0.90, 0.45, 0.85, 0.28))
pose2("block", root=(0, -0.09, 0), chest=(11, -4, 0))
pose("dodge_back", root=(0, -0.05, -0.18), hips=(-8, 0, 0), spine=(-8, 0, 0), chest=(-16, 0, 0),
     neck=(8, 0, 0), head=(10, 0, 0),
     arm_l=(0.70, -0.40, 0.40, 0.60, 0.10, 0.70),
     leg_l=(0.08, -0.90, 0.40, 0.04, -0.95, -0.25), leg_r=(-0.10, -0.92, -0.35, -0.05, -0.94, -0.30))
AIM_LEGS_L = (0.08, -0.97, 0.20, 0.03, -0.98, -0.15)
AIM_LEGS_R = (-0.12, -0.96, -0.18, -0.06, -0.98, -0.16)
pose("aim_pistol_1", root=(0, -0.03, 0), hips=(0, -12, 0), chest=(4, -4, 0), neck=(0, 4, 0), head=(2, 12, 0),
     leg_l=AIM_LEGS_L, leg_r=AIM_LEGS_R,
     arm_r=(-0.22, -0.12, 1.0, -0.02, 0.0, 1.0), arm_l=(0.12, -0.32, 0.94, -0.72, 0.10, 0.68))
pose2("aim_pistol_1", chest=(5, -4, 0), arm_r=(-0.22, -0.11, 1.0, -0.02, 0.01, 1.0))
pose("aim_rifle_1", root=(0, -0.05, 0), hips=(0, -24, 0), chest=(6, -8, 0), neck=(0, 8, 0), head=(4, 22, -6),
     leg_l=(0.10, -0.95, 0.28, 0.04, -0.97, -0.20), leg_r=(-0.14, -0.94, -0.26, -0.06, -0.96, -0.24),
     arm_r=(-0.45, -0.55, 0.70, 0.30, 0.35, 0.88), arm_l=(0.42, -0.35, 0.84, -0.15, 0.20, 0.97))
pose2("aim_rifle_1", chest=(7, -8, 0))
pose("reload_1", root=(0, -0.03, 0), hips=(0, -12, 0), chest=(6, -4, 0), head=(12, 10, 0),
     leg_l=AIM_LEGS_L, leg_r=AIM_LEGS_R,
     arm_r=(-0.30, -0.45, 0.84, 0.05, 0.05, 1.0), arm_l=(0.25, -0.90, 0.10, -0.30, -0.70, 0.65))
pose("reload_2", root=(0, -0.03, 0), hips=(0, -12, 0), chest=(5, -4, 0), head=(8, 10, 0),
     leg_l=AIM_LEGS_L, leg_r=AIM_LEGS_R,
     arm_r=(-0.30, -0.42, 0.86, 0.05, 0.08, 1.0), arm_l=(0.15, -0.40, 0.90, -0.70, 0.15, 0.70))
pose("throw_wind", root=(0, -0.04, -0.04), hips=(0, -28, 0), chest=(-6, -16, 0), neck=(0, 10, 0), head=(0, 32, 0),
     leg_l=(0.08, -0.94, 0.30, 0.04, -0.96, -0.20), leg_r=(-0.14, -0.92, -0.32, -0.06, -0.94, -0.28),
     arm_r=(-0.50, 0.50, -0.70, -0.20, 0.60, -0.75), arm_l=(0.35, -0.30, 0.88, 0.10, 0.40, 0.90))
pose("throw_release", root=(0, -0.06, 0.08), hips=(6, 10, 0), chest=(12, 18, 0), neck=(0, -6, 0), head=(0, -18, 0),
     leg_l=(0.08, -0.90, 0.42, 0.04, -0.94, -0.28), leg_r=(-0.14, -0.90, -0.38, -0.06, -0.92, -0.34),
     arm_r=(-0.10, 0.30, 0.95, -0.05, 0.25, 0.97), arm_l=(0.45, -0.80, 0.20, 0.20, -0.50, 0.80))
pose("throw_follow", root=(0, -0.08, 0.10), hips=(10, 14, 0), chest=(16, 20, 0), neck=(0, -8, 0), head=(4, -22, 0),
     leg_l=(0.08, -0.90, 0.42, 0.04, -0.94, -0.28), leg_r=(-0.14, -0.90, -0.38, -0.06, -0.92, -0.34),
     arm_r=(0.05, -0.50, 0.86, 0.20, -0.60, 0.77), arm_l=(0.45, -0.85, 0.10, 0.20, -0.60, 0.75))

# --- NPC-Lokomotion-Uebergaenge (upper-body overlays, native legs stay authoritative) ---
pose("start_walk_anticipate", chest=(4, 0, 0), head=(-2, 0, 0),
     arm_l=(0.24, -0.88, 0.16, 0.18, -0.82, 0.28))
pose("start_walk_drive", chest=(-5, 0, 0), head=(2, 0, 0),
     arm_l=(-0.12, -0.88, 0.42, 0.24, -0.70, 0.38))
pose("start_run_anticipate", chest=(8, 0, 0), head=(-4, 0, 0),
     arm_l=(0.32, -0.78, 0.32, -0.12, -0.66, 0.45))
pose("start_run_drive", chest=(-10, 0, 0), head=(4, 0, 0),
     arm_l=(-0.38, -0.70, 0.48, 0.28, -0.58, 0.54))
pose("stop_walk_brake", chest=(7, 0, 0), head=(-3, 0, 0),
     arm_l=(0.34, -0.78, 0.34, 0.20, -0.62, 0.44))
pose("stop_run_brake", chest=(12, 0, 0), head=(-5, 0, 0),
     arm_l=(0.42, -0.72, 0.42, 0.28, -0.55, 0.52))
pose("locomotion_settle", chest=(-2, 0, 0), head=(1, 0, 0),
     arm_l=(0.18, -0.96, 0.02, 0.12, -0.92, 0.12))

# --- Panik / Gehen (Overlays) ----------------------------------------
pose("run_panic_1", chest=(6, 0, 0), head=(-4, 0, 0),
     arm_l=(0.30, 0.45, 0.80, 0.10, 0.85, 0.50), arm_r=(-0.35, -0.75, -0.45, -0.30, -0.20, 0.90))
pose("run_panic_2", chest=(6, 0, 0), head=(-4, 0, 0),
     arm_l=(0.35, -0.75, -0.45, 0.30, -0.20, 0.90), arm_r=(-0.30, 0.45, 0.80, -0.10, 0.85, 0.50))
pose("run_look_back", neck=(0, -20, 0), head=(0, -45, 0), chest=(4, -10, 0))
pose("walk_phone", neck=(10, -4, 0), head=(20, -6, 0), chest=(4, 0, 0),
     arm_r=(-0.20, -0.82, 0.50, 0.42, 0.78, 0.46), arm_l=(0.18, -1.0, -0.02, 0.12, -1.0, 0.14))
pose("walk_pockets", arm_l=(0.20, -0.98, -0.12, -0.25, -0.90, 0.36))
pose("walk_crossed", arm_l=(0.22, -0.80, 0.52, -0.92, 0.30, 0.38), arm_r=(-0.22, -0.80, 0.52, 0.92, 0.10, 0.34))
pose("walk_smoke", arm_r=(-0.25, -0.85, 0.35, 0.35, 0.55, 0.75), arm_l=(0.18, -1.0, -0.02, 0.12, -1.0, 0.14))

# --- Polizei ---------------------------------------------------------
pose("police_halt", chest=(-2, 0, 0), head=(-3, 0, 0),
     arm_l=(0.12, -0.06, 1.0, 0.08, 0.06, 1.0), arm_r=(-0.35, -0.85, -0.25, 0.30, -0.65, 0.55))
pose2("police_halt", chest=(-3, 0, 0), head=(-4, 4, 0))
pose("police_radio", neck=(0, 6, -4), head=(4, 10, -6), chest=(2, 0, 0),
     arm_l=(0.30, -0.55, 0.75, -0.55, 0.80, 0.20), arm_r=(-0.35, -0.85, -0.25, 0.30, -0.65, 0.55))
pose2("police_radio", head=(6, 10, -6), chest=(3, 0, 0))
pose("arrest_suspect", spine=(6, 0, 0), chest=(8, 0, 0), neck=(8, 0, 0), head=(18, 0, 0),
     arm_l=(0.10, -0.95, -0.30, -0.50, -0.50, -0.55))
pose2("arrest_suspect", chest=(9, 0, 0), head=(20, 0, 0))
pose("cuffed_walk_1", chest=(6, 0, 0), head=(14, 0, 0), arm_l=(0.10, -0.95, -0.30, -0.50, -0.50, -0.55))
pose("cuffed_walk_2", chest=(7, 0, 1.5), head=(15, 0, 0), arm_l=(0.10, -0.95, -0.30, -0.52, -0.50, -0.55))
pose("search_1", root=(0, -0.25, 0), hips=(20, 0, 0), spine=(18, 0, 0), chest=(10, 0, 0), head=(-6, 0, 0),
     leg_l=(0.14, -0.70, 0.70, 0.05, -0.92, -0.38),
     arm_l=(0.15, -0.70, 0.70, -0.20, -0.50, 0.85), arm_r=(-0.10, -0.60, 0.80, 0.10, -0.35, 0.93))
pose2("search_1", root=(0, -0.27, 0), hips=(22, 0, 0), spine=(20, 0, 0), chest=(12, 0, 0), head=(-4, 0, 0),
      arm_l=(0.20, -0.75, 0.62, -0.35, -0.60, 0.72), arm_r=(-0.20, -0.72, 0.66, 0.30, -0.55, 0.78))

# --- Fahrzeug --------------------------------------------------------
pose("drive_1", base=None, root=(0, -0.42, 0), hips=(-14, 0, 0), spine=(6, 0, 0), chest=(4, 0, 0),
     neck=(2, 0, 0), head=(2, 0, 0),
     leg_l=(0.14, 0.10, 1.0, 0.03, -0.80, 0.60), foot_l=(-15, 0, 0),
     arm_l=(0.18, -0.50, 0.85, -0.22, 0.12, 0.97))
pose2("drive_1", arm_l=(0.18, -0.50, 0.85, -0.22, 0.26, 0.94))
pose("drive_bike_1", base=None, root=(0, -0.30, 0), hips=(12, 0, 0), spine=(10, 0, 0), chest=(6, 0, 0),
     neck=(-10, 0, 0), head=(-14, 0, 0),
     leg_l=(0.28, -0.25, 0.93, 0.02, -0.85, -0.52), foot_l=(10, 0, 0),
     arm_l=(0.25, -0.55, 0.80, -0.15, -0.10, 0.98))
pose2("drive_bike_1", chest=(7, 0, 0))
pose("sit_passenger_1", base=None, root=(0, -0.42, 0), hips=(-10, 0, 0), spine=(4, 0, 0), chest=(2, 0, 0),
     neck=(0, 10, 0), head=(2, 24, 0),
     leg_l=(0.14, 0.10, 1.0, 0.03, -0.80, 0.60), foot_l=(-15, 0, 0),
     arm_l=(0.12, -0.90, 0.40, -0.30, -0.45, 0.85))
pose2("sit_passenger_1", neck=(0, -10, 0), head=(2, -24, 0))
pose("enter_car_1", chest=(6, 0, 0), arm_r=(-0.80, -0.20, 0.55, -0.55, -0.30, 0.78),
     leg_l=(0.10, -0.95, 0.30, 0.05, -0.96, -0.25))
pose("enter_car_2", base="drive_1", root=(0, -0.30, 0), hips=(-6, 0, 0))

# --- Alltag / Arbeit -------------------------------------------------
pose("sweep_1", spine=(14, 0, 0), chest=(8, 6, 0), head=(-4, 0, 0),
     arm_r=(-0.30, -0.55, 0.75, 0.25, -0.10, 0.96), arm_l=(0.25, -0.80, 0.55, -0.45, -0.50, 0.74))
pose("sweep_2", spine=(14, 0, 0), chest=(10, -8, 0), head=(-4, 0, 0),
     arm_r=(-0.15, -0.55, 0.80, 0.05, -0.10, 0.99), arm_l=(0.35, -0.78, 0.50, -0.20, -0.50, 0.84))
pose("sweep_3", spine=(14, 0, 0), chest=(8, 12, 0), head=(-4, 0, 0),
     arm_r=(-0.40, -0.55, 0.70, 0.40, -0.10, 0.90), arm_l=(0.15, -0.80, 0.58, -0.60, -0.50, 0.62))
pose("warm_1", chest=(6, 0, 0), head=(-2, 0, 0), arm_l=(0.20, -0.35, 0.92, -0.12, 0.12, 0.98))
pose2("warm_1", chest=(7, 0, 0), arm_l=(0.20, -0.35, 0.92, -0.12, 0.18, 0.97))
pose("photo", head=(4, 0, 0), chest=(2, 0, 0), arm_l=(0.38, -0.15, 0.92, -0.55, 0.82, 0.15))
pose("pickup_1", root=(0, -0.38, 0), hips=(55, 0, 0), spine=(20, 0, 0), chest=(10, 0, 0),
     neck=(-15, 0, 0), head=(-20, 0, 0),
     leg_l=(0.12, -0.75, 0.65, 0.05, -0.92, -0.40),
     arm_r=(-0.05, -0.30, 0.95, 0.0, -0.10, 1.0), arm_l=(0.15, -0.60, 0.80, -0.10, -0.20, 0.97))
pose2("pickup_1", root=(0, -0.40, 0), hips=(58, 0, 0), arm_r=(-0.05, -0.20, 0.98, 0.0, 0.0, 1.0))
pose("loot_1", root=(0, -0.34, 0), hips=(20, 0, 0), spine=(15, 0, 0), chest=(8, 0, 0),
     neck=(4, 0, 0), head=(10, 0, 0),
     leg_l=(0.16, -0.42, 0.89, -0.04, -0.92, -0.40),
     arm_l=(0.15, -0.60, 0.78, -0.10, -0.45, 0.89), arm_r=(-0.10, -0.55, 0.83, 0.05, -0.40, 0.92))
pose2("loot_1", root=(0, -0.35, 0), hips=(22, 0, 0), spine=(16, 0, 0), chest=(9, 0, 0), head=(12, 6, 0),
      arm_l=(0.20, -0.65, 0.72, -0.30, -0.55, 0.78), arm_r=(-0.20, -0.62, 0.76, 0.25, -0.50, 0.83))
pose("pee_1", hips=(-4, 0, 0), chest=(6, 0, 0), neck=(6, 0, 0), head=(12, 0, 0),
     arm_r=(-0.12, -0.90, 0.40, 0.25, -0.60, 0.76), arm_l=(0.55, -0.75, -0.25, -0.60, -0.76, 0.24))
pose("pee_2", hips=(-4, 0, 0), chest=(6, 0, 0), neck=(0, 10, 0), head=(4, 30, 0),
     arm_r=(-0.12, -0.90, 0.40, 0.25, -0.60, 0.76), arm_l=(0.55, -0.75, -0.25, -0.60, -0.76, 0.24))
pose("vomit_1", root=(0, -0.12, 0), spine=(40, 0, 0), chest=(25, 0, 0), neck=(10, 0, 0), head=(20, 0, 0),
     leg_l=(0.10, -0.96, 0.20, 0.05, -0.97, -0.18),
     arm_l=(0.15, -0.75, 0.62, -0.05, -0.90, 0.42))
pose2("vomit_1", root=(0, -0.14, 0), spine=(44, 0, 0), chest=(30, 0, 0), head=(24, 0, 0),
      leg_l=(0.10, -0.96, 0.22, 0.05, -0.97, -0.20))
pose("drunk_1", root=(0.07, -0.02, 0), hips=(0, 0, 7), spine=(2, 0, -4), chest=(4, 0, -4),
     neck=(4, 0, 6), head=(6, 6, 8),
     arm_l=(0.35, -0.90, 0.10, 0.30, -0.85, 0.40), leg_l=(0.12, -0.97, 0.10, 0.06, -0.97, -0.12))
pose("drunk_2", root=(-0.05, -0.03, 0.03), hips=(2, 0, -5), spine=(4, 0, 3), chest=(6, 0, 3),
     neck=(4, 0, -5), head=(8, -8, -6),
     arm_l=(0.30, -0.92, 0.15, 0.35, -0.80, 0.45), leg_l=(0.14, -0.96, 0.14, 0.07, -0.96, -0.16))
pose("sedated_1", root=(0.03, -0.02, 0), hips=(0, 0, 3), chest=(6, 0, -3), neck=(6, 0, 4), head=(10, 4, 6),
     arm_l=(0.20, -0.98, 0.02, 0.16, -0.96, 0.20))
pose("sedated_2", root=(-0.03, -0.025, 0), hips=(0, 0, -3), chest=(7, 0, 3), neck=(6, 0, -4), head=(11, -4, -6),
     arm_l=(0.20, -0.98, 0.02, 0.16, -0.96, 0.20))
pose("surf_1", root=(0, -0.10, 0), hips=(4, 0, -6), spine=(4, 0, 4), chest=(2, 0, 6), head=(-2, 0, -2),
     leg_l=(0.22, -0.85, 0.45, 0.12, -0.90, -0.42),
     arm_l=(0.85, -0.25, 0.35, 0.75, 0.10, 0.60))
pose2("surf_1", root=(0, -0.12, 0), hips=(5, 0, 6), spine=(4, 0, -4), chest=(2, 0, -6), head=(-2, 0, 2),
      leg_l=(0.22, -0.84, 0.48, 0.12, -0.89, -0.45), arm_l=(0.80, -0.45, 0.30, 0.78, -0.30, 0.50))
pose("lassoed_1", root=(0, -0.03, 0), hips=(-6, 0, 0), spine=(-6, 0, 0), chest=(-8, 0, 0),
     neck=(6, 0, 0), head=(8, 0, 0),
     arm_l=(0.25, 0.55, -0.75, 0.10, 0.90, -0.40), leg_l=(0.08, -0.90, 0.35, 0.05, -0.95, -0.30))
pose2("lassoed_1", root=(0, -0.04, 0), hips=(-7, 0, 0), spine=(-7, 0, 0), chest=(-9, 0, 0), head=(9, 0, 0),
      arm_l=(0.27, 0.53, -0.75, 0.12, 0.90, -0.38), leg_l=(0.08, -0.90, 0.38, 0.05, -0.95, -0.33))
pose("fall_1", base=None, hips=(8, 0, 0), chest=(10, 0, 0), head=(-6, 0, 0),
     arm_l=(0.75, 0.45, 0.35, 0.55, 0.75, 0.30), leg_l=(0.15, -0.75, 0.60, 0.08, -0.90, -0.40), foot_l=(20, 0, 0))
pose("fall_2", base=None, hips=(10, 0, 0), chest=(12, 0, 0), head=(-8, 0, 0),
     arm_l=(0.85, 0.10, 0.30, 0.80, -0.20, 0.45), leg_l=(0.12, -0.85, 0.40, 0.08, -0.80, -0.55), foot_l=(20, 0, 0))
pose("land_peak", root=(0, -0.32, 0), hips=(30, 0, 0), spine=(12, 0, 0), chest=(8, 0, 0),
     neck=(-10, 0, 0), head=(-14, 0, 0),
     leg_l=(0.15, -0.60, 0.78, 0.05, -0.85, -0.52),
     arm_l=(0.60, -0.50, 0.50, 0.50, -0.10, 0.80))
pose("carry_box", chest=(2, 0, 0), arm_l=(0.20, -0.60, 0.78, -0.30, 0.05, 0.95))
pose2("carry_box", chest=(3, 0, 0), arm_l=(0.20, -0.60, 0.78, -0.30, 0.08, 0.95))

# ------------------------------------------------------------
# Clips
# ------------------------------------------------------------

# --- Idle -------------------------------------------------------------
clip("idle_stand", "idle", [(0, "stand"), (2.0, "breath"), (4.0, "stand")], loop=True)
clip("idle_crossed", "idle", [(0, "crossed_1"), (2.5, "crossed_1_2"), (5.0, "crossed_1")], loop=True)
clip("idle_hips", "idle", [(0, "hips_1"), (2.5, "hips_1_2"), (5.0, "hips_1")], loop=True)
clip("idle_pockets", "idle", [(0, "pockets_1"), (2.5, "pockets_1_2"), (5.0, "pockets_1")], loop=True)
clip("idle_phone", "idle", [(0, "phone_1"), (1.2, "phone_1_2"), (2.4, "phone_1"), (4.2, "phone_up"),
                            (5.4, "phone_1"), (7.0, "phone_1")], loop=True)
clip("idle_smoke", "idle", [(0, "smoke_low"), (1.0, "smoke_mouth"), (1.8, "smoke_mouth"),
                            (2.8, "smoke_low"), (7.0, "smoke_low")], loop=True)
clip("consume_smoke", "react", [(0, "smoke_low"), (0.55, "smoke_mouth"),
                                 (1.1, "smoke_mouth"), (1.7, "smoke_low")], mask="upper")
clip("idle_drink", "idle", [(0, "drink_low"), (0.8, "drink_mouth"), (1.8, "drink_mouth"),
                            (2.8, "drink_low"), (6.0, "drink_low")], loop=True)
# Player-only action: a short, non-looping upper-body drink gesture. Kept
# separate from idle_drink so NPC idle variants retain their looping behavior.
clip("consume_drink", "react", [(0, "drink_low"), (0.65, "drink_mouth"),
                                  (1.55, "drink_mouth"), (2.15, "drink_low")], mask="upper")
clip("idle_stretch", "idle", [(0, "stand"), (0.8, "stretch_1"), (1.6, "stretch_1_2"),
                              (2.2, "stretch_1"), (3.0, "stand")])
clip("idle_look_around", "idle", [(0, "stand"), (1.2, "look_l"), (1.8, "look_l"), (3.4, "look_r"),
                                  (4.0, "look_r"), (5.0, "look_up"), (6.0, "stand")], loop=True, mask="head")
clip("idle_shift", "idle", [(0, "stand"), (1.2, "shift_l"), (2.6, "shift_l"), (4.0, "shift_r"),
                            (5.2, "shift_r"), (6.0, "stand")], loop=True)
clip("idle_tired", "idle", [(0, "tired_1"), (1.2, "tired_1_2"), (2.4, "tired_1")], loop=True)
clip("idle_lean_wall", "idle", [(0, "lean_wall"), (2.5, "lean_wall_2"), (5.0, "lean_wall")], loop=True)
clip("idle_beg_stand", "idle", [(0, "beg_stand"), (2.0, "beg_stand_2"), (4.0, "beg_stand")], loop=True)
clip("idle_hands_back", "idle", [(0, "hands_back"), (2.5, "hands_back_2"), (5.0, "hands_back")], loop=True)
clip("idle_watch", "idle", [(0, "stand"), (1.0, "watch_1"), (1.6, "watch_1_2"), (2.2, "watch_1"),
                            (3.2, "stand"), (5.0, "stand")], loop=True, mask="upper")
clip("idle_cry", "idle", [(0, "cry_1"), (1.0, "cry_1_2"), (2.0, "cry_1")], loop=True)
clip("idle_phone_call", "idle", [(0, "phone_call"), (3.0, "phone_call_2"), (6.0, "phone_call")],
     loop=True, mask="upper")
clip("idle_clap", "idle", [(0, "clap_1"), (0.15, "clap_2"), (0.3, "clap_1"), (0.45, "clap_2"),
                           (0.6, "clap_1")], loop=True, mask="upper")
clip("idle_dance", "idle", [(0, "dance_1"), (0.4, "dance_2"), (0.8, "dance_3"), (1.2, "dance_2"),
                            (1.6, "dance_1")], loop=True)
clip("idle_bow", "idle", [(0, "stand"), (0.5, "bow"), (0.9, "bow"), (1.4, "stand")])
clip("idle_sit_ground", "idle", [(0, "sit_ground"), (2.5, "sit_ground_2"), (5.0, "sit_ground")], loop=True)
clip("idle_beg_sit", "idle", [(0, "beg_sit"), (2.0, "beg_sit_2"), (4.0, "beg_sit")], loop=True)

# --- Sprechen / Soziales ---------------------------------------------
clip("talk_calm", "talk", [(0, "stand"), (0.6, "talk_calm_1"), (1.6, "talk_calm_2"), (2.6, "talk_calm_3"),
                           (3.4, "talk_calm_1"), (4.0, "stand")], loop=True, mask="upper")
clip("talk_angry", "talk", [(0, "talk_angry_1"), (0.7, "talk_angry_2"), (1.4, "talk_angry_1"),
                            (2.1, "talk_angry_2"), (2.4, "talk_angry_1")], loop=True, mask="upper")
clip("talk_explain", "talk", [(0, "talk_explain_1"), (1.2, "talk_explain_2"), (2.4, "talk_explain_1"),
                              (3.2, "talk_explain_2"), (4.0, "talk_explain_1")], loop=True, mask="upper")
clip("listen", "talk", [(0, "listen_1"), (1.5, "listen_1_2"), (3.0, "listen_1")], loop=True, mask="upper")
clip("nod", "talk", [(0, "stand"), (0.3, "nod"), (0.6, "stand"), (0.8, "nod"), (1.0, "stand")], mask="head")
clip("shrug", "talk", [(0, "stand"), (0.4, "shrug"), (0.9, "shrug"), (1.4, "stand")], mask="upper")
clip("laugh", "talk", [(0, "laugh_1"), (0.5, "laugh_1_2"), (1.0, "laugh_1")], loop=True, mask="upper")
clip("point", "talk", [(0, "stand"), (0.3, "point"), (1.2, "point"), (1.6, "stand")], mask="upper")
clip("facepalm", "talk", [(0, "stand"), (0.4, "facepalm"), (1.5, "facepalm"), (2.0, "stand")], mask="upper")
clip("handshake", "talk", [(0, "stand"), (0.4, "handshake"), (0.8, "handshake_2"), (1.0, "handshake"),
                           (1.2, "handshake_2"), (1.8, "stand")], mask="upper")
clip("high_five", "talk", [(0, "stand"), (0.3, "high_five"), (0.5, "high_five"), (1.0, "stand")], mask="upper")
clip("wave", "talk", [(0, "wave_1"), (0.4, "wave_2"), (0.8, "wave_1"), (1.2, "wave_2"), (1.6, "wave_1")],
     loop=True, mask="upper")

# --- Sitzen (Overlays zur Basis-Pose „sentar“) ------------------------
clip("sit_bench", "sit", [(0, "sit_bench_base"), (2.5, "sit_bench_base_2"), (5.0, "sit_bench_base")],
     loop=True, mask="full")
clip("sit_relaxed", "sit", [(0, "sit_relaxed"), (2.5, "sit_relaxed_2"), (5.0, "sit_relaxed")],
     loop=True, mask="upper")
clip("sit_phone", "sit", [(0, "sit_phone"), (1.4, "sit_phone_2"), (2.8, "sit_phone"), (6.0, "sit_phone")],
     loop=True, mask="upper")
clip("sit_eat", "sit", [(0, "sit_eat_1"), (1.0, "sit_eat_2"), (1.6, "sit_eat_2"), (2.4, "sit_eat_1"),
                        (4.0, "sit_eat_1")], loop=True, mask="upper")
clip("sit_sleep", "sit", [(0, "sit_sleep_1"), (2.0, "sit_sleep_1_2"), (4.0, "sit_sleep_1")],
     loop=True, mask="upper")
clip("sit_talk", "sit", [(0, "sit_relaxed"), (0.8, "talk_calm_1"), (1.8, "talk_calm_2"),
                         (2.8, "talk_calm_3"), (4.0, "sit_relaxed")], loop=True, mask="upper")

# --- Reaktionen -------------------------------------------------------
clip("hands_up", "react", [(0, "hands_up_1"), (1.0, "hands_up_1_2"), (2.0, "hands_up_1")], loop=True)
clip("hands_up_kneel", "react", [(0, "kneel_hands_up"), (1.0, "kneel_hands_up_2"),
                                 (2.0, "kneel_hands_up")], loop=True)
clip("cower", "react", [(0, "cower_1"), (0.8, "cower_1_2"), (1.6, "cower_1")], loop=True)
clip("cower_stand", "react", [(0, "cower_stand_1"), (0.8, "cower_stand_1_2"), (1.6, "cower_stand_1")], loop=True)
clip("panic_freeze", "react", [(0, "panic_freeze"), (1.2, "panic_freeze_2"), (2.4, "panic_freeze")], loop=True)
clip("flinch", "react", [(0, "stand"), (0.1, "flinch_peak"), (0.2, "flinch_peak"), (0.45, "stand")])
clip("hit_head", "react", [(0, "stand"), (0.08, "hit_head_peak"), (0.3, "hit_head_mid"), (0.6, "stand")])
clip("hit_gut", "react", [(0, "stand"), (0.1, "hit_gut_peak"), (0.3, "hit_gut_peak"), (0.5, "hit_gut_mid"),
                          (0.7, "stand")])
clip("hit_side_r", "react", [(0, "stand"), (0.08, "hit_side_peak"), (0.28, "hit_side_mid"), (0.55, "stand")])
mirror_clip("hit_side_r", "hit_side_l")
clip("stagger_back", "react", [(0, "stand"), (0.2, "stagger_1"), (0.5, "stagger_2"), (0.9, "stand")])
clip("knockdown_back", "react", [(0, "stand"), (0.25, "kd_back_air"), (0.6, "kd_back_lie"),
                                 (1.0, "kd_back_lie_2")])
clip("knockdown_front", "react", [(0, "stand"), (0.25, "kd_front_air"), (0.6, "kd_front_lie"),
                                  (0.9, "kd_front_lie_2")])
clip("get_up", "react", [(0, "kd_back_lie"), (0.5, "kd_sit_up"), (1.0, "kneel"), (1.6, "stand")])
clip("kneel", "react", [(0, "kneel"), (2.0, "kneel_2"), (4.0, "kneel")], loop=True)
clip("kneel_hands_up", "react", [(0, "kneel_hands_up"), (1.0, "kneel_hands_up_2"),
                                 (2.0, "kneel_hands_up")], loop=True)

# --- Kampf -----------------------------------------------------------
clip("fight_guard", "combat", [(0, "guard_1"), (0.6, "guard_1_2"), (1.2, "guard_1")], loop=True, mask="upper")
clip("punch_r", "combat", [(0, "guard_1"), (0.1, "punch_wind"), (0.2, "punch_hit"), (0.3, "punch_hit"),
                           (0.5, "guard_1")], events={"hit": 0.2})
mirror_clip("punch_r", "punch_l")
clip("kick_r", "combat", [(0, "guard_1"), (0.15, "kick_chamber"), (0.28, "kick_hit"), (0.42, "kick_chamber"),
                          (0.65, "guard_1")], events={"hit": 0.28})
mirror_clip("kick_r", "kick_l")
clip("block", "combat", [(0, "block"), (0.4, "block_2"), (0.8, "block")], loop=True)
clip("dodge_back", "combat", [(0, "guard_1"), (0.15, "dodge_back"), (0.3, "dodge_back"), (0.5, "guard_1")])
clip("aim_pistol", "combat", [(0, "aim_pistol_1"), (1.2, "aim_pistol_1_2"), (2.4, "aim_pistol_1")], loop=True)
clip("aim_rifle", "combat", [(0, "aim_rifle_1"), (1.2, "aim_rifle_1_2"), (2.4, "aim_rifle_1")], loop=True)
clip("reload", "combat", [(0, "aim_pistol_1"), (0.3, "reload_1"), (0.9, "reload_2"), (1.4, "aim_pistol_1")],
     mask="upper", events={"mag": 0.9})
clip("throw", "combat", [(0, "stand"), (0.22, "throw_wind"), (0.38, "throw_release"), (0.5, "throw_follow"),
                         (0.7, "stand")], events={"release": 0.38})

# --- Panik / Gehen ---------------------------------------------------
clip("start_walk", "locomotion_transition", [(0, "start_walk_anticipate"),
     (0.18, "start_walk_drive"), (0.42, "locomotion_settle")], mask="upper")
clip("stop_walk", "locomotion_transition", [(0, "stop_walk_brake"),
     (0.22, "locomotion_settle"), (0.42, "stand")], mask="upper")
clip("start_run", "locomotion_transition", [(0, "start_run_anticipate"),
     (0.16, "start_run_drive"), (0.38, "locomotion_settle")], mask="upper")
clip("stop_run", "locomotion_transition", [(0, "stop_run_brake"),
     (0.24, "locomotion_settle"), (0.48, "stand")], mask="upper")
clip("run_panic", "panic", [(0, "run_panic_1"), (0.3335, "run_panic_2"), (0.667, "run_panic_1")],
     loop=True, mask="upper")
clip("run_look_back", "panic", [(0, "stand"), (0.3, "run_look_back"), (0.9, "run_look_back"), (1.2, "stand")],
     mask="head")
clip("walk_phone", "walk", [(0, "walk_phone")], loop=True, mask="upper")
clip("walk_pockets", "walk", [(0, "walk_pockets")], loop=True, mask="upper")
clip("walk_crossed", "walk", [(0, "walk_crossed")], loop=True, mask="upper")
clip("walk_smoke", "walk", [(0, "walk_smoke")], loop=True, mask="upper")
clip("walk_cuffed", "walk", [(0, "cuffed_walk_1"), (0.5, "cuffed_walk_2"), (1.0, "cuffed_walk_1")],
     loop=True, mask="upper")

# --- Polizei ---------------------------------------------------------
clip("police_halt", "police", [(0, "police_halt"), (1.5, "police_halt_2"), (3.0, "police_halt")], loop=True)
clip("police_radio", "police", [(0, "police_radio"), (1.5, "police_radio_2"), (3.0, "police_radio")], loop=True)
clip("arrest_suspect", "police", [(0, "arrest_suspect"), (2.0, "arrest_suspect_2"), (4.0, "arrest_suspect")],
     loop=True)
clip("police_search", "police", [(0, "search_1"), (1.0, "search_1_2"), (2.0, "search_1")], loop=True)

# --- Fahrzeug --------------------------------------------------------
clip("drive_car", "vehicle", [(0, "drive_1"), (2.0, "drive_1_2"), (4.0, "drive_1")], loop=True)
clip("drive_bike", "vehicle", [(0, "drive_bike_1"), (2.0, "drive_bike_1_2"), (4.0, "drive_bike_1")], loop=True)
clip("sit_passenger", "vehicle", [(0, "sit_passenger_1"), (3.0, "sit_passenger_1_2"),
                                  (6.0, "sit_passenger_1")], loop=True)
clip("enter_car", "vehicle", [(0, "stand"), (0.3, "enter_car_1"), (0.6, "enter_car_2"), (0.9, "drive_1")])
clip("exit_car", "vehicle", [(0, "drive_1"), (0.3, "enter_car_2"), (0.6, "enter_car_1"), (0.9, "stand")])

# --- Alltag / Arbeit -------------------------------------------------
clip("sweep", "ambient", [(0, "sweep_1"), (0.8, "sweep_2"), (1.6, "sweep_3"), (2.4, "sweep_1")], loop=True)
clip("warm_hands", "ambient", [(0, "warm_1"), (1.5, "warm_1_2"), (3.0, "warm_1")], loop=True)
clip("photograph", "ambient", [(0, "stand"), (0.4, "photo"), (1.5, "photo"), (2.0, "stand")], mask="upper")
clip("pickup", "ambient", [(0, "stand"), (0.35, "pickup_1"), (0.55, "pickup_1_2"), (0.7, "pickup_1"),
                           (1.0, "stand")], events={"grab": 0.55})
clip("loot_search", "ambient", [(0, "loot_1"), (0.8, "loot_1_2"), (1.6, "loot_1")], loop=True)
clip("pee", "ambient", [(0, "pee_1"), (2.0, "pee_1"), (3.0, "pee_2"), (4.0, "pee_2"), (5.0, "pee_1"),
                        (6.0, "pee_1")], loop=True)
clip("vomit", "ambient", [(0, "vomit_1"), (0.4, "vomit_1_2"), (0.8, "vomit_1"), (1.2, "vomit_1_2"),
                          (1.6, "vomit_1"), (2.0, "vomit_1")], loop=True)
clip("drunk_sway", "ambient", [(0, "drunk_1"), (1.6, "drunk_2"), (3.2, "drunk_1")], loop=True)
clip("sedated_sway", "ambient", [(0, "sedated_1"), (2.5, "sedated_2"), (5.0, "sedated_1")], loop=True)
clip("surf", "ambient", [(0, "surf_1"), (0.7, "surf_1_2"), (1.4, "surf_1")], loop=True)
clip("lassoed", "ambient", [(0, "lassoed_1"), (0.4, "lassoed_1_2"), (0.8, "lassoed_1")], loop=True)
clip("fall", "ambient", [(0, "fall_1"), (0.3, "fall_2"), (0.6, "fall_1")], loop=True)
clip("land", "ambient", [(0, "fall_1"), (0.12, "land_peak"), (0.25, "land_peak"), (0.5, "stand")])
clip("carry_box", "ambient", [(0, "carry_box"), (2.0, "carry_box_2"), (4.0, "carry_box")], loop=True)

EASES = ["smooth", "linear", "in", "out", "step"]

## Fallback-Clip pro FSM-State. Situations mit Ziel/Weapon ergänzen den
## passenden Waffen-/Fraktionsclip zur Laufzeit (z. B. aim_rifle/police_halt).
STATE_CLIPS = {
    "ALLTAG": "idle_stand",
    "PANIK": "panic_freeze",
    "FLUCHT": "run_panic",
    "ANGRIFF": "aim_pistol",
    "FOLLOW": "idle_stand",
    "KAMPF": "fight_guard",
}


# ------------------------------------------------------------
# Pruefung
# ------------------------------------------------------------

def _pose_spec(p):
    """Vollstaendige Spezifikation einer Pose (alle 19 Knochen)."""
    out = {"root": p.get("root", (0.0, 0.0, 0.0))}
    for key in BONE_KEYS:
        if key in ("arm_l", "arm_r", "forearm_l", "forearm_r",
                   "thigh_l", "shin_l", "thigh_r", "shin_r"):
            continue
        out[key] = p.get(key)
    for side in ("l", "r"):
        for limb, upper, lower in (("arm_", "arm_", "forearm_"), ("leg_", "thigh_", "shin_")):
            v = p.get(limb + side)
            out[upper + side] = v[0:3] if v is not None else None
            out[lower + side] = v[3:6] if v is not None else None
    return out


def clip_len(c):
    """Dauer eines Clips; einzelne Keys (statische Dauerlaeufer) zaehlen 1 s."""
    return c["keys"][-1][0] if c["keys"][-1][0] > 0.0 else 1.0


def validate():
    errors = []
    for name, p in POSES.items():
        spec = _pose_spec(p)
        for key in BONE_KEYS:
            v = spec[key]
            if v is None:
                continue
            if key.startswith("foot_") and isinstance(v, str):
                if v != "flat":
                    errors.append("%s.%s: unbekannter Fuss-Modus %r" % (name, key, v))
                continue
            if len(v) != 3:
                errors.append("%s.%s: Laenge %d != 3" % (name, key, len(v)))
                continue
            if key in DIR_CHILD or key.startswith(("thigh_", "shin_")):
                if sum(c * c for c in v) < 1e-6:
                    errors.append("%s.%s: Nullrichtung" % (name, key))
            else:
                if any(abs(c) > 180.0 for c in v):
                    errors.append("%s.%s: Winkel ausserhalb +-180 (%s)" % (name, key, v))
    for state, cname in STATE_CLIPS.items():
        if cname not in CLIPS:
            errors.append("FSM-State %s: Clip %s fehlt" % (state, cname))
    for name, c in CLIPS.items():
        keys = c["keys"]
        if len(keys) == 0:
            errors.append("%s: keine Keys" % name)
            continue
        if abs(keys[0][0]) > 1e-6:
            errors.append("%s: erster Key nicht bei t=0" % name)
        for i in range(1, len(keys)):
            if keys[i][0] <= keys[i - 1][0]:
                errors.append("%s: Zeiten nicht steigend (%s)" % (name, keys))
        for t, pn, ease in keys:
            if pn not in POSES:
                errors.append("%s: Pose %s fehlt" % (name, pn))
            if ease not in EASES:
                errors.append("%s: Ease %s unbekannt" % (name, ease))
        if c["mask"] not in MASKS:
            errors.append("%s: Maske %s fehlt" % (name, c["mask"]))
        length = clip_len(c)
        if c["loop"] and len(keys) > 1 and keys[0][1] != keys[-1][1]:
            errors.append("%s: Loop schliesst nicht (erster Key %s, letzter %s)" % (
                name, keys[0][1], keys[-1][1]))
        if not c["loop"] and len(keys) > 1 and keys[-1][1] != "stand" and c["cat"] in ("react", "combat", "talk", "ambient"):
            # One-Shots duerfen in einer Haltepose enden (z. B. knockdown) — nur Hinweis.
            pass
        for ev, t in c["events"].items():
            if t < 0.0 or t > length:
                errors.append("%s: Ereignis %s bei %.2f ausserhalb 0..%.2f" % (name, ev, t, length))
    return errors


# ------------------------------------------------------------
# Ausgabe
# ------------------------------------------------------------

def _f(v):
    s = "%.4f" % float(v)
    if s == "-0.0000":
        s = "0.0000"
    return s


def _arr(v):
    return "[" + ", ".join(_f(c) for c in v) + "]"


def _spec(key, v):
    if v is None:
        return "null"
    if isinstance(v, str):
        return '"%s"' % v
    return _arr(v)


def emit(path):
    lines = []
    lines.append("class_name AnimPoseLib")
    lines.append("extends RefCounted")
    lines.append("## ============================================================")
    lines.append("## AnimPoseLib — Posen und Clips der NPC-Animationsbibliothek (Phase 88)")
    lines.append("## ------------------------------------------------------------")
    lines.append("## GENERIERT von tools/npc_anim_build.py — nicht von Hand bearbeiten.")
    lines.append("##")
    lines.append("## Modellraum: +X = links, +Y = oben, +Z = vorn.")
    lines.append("## Euler-Winkel [pitch, yaw, roll] in Grad: pitch + = nach vorn beugen,")
    lines.append("## yaw + = nach links drehen, roll + = nach rechts neigen.")
    lines.append("## Glieder: Richtungen (Oberarm/Unterarm im Brustrahmen, Ober-/Unterschenkel")
    lines.append("## im Beckenrahmen). \"flat\" = Fuss bleibt flach. null = Ruhepose.")
    lines.append("## ============================================================")
    lines.append("")
    lines.append("const REF_HIP_Y := %s" % _f(REF_HIP_Y))
    lines.append("")
    lines.append("const BONE_KEYS := [%s]" % ", ".join('"%s"' % k for k in BONE_KEYS))
    lines.append("const BONE_NAMES := [%s]" % ", ".join('"%s"' % k for k in BONE_NAMES))
    lines.append("const BONE_PARENT := [%s]" % ", ".join(str(i) for i in BONE_PARENT))
    lines.append("## Knochen, deren Ruhe-Richtung aus dem Kindgelenk berechnet wird.")
    lines.append("const DIR_CHILD := {")
    for k, v in DIR_CHILD.items():
        lines.append('\t"%s": "%s",' % (k, v))
    lines.append("}")
    lines.append("")
    lines.append("## Fallback-Zuordnung der sechs NpcAI-FSM-States.")
    lines.append("const STATE_CLIPS := {")
    for state, cname in STATE_CLIPS.items():
        lines.append('\t"%s": "%s",' % (state, cname))
    lines.append("}")
    lines.append("")
    lines.append("## Masken: Knochen-Key -> Gewicht (0..1), \"root\" = Becken-Versatz.")
    lines.append("const MASKS := {")
    for mname in sorted(MASKS):
        lines.append('\t"%s": {' % mname)
        items = []
        for k in BONE_KEYS:
            if k in MASKS[mname]:
                items.append('"%s": %s' % (k, _f(MASKS[mname][k])))
        if "root" in MASKS[mname]:
            items.append('"root": %s' % _f(MASKS[mname]["root"]))
        lines.append("\t\t" + ", ".join(items) + ",")
        lines.append("\t},")
    lines.append("}")
    lines.append("")
    lines.append("## Posen: root = Becken-Versatz in Beckenhoehen (0,958 m Referenz).")
    lines.append("const POSES := {")
    for pname in POSES:
        spec = _pose_spec(POSES[pname])
        lines.append('\t"%s": {' % pname)
        lines.append('\t\t"root": %s,' % _arr(spec["root"]))
        lines.append('\t\t"hips": %s, "spine": %s, "chest": %s,' % (
            _spec("hips", spec["hips"]), _spec("spine", spec["spine"]), _spec("chest", spec["chest"])))
        lines.append('\t\t"neck": %s, "head": %s,' % (_spec("neck", spec["neck"]), _spec("head", spec["head"])))
        for s in ("l", "r"):
            lines.append('\t\t"sh_%s": %s, "arm_%s": %s, "forearm_%s": %s, "hand_%s": %s,' % (
                s, _spec("sh_" + s, spec["sh_" + s]), s, _spec("arm_" + s, spec["arm_" + s]),
                s, _spec("forearm_" + s, spec["forearm_" + s]), s, _spec("hand_" + s, spec["hand_" + s])))
            lines.append('\t\t"thigh_%s": %s, "shin_%s": %s, "foot_%s": %s,' % (
                s, _spec("thigh_" + s, spec["thigh_" + s]), s, _spec("shin_" + s, spec["shin_" + s]),
                s, _spec("foot_" + s, spec["foot_" + s])))
        lines.append("\t},")
    lines.append("}")
    lines.append("")
    lines.append("## Clips: keys = [Zeit, Pose, Ease], events = Ereignis -> Zeit.")
    lines.append("const CLIPS := {")
    for cname in CLIPS:
        c = CLIPS[cname]
        lines.append('\t"%s": {"cat": "%s", "loop": %s, "mask": "%s", "len": %s,' % (
            cname, c["cat"], "true" if c["loop"] else "false", c["mask"], _f(clip_len(c))))
        keys = ", ".join("[%s, \"%s\", \"%s\"]" % (_f(t), pn, ease) for t, pn, ease in c["keys"])
        lines.append('\t\t"keys": [%s],' % keys)
        ev = ", ".join('"%s": %s' % (k, _f(v)) for k, v in c["events"].items())
        lines.append('\t\t"events": {%s}},' % ev)
    lines.append("}")
    lines.append("")
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))


def stats():
    cats = {}
    for c in CLIPS.values():
        cats[c["cat"]] = cats.get(c["cat"], 0) + 1
    return cats


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "scripts", "npc", "anim_pose_lib.gd")
    errors = validate()
    if errors:
        for e in errors:
            print("FEHLER:", e)
        sys.exit(1)
    cats = stats()
    print("Posen: %d, Clips: %d (%s)" % (len(POSES), len(CLIPS), ", ".join(
        "%s %d" % (k, cats[k]) for k in sorted(cats))))
    if "--check" in sys.argv:
        return
    emit(out)
    print("geschrieben:", out)


if __name__ == "__main__":
    main()
