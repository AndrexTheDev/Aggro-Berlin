#!/usr/bin/env python3
"""Phase 88 — Vorschau und Pruefung der NPC-Animationsbibliothek.

Rechnet die Posen aus tools/npc_anim_build.py mit derselben Mathematik wie
scripts/npc/anim_library.gd auf das Skelett einer Figur (Ruhepose aus dem
GLB) und zeichnet Kontaktbogen (Strichfiguren, Front- und Seitenansicht).

Aufruf:
    python3 tools/npc_anim_preview.py [ausgabeordner] [--clips a,b,c]

Braucht Pillow. Die Ausgabe ist nur zur Kontrolle gedacht und wird nicht
ins Repository eingecheckt.
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import npc_anim_build as B  # noqa: E402

IDENT = (0.0, 0.0, 0.0, 1.0)


# ------------------------------------------------------------
# Quaternionen (x, y, z, w) — gleiche Konvention wie Godot
# ------------------------------------------------------------

def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw,
            aw * bw - ax * bx - ay * by - az * bz)


def qconj(q):
    return (-q[0], -q[1], -q[2], q[3])


def qnorm(q):
    l = math.sqrt(sum(c * c for c in q)) or 1.0
    return tuple(c / l for c in q)


def qrot(q, v):
    x, y, z, w = q
    vx, vy, vz = v
    tx = 2 * (y * vz - z * vy)
    ty = 2 * (z * vx - x * vz)
    tz = 2 * (x * vy - y * vx)
    return (vx + w * tx + (y * tz - z * ty),
            vy + w * ty + (z * tx - x * tz),
            vz + w * tz + (x * ty - y * tx))


def vadd(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vnorm(a):
    l = math.sqrt(sum(c * c for c in a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


def euler_quat(pitch, yaw, roll):
    """Entspricht Godots Quaternion.from_euler (YXZ): R = Y(yaw) * X(pitch) * Z(roll)."""
    a1 = math.radians(yaw) * 0.5
    a2 = math.radians(pitch) * 0.5
    a3 = math.radians(roll) * 0.5
    c1, s1 = math.cos(a1), math.sin(a1)
    c2, s2 = math.cos(a2), math.sin(a2)
    c3, s3 = math.cos(a3), math.sin(a3)
    return (s1 * c2 * s3 + c1 * s2 * c3,
            s1 * c2 * c3 - c1 * s2 * s3,
            -s1 * s2 * c3 + c1 * c2 * s3,
            s1 * s2 * s3 + c1 * c2 * c3)


def arc(a, b):
    """Kuerzeste Drehung von a nach b (Einheitsvektoren) — wie AnimLibrary._arc."""
    d = max(-1.0, min(1.0, a[0] * b[0] + a[1] * b[1] + a[2] * b[2]))
    if d > 0.99999:
        return IDENT
    if d < -0.99999:
        axis = (0.0, a[2], -a[1])   # a x RIGHT
        if axis[0] * axis[0] + axis[1] * axis[1] + axis[2] * axis[2] < 1e-8:
            axis = (-a[2], 0.0, a[0])   # a x UP
        axis = vnorm(axis)
        return (axis[0], axis[1], axis[2], 0.0)
    c = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
    s = math.sqrt((1.0 + d) * 2.0)
    return qnorm((c[0] / s, c[1] / s, c[2] / s, s * 0.5))


# ------------------------------------------------------------
# GLB: Ruhepose lesen
# ------------------------------------------------------------

def load_glb(path):
    with open(path, "rb") as f:
        magic, ver, length = struct.unpack("<4sII", f.read(12))
        clen, ctype = struct.unpack("<I4s", f.read(8))
        return json.loads(f.read(clen))


def native_sit_diagnostics(path):
    """Check imported GLB sentar pelvis translation; return (native, y, warnings)."""
    with open(path, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
        if magic != b"glTF" or version != 2 or length != os.path.getsize(path):
            return False, None, ["ungültiger GLB-Header"]
        document = None
        binary = None
        while f.tell() < length:
            chunk_length, chunk_type = struct.unpack("<I4s", f.read(8))
            chunk = f.read(chunk_length)
            if chunk_type == b"JSON":
                document = json.loads(chunk)
            elif chunk_type == b"BIN\x00":
                binary = chunk
    if document is None:
        return False, None, ["GLB-JSON fehlt"]
    animation = next((a for a in document.get("animations", [])
                      if a.get("name") == "sentar"), None)
    if animation is None:
        return False, None, []
    nodes = document.get("nodes", [])
    accessors = document.get("accessors", [])
    views = document.get("bufferViews", [])
    for channel in animation.get("channels", []):
        node_index = int(channel.get("target", {}).get("node", -1))
        if node_index < 0 or node_index >= len(nodes):
            continue
        if nodes[node_index].get("name") != "Quadril" \
                or channel.get("target", {}).get("path") != "translation":
            continue
        sampler_index = int(channel.get("sampler", -1))
        if sampler_index < 0 or sampler_index >= len(animation.get("samplers", [])):
            break
        output_index = int(animation["samplers"][sampler_index].get("output", -1))
        if output_index < 0 or output_index >= len(accessors):
            break
        accessor = accessors[output_index]
        view_index = int(accessor.get("bufferView", -1))
        if view_index < 0 or view_index >= len(views) or binary is None:
            break
        view = views[view_index]
        if accessor.get("componentType") != 5126 or accessor.get("type") != "VEC3":
            break
        count = int(accessor.get("count", 0))
        stride = int(view.get("byteStride", 12))
        start = int(view.get("byteOffset", 0)) + int(accessor.get("byteOffset", 0))
        if count < 1 or stride < 12 or start + (count - 1) * stride + 12 > len(binary):
            break
        ys = [struct.unpack_from("<3f", binary, start + i * stride)[1]
              for i in range(count)]
        if not all(math.isfinite(y) for y in ys):
            return True, None, ["sentar-Becken-Track enthält nicht-endliche Werte"]
        lo, hi = min(ys), max(ys)
        if lo < 0.35 or hi > 0.65 or hi - lo > 0.02:
            message = "sentar-Beckenhöhe außerhalb des Sitzbereichs: %.3f..%.3f m" % (lo, hi)
            return True, (lo, hi), [message]
        return True, (lo, hi), []
    return True, None, ["sentar-Clip ohne auswertbaren Quadril-Translation-Track"]


class Rest:
    """Ruhepose des Skeletts (Skelett-Raum = Modellraum)."""

    def __init__(self, path):
        j = load_glb(path)
        nodes = j["nodes"]
        names = [n.get("name") for n in nodes]
        parent = {}
        for i, n in enumerate(nodes):
            for c in n.get("children", []):
                parent[c] = i
        idx = {names[i]: i for i in range(len(nodes)) if "skin" not in nodes[i]}
        self.W = {}
        self.P = {}
        for key, gname, _ in B.BONES:
            i = idx[gname]
            chain = []
            k = i
            while k is not None:
                chain.append(k)
                k = parent.get(k)
            pos = (0.0, 0.0, 0.0)
            rot = IDENT
            # Von der Wurzel nach unten: erst die Eltern-Rotation auf den
            # Versatz anwenden, dann die eigene Rotation dazunehmen.
            for k in reversed(chain):
                n = nodes[k]
                t = tuple(n.get("translation", [0, 0, 0]))
                r = qnorm(tuple(n.get("rotation", [0, 0, 0, 1])))
                pos = vadd(pos, qrot(rot, t))
                rot = qnorm(qmul(rot, r))
            self.W[key] = rot
            self.P[key] = pos
        self.L = {}
        for i, key in enumerate(B.BONE_KEYS):
            parent_i = B.BONE_PARENT[i]
            if parent_i < 0:
                self.L[key] = self.W[key]
            else:
                parent_key = B.BONE_KEYS[parent_i]
                self.L[key] = qnorm(qmul(qconj(self.W[parent_key]), self.W[key]))
        self.dir_rest = {}
        for key, child in B.DIR_CHILD.items():
            self.dir_rest[key] = vnorm(vsub(self.P[child], self.P[key]))


# ------------------------------------------------------------
# Posen kompilieren (Spiegel von AnimLibrary)
# ------------------------------------------------------------

def compile_pose(rest, p):
    """Same local-rest/direction math as NpcAnimLibrary._sample_pose_key."""
    spec = B._pose_spec(p)
    deltas = {}
    desired_global = {}
    local = {}
    for i, key in enumerate(B.BONE_KEYS):
        parent_i = B.BONE_PARENT[i]
        parent_key = B.BONE_KEYS[parent_i] if parent_i >= 0 else None
        value = spec[key]
        local_rot = rest.L[key]
        if isinstance(value, (tuple, list)) and (key in B.DIR_CHILD or key.startswith(("thigh_", "shin_"))):
            ref_key = "hips" if key.startswith(("thigh_", "shin_")) else "chest"
            ref_rot = desired_global.get(ref_key, rest.W[ref_key])
            target_dir = qrot(ref_rot, vnorm(value))
            target_global = qmul(arc(rest.dir_rest[key], target_dir), rest.W[key])
            local_rot = qmul(qconj(desired_global[parent_key]), target_global) if parent_key else target_global
        elif isinstance(value, (tuple, list)):
            euler = euler_quat(value[0], value[1], value[2])
            local_rot = qmul(rest.L[key], euler)
        delta = qnorm(qmul(qconj(rest.L[key]), local_rot))
        if key.startswith("foot_") and value == "flat":
            side = "l" if key.endswith("_l") else "r"
            delta = qconj(qmul(deltas["hips"], qmul(deltas["thigh_" + side], deltas["shin_" + side])))
        deltas[key] = delta
        local[key] = qnorm(qmul(rest.L[key], delta))
        desired_global[key] = local[key] if parent_key is None else qnorm(qmul(desired_global[parent_key], local[key]))
    scale = rest.P["hips"][1] / B.REF_HIP_Y
    root = vadd(rest.P["hips"], tuple(c * scale for c in spec["root"]))
    return local, root


def fk(rest, local, root):
    """Welt-Position/Rotation aller Knochen."""
    out = {}
    for i, key in enumerate(B.BONE_KEYS):
        par = B.BONE_PARENT[i]
        if par < 0:
            out[key] = (root, local[key])
        else:
            pk = B.BONE_KEYS[par]
            ppos, prot = out[pk]
            # Versatz im Eltern-Ruhe-Rahmen, dann mit der Eltern-Pose drehen.
            off = qrot(prot, qrot(qconj(rest.W[pk]), vsub(rest.P[key], rest.P[pk])))
            out[key] = (vadd(ppos, off), qmul(prot, local[key]))
    return out


def slerp(a, b, u):
    d = sum(p * q for p, q in zip(a, b))
    if d < 0.0:
        b = tuple(-c for c in b)
        d = -d
    if d > 0.9995:
        return qnorm(tuple(p + (q - p) * u for p, q in zip(a, b)))
    th = math.acos(d)
    s = math.sin(th)
    wa = math.sin((1.0 - u) * th) / s
    wb = math.sin(u * th) / s
    return qnorm(tuple(wa * p + wb * q for p, q in zip(a, b)))


def ease(u, kind):
    if kind == "linear":
        return u
    if kind == "in":
        return u * u
    if kind == "out":
        return 1.0 - (1.0 - u) * (1.0 - u)
    if kind == "step":
        return 0.0
    return u * u * (3.0 - 2.0 * u)


def sample_clip(rest, clip, t):
    keys = clip["keys"]
    if len(keys) == 1 or t <= keys[0][0]:
        return compile_pose(rest, B.POSES[keys[0][1]])
    if t >= keys[-1][0]:
        return compile_pose(rest, B.POSES[keys[-1][1]])
    i = 0
    while keys[i + 1][0] <= t:
        i += 1
    t0, t1 = keys[i][0], keys[i + 1][0]
    u = ease((t - t0) / (t1 - t0), keys[i + 1][2])
    la, ra = compile_pose(rest, B.POSES[keys[i][1]])
    lb, rb = compile_pose(rest, B.POSES[keys[i + 1][1]])
    local = {k: slerp(la[k], lb[k], u) for k in B.BONE_KEYS}
    root = tuple(a + (b - a) * u for a, b in zip(ra, rb))
    return local, root


# ------------------------------------------------------------
# Zeichnen
# ------------------------------------------------------------

CENTER = (40, 40, 48)
LEFT = (30, 90, 200)
RIGHT = (200, 60, 50)
GROUND = (150, 150, 150)
BG = (250, 250, 250)


def draw_figure(draw, world, rest, ox, oy, s, view):
    def proj(p):
        if view == "front":
            return (ox + p[0] * s, oy - p[1] * s)
        return (ox + p[2] * s, oy - p[1] * s)

    def seg(a, b, col, w=3):
        pa, pb = proj(world[a][0]), proj(world[b][0])
        draw.line([pa, pb], fill=col, width=w)

    draw.line([(ox - 0.75 * s, oy), (ox + 0.75 * s, oy)], fill=GROUND, width=1)
    for s_, col in (("l", LEFT), ("r", RIGHT)):
        seg("hips", "thigh_" + s_, col)
        seg("thigh_" + s_, "shin_" + s_, col)
        seg("shin_" + s_, "foot_" + s_, col)
        # Zehe: 14 cm in Fuss-Ruherichtung
        foot_pos, foot_rot = world["foot_" + s_]
        toe = vadd(foot_pos, qrot(foot_rot, (0.0, 0.14, 0.0)))
        draw.line([proj(foot_pos), proj(toe)], fill=col, width=3)
        seg("chest", "sh_" + s_, col, 2)
        seg("sh_" + s_, "arm_" + s_, col)
        seg("arm_" + s_, "forearm_" + s_, col)
        seg("forearm_" + s_, "hand_" + s_, col)
        hand_pos, hand_rot = world["hand_" + s_]
        tip = vadd(hand_pos, qrot(hand_rot, (0.0, 0.09, 0.0)))
        draw.line([proj(hand_pos), proj(tip)], fill=col, width=3)
    seg("hips", "spine", CENTER, 4)
    seg("spine", "chest", CENTER, 4)
    seg("chest", "neck", CENTER, 4)
    seg("neck", "head", CENTER, 4)
    head_pos, head_rot = world["head"]
    top = vadd(head_pos, qrot(head_rot, (0.0, 0.17, 0.0)))
    draw.line([proj(head_pos), proj(top)], fill=CENTER, width=6)
    nose = vadd(head_pos, qrot(head_rot, (0.0, 0.07, 0.12)))
    draw.line([proj(head_pos), proj(nose)], fill=(20, 150, 60), width=2)


def contact_sheet(rest, names, path, title):
    from PIL import Image, ImageDraw
    cw, ch = 150, 205
    max_keys = max(len(B.CLIPS[n]["keys"]) for n in names)
    w = 12 + max_keys * cw
    h = 26 + len(names) * (ch + 8)
    img = Image.new("RGB", (w, h), BG)
    draw = ImageDraw.Draw(img)
    draw.text((6, 6), title, fill=(0, 0, 0))
    y = 26
    for n in names:
        c = B.CLIPS[n]
        draw.text((6, y + 2), "%s  [%s%s %.2fs]" % (n, c["cat"], " loop" if c["loop"] else "", B.clip_len(c)),
                  fill=(0, 0, 0))
        for i, (t, pn, _e) in enumerate(c["keys"]):
            local, root = compile_pose(rest, B.POSES[pn])
            world = fk(rest, local, root)
            ox = 12 + i * cw
            draw_figure(draw, world, rest, ox + 38, y + ch - 12, 84, "front")
            draw_figure(draw, world, rest, ox + 112, y + ch - 12, 84, "side")
        y += ch + 8
    img.save(path)
    return path


def diagnostics(rest):
    """Boden-Durchdringung und Reichweiten melden."""
    warn = []
    for cname, c in B.CLIPS.items():
        for t, pn, _e in c["keys"]:
            local, root = compile_pose(rest, B.POSES[pn])
            world = fk(rest, local, root)
            feet = min(world["foot_l"][0][1], world["foot_r"][0][1])
            hands = min(world["hand_l"][0][1], world["hand_r"][0][1])
            hips = world["hips"][0][1]
            if feet < -0.06:
                warn.append("%s/%s: Fuss %.2f m unter Boden" % (cname, pn, feet))
            if hands < -0.03:
                warn.append("%s/%s: Hand %.2f m unter Boden" % (cname, pn, hands))
            if hips < 0.08:
                warn.append("%s/%s: Becken %.2f m (zu tief?)" % (cname, pn, hips))
            head = world["head"][0]
            # Rückenlage darf den Kopf bis an den Boden bringen; echte
            # Ausreißer sind negative Höhe bzw. ein unerreichbar hoher Kopf.
            if abs(head[0]) > 0.6 or head[1] < -0.12 or head[1] > 2.0 or abs(head[2]) > 2.2:
                warn.append("%s/%s: Kopf ausserhalb (%.2f %.2f %.2f)" % (cname, pn, *head))
    return warn


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    # .cache/ ist im Repository ignoriert und ueberlebt zwischen Aufrufen.
    out = os.path.join(root, ".cache", "anim_sheets")
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if args:
        out = args[0]
    os.makedirs(out, exist_ok=True)
    character_dir = os.path.join(root, "assets", "models", "characters")
    rest = Rest(os.path.join(character_dir, "cody.glb"))
    for w in diagnostics(rest):
        print("WARNUNG:", w)
    native_count = 0
    fallback_count = 0
    pelvis_heights = []
    character_files = sorted(f for f in os.listdir(character_dir) if f.endswith(".glb"))
    for filename in character_files:
        has_native, pelvis_y, warnings = native_sit_diagnostics(
            os.path.join(character_dir, filename))
        native_count += int(has_native)
        fallback_count += int(not has_native)
        if pelvis_y is not None:
            pelvis_heights.extend(pelvis_y)
        for warning in warnings:
            print("WARNUNG:", filename, warning)
    if pelvis_heights:
        print("sentar-Tracks: %d native, %d prozedural; Beckenhöhe %.3f–%.3f m" % (
            native_count, fallback_count, min(pelvis_heights), max(pelvis_heights)))
    only = None
    for a in sys.argv[1:]:
        if a.startswith("--clips="):
            only = a.split("=", 1)[1].split(",")
    cats = {}
    for n, c in B.CLIPS.items():
        cats.setdefault(c["cat"], []).append(n)
    if only:
        contact_sheet(rest, only, os.path.join(out, "selection.png"), "Auswahl")
        print("geschrieben:", os.path.join(out, "selection.png"))
        return
    for cat in sorted(cats):
        names = cats[cat]
        for part in range(0, len(names), 8):
            chunk = names[part:part + 8]
            path = os.path.join(out, "%s_%d.png" % (cat, part // 8 + 1))
            contact_sheet(rest, chunk, path, "Kategorie %s (%d/%d)" % (cat, part // 8 + 1,
                                                                      (len(names) + 7) // 8))
            print("geschrieben:", path)


if __name__ == "__main__":
    main()
