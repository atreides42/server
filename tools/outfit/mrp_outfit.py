#!/usr/bin/env python3
"""
MafiaRP outfit tool: turns complete player models into heads and clothing parts.

Works on models decompiled with Crowbar (a .qc plus .smd files). Python 3.8+, no packages.

  unpack <folder of .gma>                       extract Workshop addons with gmad (to find their .mdl files)
  rig    <model.qc> --name male --gender Male   build the invisible rig every part sits on (once per body type)
  scan   <folder or .qc> [--rig male]           guess how to cut each model, write <model>.outfit.json to review
  build  <folder, .qc or .outfit.json>          cut, compile with studiomdl, write the Lua that registers the parts

Compiling needs Garry's Mod's bin/studiomdl.exe (found automatically on Windows, or pass --gmod).
--no-compile writes the .smd/.qc/.lua files only. See tools/outfit/README.md for the whole workflow.
"""

import argparse
import datetime
import json
import math
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
DEFAULT_LUA_DIR = os.path.join(REPO, "gamemodes", "mafiarp", "plugins", "mafiaoutfit", "parts")
RIG_DIR = os.path.join(HERE, "rigs")
PREFIX = "mrp_"  # every file this tool writes next to a decompiled model starts with this

# ---------------------------------------------------------------------------------------------
# Slots, regions and the guesses scan makes
# ---------------------------------------------------------------------------------------------

SLOTS = ["shirt", "pants", "shoes", "jacket", "hat", "eyewear", "neck", "gloves", "wrist", "accessory"]
SLOT_LABELS = {
    "shirt": "Shirt", "pants": "Pants", "shoes": "Shoes", "jacket": "Jacket", "hat": "Hat",
    "eyewear": "Glasses", "neck": "Tie", "gloves": "Gloves", "wrist": "Watch", "accessory": "Accessory",
}
DEFAULT_PRICES = {
    "shirt": 60, "pants": 70, "shoes": 50, "jacket": 250, "hat": 40,
    "eyewear": 35, "neck": 30, "gloves": 25, "wrist": 80, "accessory": 30,
}

# Body regions, decided per bone by its name (or the nearest ancestor that has a known name).
REGION_RULES = [
    ("head", ["head"]),
    ("neck", ["neck"]),
    ("hands", ["hand", "finger"]),
    ("feet", ["foot", "toe"]),
    ("legs", ["thigh", "calf", "knee"]),
    ("arms", ["clavicle", "upperarm", "forearm", "ulna", "wrist", "elbow", "shoulder", "bicep", "trapezius"]),
    ("torso", ["spine"]),
    ("hips", ["pelvis"]),
]
REGIONS = [r for r, _ in REGION_RULES]

# Where each region goes for materials set to "split" (skin, and one-texture-for-everything models).
DEFAULT_REGION_MAP = {
    "head": "head", "neck": "head", "hands": "hands", "arms": "shirt",
    "torso": "shirt", "hips": "pants", "legs": "pants", "feet": "shoes",
}

# Material name guesses. Long keywords match anywhere in the name; short ones (4 letters or less)
# only as a whole word, so "hat" doesn't catch "chatter".
MATERIAL_GUESSES = [
    ("head", ["hair", "eye", "eyes", "eyeball", "pupil", "iris", "brow", "eyebrow", "lash", "eyelash", "teeth",
              "tooth", "tongue", "beard", "mustache", "moustache", "face", "head", "mouth"]),
    # pants, shoes and shirts before jackets, so "suit_pants" is pants and only a bare "suit" is a jacket
    ("pants", ["pant", "pants", "trouser", "jeans", "jean", "slacks", "shorts", "skirt", "legs"]),
    ("shoes", ["shoe", "shoes", "boot", "boots", "sneaker", "loafer", "heels", "feet"]),
    ("jacket", ["jacket", "coat", "blazer", "overcoat", "parka", "trench", "windbreaker"]),
    ("shirt", ["shirt", "tshirt", "blouse", "sweater", "polo", "tank", "top", "hoodie", "turtleneck", "torso"]),
    ("jacket", ["suit", "vest"]),
    ("hat", ["hat", "cap", "fedora", "beanie", "helmet", "beret"]),
    ("eyewear", ["glasses", "glass", "sunglasses", "spectacles", "shades", "lens"]),
    ("neck", ["tie", "necktie", "bowtie", "scarf"]),
    ("gloves", ["glove", "gloves"]),
    ("wrist", ["watch", "bracelet"]),
    ("ignore", ["nodraw", "invisible", "shadow"]),
]

HELP = (
    "Review this file, then run: mrp_outfit.py build <this file>. "
    "meshes: each .smd is 'split' (cut it by material), a part name (the whole mesh becomes that part) or 'ignore'. "
    "materials: each is 'split' (cut by body region, see regions), a part name, or 'ignore'. "
    "regions: where 'split' triangles go by the bone they follow. "
    "parts: type is head, hands, clothing (an item players buy), default (what a rig shows with nothing in that slot) "
    "or ignore. slot is one of " + ", ".join(SLOTS) + ". hides lists slots not drawn while it's worn. "
    "lines limits which clothing stores sell it. Item ids are '<id>_<part>': don't change id or part names once players own them."
)

# ---------------------------------------------------------------------------------------------
# QC parsing
# ---------------------------------------------------------------------------------------------


class Statement:
    def __init__(self, cmd, args, block, raw):
        self.cmd, self.args, self.block, self.raw = cmd, args, block, raw

    def __repr__(self):
        return "<%s %r>" % (self.cmd, self.args)


def strip_comments(text):
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = text.find('"', i + 1)
            j = n - 1 if j < 0 else j
            out.append(text[i:j + 1])
            i = j + 1
        elif text.startswith("//", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            i = n if j < 0 else j + 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def match_brace(text, i):
    depth, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = text.find('"', i + 1)
            i = n if j < 0 else j + 1
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise ValueError("unbalanced { } in QC")


def read_token(text, i):
    if text[i] == '"':
        j = text.find('"', i + 1)
        j = len(text) if j < 0 else j
        return text[i + 1:j], j + 1
    j = i
    while j < len(text) and not text[j].isspace() and text[j] not in '{}"':
        j += 1
    return text[i:j], j


def parse_qc(text):
    text = strip_comments(text.replace("\r\n", "\n"))
    statements, i, n = [], 0, len(text)
    while i < n:
        while i < n and text[i].isspace():
            i += 1
        if i >= n:
            break
        if text[i] != "$":
            j = text.find("\n", i)
            i = n if j < 0 else j + 1
            continue
        start = i
        cmd, i = read_token(text, i)
        args = []
        while i < n:
            while i < n and text[i] in " \t":
                i += 1
            if i >= n or text[i] == "\n" or text[i] == "{":
                break
            token, i = read_token(text, i)
            args.append(token)
        block = None
        j = i
        while j < n and text[j].isspace():
            j += 1
        if j < n and text[j] == "{":
            end = match_brace(text, j)
            block = text[j + 1:end]
            i = end + 1
        statements.append(Statement(cmd.lower(), args, block, text[start:i].strip()))
    return statements


def block_tokens(block):
    tokens, i = [], 0
    while i < len(block):
        if block[i].isspace():
            i += 1
        elif block[i] in "{}":
            tokens.append(block[i])
            i += 1
        else:
            token, i = read_token(block, i)
            tokens.append(token)
    return tokens


class Mesh:
    """One .smd the model draws: from $body, $model, or one option of a $bodygroup."""

    def __init__(self, file, kind, name, statement=None, group=None, option=0):
        self.file, self.kind, self.name, self.statement, self.group, self.option = file, kind, name, statement, group, option


def qc_meshes(statements):
    meshes = []
    for st in statements:
        if st.cmd == "$body" and len(st.args) >= 2:
            meshes.append(Mesh(st.args[1], "body", st.args[0], st))
        elif st.cmd == "$model" and len(st.args) >= 2:
            meshes.append(Mesh(st.args[1], "model", st.args[0], st))
        elif st.cmd == "$bodygroup" and st.block is not None:
            tokens = block_tokens(st.block)
            option = 0
            k = 0
            while k < len(tokens):
                if tokens[k].lower() == "studio" and k + 1 < len(tokens):
                    meshes.append(Mesh(tokens[k + 1], "bodygroup", st.args[0] if st.args else "body", st, st.args[0] if st.args else "", option))
                    option += 1
                    k += 2
                    continue
                if tokens[k].lower() == "blank":
                    option += 1
                k += 1
    return meshes


def qc_texturegroups(statements):
    for st in statements:
        if st.cmd == "$texturegroup" and st.block:
            rows = [re.findall(r'"([^"]*)"', row) for row in re.findall(r"\{([^{}]*)\}", st.block)]
            return st.args[0] if st.args else "skinfamilies", [r for r in rows if r]
    return None, []


def qc_value(statements, cmd):
    for st in statements:
        if st.cmd == cmd:
            return st
    return None


def smd_path(qc_dir, name):
    path = os.path.join(qc_dir, name.replace("\\", "/"))
    if not os.path.splitext(path)[1]:
        for ext in (".smd", ".dmx"):
            if os.path.exists(path + ext):
                return path + ext
        path += ".smd"
    return path


def norm_model_path(modelname):
    p = modelname.replace("\\", "/").lstrip("/").lower()
    if not p.endswith(".mdl"):
        p += ".mdl"
    return p if p.startswith("models/") else "models/" + p


def mat_key(name):
    base = name.replace("\\", "/").split("/")[-1].lower()
    return os.path.splitext(base)[0] if base.endswith((".bmp", ".tga", ".vmt", ".png", ".jpg")) else base


# ---------------------------------------------------------------------------------------------
# SMD reading and writing
# ---------------------------------------------------------------------------------------------


class Smd:
    def __init__(self):
        self.nodes = []      # [(id, name, parent)]
        self.pose = {}       # id -> [px, py, pz, rx, ry, rz] (strings kept as written)
        self.triangles = []  # [(material, [vertex, vertex, vertex])]; vertex = (parent, geo[8], links[(bone, weight)])

    def bone_names(self):
        return {i: name for i, name, _ in self.nodes}


def read_smd(path):
    if path.lower().endswith(".dmx"):
        raise SystemExit("%s is a .dmx. Decompile with Crowbar's SMD output (Options: uncheck 'Use DMX') and try again." % path)
    smd = Smd()
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = [l.rstrip("\n") for l in f]
    i, n = 0, len(lines)
    while i < n:
        line = lines[i].strip()
        i += 1
        if line == "nodes":
            while i < n and lines[i].strip() != "end":
                m = re.match(r'\s*(-?\d+)\s+"(.*)"\s+(-?\d+)', lines[i])
                if m:
                    smd.nodes.append((int(m.group(1)), m.group(2), int(m.group(3))))
                i += 1
            i += 1
        elif line == "skeleton":
            frame = None
            while i < n and lines[i].strip() != "end":
                parts = lines[i].split()
                if parts and parts[0] == "time":
                    frame = int(parts[1])
                elif frame == 0 and len(parts) >= 7:
                    smd.pose[int(parts[0])] = parts[1:7]
                i += 1
            i += 1
        elif line == "triangles":
            while i < n and lines[i].strip() != "end":
                material = lines[i].strip()
                verts = []
                for k in range(1, 4):
                    if i + k >= n:
                        break
                    parts = lines[i + k].split()
                    if len(parts) < 9:
                        break
                    parent = int(parts[0])
                    geo = parts[1:9]
                    links = []
                    if len(parts) > 9:
                        count = int(parts[9])
                        for l in range(count):
                            links.append((int(parts[10 + l * 2]), float(parts[11 + l * 2])))
                    if not links:
                        links = [(parent, 1.0)]
                    verts.append((parent, geo, links))
                if len(verts) == 3:
                    smd.triangles.append((material, verts))
                i += 4
            i += 1
    return smd


class Skeleton:
    """Bones merged from several SMDs by name, so triangles from different files share one list."""

    def __init__(self):
        self.names, self.parents, self.pose, self.index = [], [], [], {}

    def add_smd(self, smd):
        local_names = smd.bone_names()
        mapping = {}
        for bone_id, name, parent in smd.nodes:
            if name not in self.index:
                parent_name = local_names.get(parent)
                self.index[name] = len(self.names)
                self.names.append(name)
                self.parents.append(self.index.get(parent_name, -1) if parent_name else -1)
                self.pose.append(smd.pose.get(bone_id, ["0", "0", "0", "0", "0", "0"]))
            mapping[bone_id] = self.index[name]
        return mapping

    def regions(self):
        result = [None] * len(self.names)
        for i in range(len(self.names)):
            j, region = i, None
            while j >= 0 and region is None:
                low = self.names[j].lower()
                for reg, words in REGION_RULES:
                    if any(w in low for w in words):
                        region = reg
                        break
                j = self.parents[j]
            result[i] = region or "torso"
        return result

    def world_positions(self):
        mats = [None] * len(self.names)

        def world(i):
            if mats[i] is None:
                px, py, pz, rx, ry, rz = (float(v) for v in self.pose[i])
                local = euler_matrix(rx, ry, rz, (px, py, pz))
                parent = self.parents[i]
                mats[i] = mat_mul(world(parent), local) if parent >= 0 else local
            return mats[i]

        return [tuple(world(i)[r][3] for r in range(3)) for i in range(len(self.names))]


def euler_matrix(x, y, z, t):
    # Source's RadianEuler -> matrix: roll about X, then pitch about Y, then yaw about Z.
    sx, cx, sy, cy, sz, cz = math.sin(x), math.cos(x), math.sin(y), math.cos(y), math.sin(z), math.cos(z)
    return [
        [cy * cz, sx * sy * cz - cx * sz, cx * sy * cz + sx * sz, t[0]],
        [cy * sz, sx * sy * sz + cx * cz, cx * sy * sz - sx * cz, t[1]],
        [-sy, sx * cy, cx * cy, t[2]],
    ]


def mat_mul(a, b):
    out = []
    for r in range(3):
        row = [sum(a[r][k] * b[k][c] for k in range(3)) for c in range(3)]
        row.append(sum(a[r][k] * b[k][3] for k in range(3)) + a[r][3])
        out.append(row)
    return out


def write_smd(path, skeleton, triangles):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("version 1\nnodes\n")
        for i, name in enumerate(skeleton.names):
            f.write('%d "%s" %d\n' % (i, name, skeleton.parents[i]))
        f.write("end\nskeleton\ntime 0\n")
        for i, pose in enumerate(skeleton.pose):
            f.write("%d %s\n" % (i, " ".join(pose)))
        f.write("end\ntriangles\n")
        for material, verts in triangles:
            f.write(material + "\n")
            for parent, geo, links in verts:
                f.write("%d %s %d %s\n" % (parent, " ".join(geo), len(links), " ".join("%d %.6f" % (b, w) for b, w in links)))
        f.write("end\n")


# ---------------------------------------------------------------------------------------------
# Loading a model and sorting its triangles into parts
# ---------------------------------------------------------------------------------------------


class Model:
    def __init__(self, qc_path):
        self.qc_path = os.path.abspath(qc_path)
        self.dir = os.path.dirname(self.qc_path)
        with open(self.qc_path, encoding="utf-8", errors="replace") as f:
            self.statements = parse_qc(f.read())
        self.meshes = qc_meshes(self.statements)
        modelname = qc_value(self.statements, "$modelname")
        self.source = norm_model_path(modelname.args[0]) if modelname and modelname.args else None
        self.skeleton = Skeleton()
        self.smds = {}

    def load(self, files):
        """files: mesh file names to read. Returns {file: [(material, verts with merged bone ids)]}"""
        out = {}
        for name in files:
            if name in self.smds:
                out[name] = self.smds[name]
                continue
            smd = read_smd(smd_path(self.dir, name))
            mapping = self.skeleton.add_smd(smd)
            tris = []
            for material, verts in smd.triangles:
                tris.append((material, [(mapping.get(p, 0), g, [(mapping.get(b, 0), w) for b, w in links]) for p, g, links in verts]))
            self.smds[name] = tris
            out[name] = tris
        return out


def triangle_region(verts, regions):
    totals = {}
    for _, _, links in verts:
        for bone, weight in links:
            reg = regions[bone] if 0 <= bone < len(regions) else "torso"
            totals[reg] = totals.get(reg, 0.0) + weight
    return max(totals, key=totals.get) if totals else "torso"


def guess_material(name):
    low = mat_key(name)
    words = set(w for w in re.split(r"[^a-z0-9]+", low) if w)
    for target, keywords in MATERIAL_GUESSES:
        for kw in keywords:
            if (len(kw) > 4 and kw in low) or kw in words:
                return target
    return "split"


def default_mesh_rule(mesh):
    if mesh.kind == "bodygroup" and mesh.option > 0:
        return "ignore"  # other bodygroup options are alternatives to the first one
    return "split"


def pretty(ident):
    words = re.split(r"[_\-\s]+", ident)
    return " ".join(w[:1].upper() + w[1:] for w in words if w)


def safe_id(text):
    ident = re.sub(r"[^a-z0-9_]+", "_", text.lower()).strip("_")
    return ident or "model"


def assign(model, config):
    """Sorts every triangle into a part. Returns {part: [triangles]}, {material: {region: count}}."""
    files = [m.file for m in model.meshes if config["meshes"].get(m.file, "split") != "ignore"]
    loaded = model.load(files)
    regions = model.skeleton.regions()
    parts, stats = {}, {}
    for mesh_file in files:
        rule = config["meshes"].get(mesh_file, "split")
        for tri in loaded[mesh_file]:
            material, verts = tri
            region = triangle_region(verts, regions)
            key = mat_key(material)
            stats.setdefault(key, {}).setdefault(region, 0)
            stats[key][region] += 1
            if rule != "split":
                part = rule
            else:
                part = config["materials"].get(key, "split")
                if part == "split":
                    part = config["regions"].get(region, "ignore")
            if part == "ignore" or part not in config["parts"] or config["parts"][part].get("type") == "ignore":
                continue
            parts.setdefault(part, []).append(tri)
    return parts, stats


# ---------------------------------------------------------------------------------------------
# scan
# ---------------------------------------------------------------------------------------------


def config_path_for(qc_path):
    return os.path.splitext(qc_path)[0] + ".outfit.json"


def find_qcs(target):
    if os.path.isfile(target):
        return [target]
    found = []
    for root, _, files in os.walk(target):
        for f in sorted(files):
            if f.lower().endswith(".qc") and not f.lower().startswith(PREFIX):
                found.append(os.path.join(root, f))
    return found


def guess_rig(model):
    text = (model.source or "") + " " + os.path.basename(model.qc_path)
    return "female" if re.search(r"female|woman|women|girl|_f_|fem", text.lower()) else "male"


def scan_one(qc_path, args):
    out = config_path_for(qc_path)
    if os.path.exists(out) and not args.force:
        print("  %s already exists (use --force to redo it)" % out)
        return
    model = Model(qc_path)
    ident = safe_id(os.path.splitext(os.path.basename(model.source or qc_path))[0])
    config = {
        "_help": HELP,
        "id": ident,
        "rig": args.rig or guess_rig(model),
        "source": model.source,
        "meshes": {m.file: default_mesh_rule(m) for m in model.meshes},
        "materials": {},
        "regions": dict(DEFAULT_REGION_MAP),
        "parts": {},
    }
    model.load([m.file for m in model.meshes if config["meshes"][m.file] != "ignore"])
    for tris in model.smds.values():
        for material, _ in tris:
            key = mat_key(material)
            if key not in config["materials"]:
                config["materials"][key] = guess_material(key)

    # Every part something could land in gets an entry; parts with no triangles are dropped after.
    candidates = set(config["regions"].values()) | set(config["materials"].values())
    for part in sorted(candidates):
        if part in ("split", "ignore"):
            continue
        if part == "head":
            config["parts"]["head"] = {"type": "head", "name": pretty(ident)}
        elif part == "hands":
            config["parts"]["hands"] = {"type": "hands"}
        elif part in SLOTS:
            config["parts"][part] = {
                "type": "clothing", "slot": part, "name": "%s %s" % (pretty(ident), SLOT_LABELS[part]),
                "price": DEFAULT_PRICES[part], "hides": ["shirt"] if part == "jacket" else [], "lines": [],
            }
    parts, stats = assign(model, config)
    config["parts"] = {k: v for k, v in config["parts"].items() if k in parts}
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(config, f, indent="\t")
        f.write("\n")
    report(model, config, parts, stats)
    print("  wrote %s" % out)


def report(model, config, parts, stats):
    print("\n%s  (%s, rig %s)" % (config["id"], model.source or "?", config["rig"]))
    for mesh in model.meshes:
        print("  mesh  %-34s %s" % (mesh.file, config["meshes"].get(mesh.file, "split")))
    for key in sorted(stats):
        regions = ", ".join("%s %d" % (r, c) for r, c in sorted(stats[key].items(), key=lambda x: -x[1]))
        print("  mat   %-34s %-8s (%s)" % (key, config["materials"].get(key, "split"), regions))
    for part, tris in sorted(parts.items()):
        info = config["parts"].get(part, {})
        print("  part  %-12s %-9s %6d triangles  %s" % (part, info.get("type", "?"), len(tris), info.get("name", "")))
    missing = [b for b in ("ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Pelvis") if b not in model.skeleton.index]
    if missing:
        print("  WARNING: no %s bone. Bonemerging needs the ValveBiped skeleton; this model won't line up." % ", ".join(missing))


# ---------------------------------------------------------------------------------------------
# build
# ---------------------------------------------------------------------------------------------


def q(text):
    return '"%s"' % text


def copied_lines(model, *cmds):
    return [st.raw for st in model.statements if st.cmd in cmds]


def texturegroup_for(model, materials):
    name, rows = qc_texturegroups(model.statements)
    if len(rows) < 2:
        return []
    used = {mat_key(m) for m in materials}
    columns = [i for i, m in enumerate(rows[0]) if mat_key(m) in used]
    if not columns:
        return []
    out = ['$texturegroup %s' % q(name), "{"]
    for row in rows:
        out.append("\t{ %s }" % " ".join(q(row[i]) for i in columns if i < len(row)))
    out.append("}")
    return out


def jigglebones_for(model, bones):
    out = []
    for st in model.statements:
        if st.cmd == "$jigglebone" and st.args and st.args[0] in bones:
            out.append(st.raw)
    return out


def part_qc(model, config, part, smd_name, triangles, modelname):
    used_bones = set()
    for _, verts in triangles:
        for _, _, links in verts:
            for bone, weight in links:
                if weight > 0:
                    used_bones.add(model.skeleton.names[bone])
    lines = ["// Generated by tools/outfit/mrp_outfit.py from %s (part: %s). Rebuild instead of editing." % (os.path.basename(model.qc_path), part)]
    lines.append("$modelname %s" % q(modelname))
    lines += copied_lines(model, "$cdmaterials")
    surface = qc_value(model.statements, "$surfaceprop")
    lines.append(surface.raw if surface else '$surfaceprop "flesh"')
    lines += copied_lines(model, "$illumposition", "$mostlyopaque", "$ambientboost", "$casttextureshadows")

    flex_block = None
    if config["parts"][part].get("type") == "head":
        # Keep the face's flexes and eyeballs: reuse the $model block of the mesh the head mostly came from.
        counts = {}
        for mesh in model.meshes:
            if mesh.kind == "model" and mesh.statement.block:
                ids = {id(t) for t in model.smds.get(mesh.file, [])}
                counts[mesh.file] = sum(1 for t in triangles if id(t) in ids)
        if counts and max(counts.values()) > 0:
            best = max(counts, key=counts.get)
            flex_block = next(m.statement.block for m in model.meshes if m.file == best)
    if flex_block:
        lines.append("$model %s %s {%s}" % (q(part), q(smd_name), flex_block))
    else:
        lines.append("$body %s %s" % (q(part), q(smd_name)))

    lines += texturegroup_for(model, {m for m, _ in triangles})
    lines += copied_lines(model, "$definebone")
    lines += [st.raw for st in model.statements if st.cmd == "$include" and "definebone" in " ".join(st.args).lower()]
    lines += jigglebones_for(model, used_bones)
    lines.append("$sequence %s %s fps 1" % (q("idle"), q(smd_name)))
    return "\n".join(lines) + "\n"


def find_gmod(explicit):
    candidates = []
    if explicit:
        candidates.append(explicit)
    if os.environ.get("MRP_GMOD"):
        candidates.append(os.environ["MRP_GMOD"])
    if os.name == "nt":
        steam = None
        try:
            import winreg
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
                steam = winreg.QueryValueEx(key, "SteamPath")[0]
        except OSError:
            pass
        roots = [steam] if steam else []
        roots += [r"C:\Program Files (x86)\Steam", r"C:\Program Files\Steam"]
        for root in roots:
            if not root:
                continue
            candidates.append(os.path.join(root, "steamapps", "common", "GarrysMod"))
            vdf = os.path.join(root, "steamapps", "libraryfolders.vdf")
            if os.path.exists(vdf):
                with open(vdf, encoding="utf-8", errors="replace") as f:
                    for lib in re.findall(r'"path"\s+"([^"]+)"', f.read()):
                        candidates.append(os.path.join(lib.replace("\\\\", "\\"), "steamapps", "common", "GarrysMod"))
    for path in candidates:
        if path and os.path.exists(os.path.join(path, "bin", "studiomdl.exe")) or (path and os.path.exists(os.path.join(path, "bin", "win64", "studiomdl.exe"))):
            return path
    return None


def studiomdl_exe(gmod):
    for rel in (("bin", "studiomdl.exe"), ("bin", "win64", "studiomdl.exe")):
        path = os.path.join(gmod, *rel)
        if os.path.exists(path):
            return path
    raise SystemExit("No studiomdl.exe under %s" % gmod)


def compile_qc(qc_file, modelname, args):
    """Compiles one QC and moves the result into the addon folder. Returns True on success."""
    game = os.path.join(args.gmod_path, "garrysmod")
    cmd = [studiomdl_exe(args.gmod_path), "-game", game, "-nop4", "-verbose", os.path.basename(qc_file)]
    result = subprocess.run(cmd, cwd=os.path.dirname(qc_file), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True, errors="replace")
    log = qc_file + ".log"
    with open(log, "w", encoding="utf-8") as f:
        f.write(result.stdout)
    if result.returncode != 0 or "ERROR" in result.stdout:
        errors = [l for l in result.stdout.splitlines() if "ERROR" in l][:5]
        print("    studiomdl failed for %s:\n      %s\n    full log: %s" % (modelname, "\n      ".join(errors) or "(no error line)", log))
        return False
    stem = os.path.splitext(modelname)[0]
    src_dir = os.path.join(game, "models", os.path.dirname(stem))
    dst_dir = os.path.join(args.addon, "models", os.path.dirname(stem))
    if os.path.normcase(os.path.abspath(src_dir)) != os.path.normcase(os.path.abspath(dst_dir)):
        os.makedirs(dst_dir, exist_ok=True)
        base = os.path.basename(stem)
        for f in os.listdir(src_dir):
            if f.split(".")[0] == base:
                shutil.move(os.path.join(src_dir, f), os.path.join(dst_dir, f))
    return True


def lua_string(value):
    return '"%s"' % str(value).replace("\\", "\\\\").replace('"', '\\"')


def lua_list(values):
    return "{" + ", ".join(lua_string(v) for v in values) + "}"


def build_lua(config, built, model):
    ident, rig = config["id"], config["rig"]
    lines = [
        "--[[",
        "\tGenerated by tools/outfit/mrp_outfit.py from %s" % (config.get("source") or os.path.basename(model.qc_path)),
        "\ton %s. Change names, prices and slots in %s and build again" % (datetime.date.today().isoformat(), os.path.basename(config_path_for(model.qc_path))),
        "\tinstead of editing this file; a rebuild overwrites it.",
        "]]",
        "",
    ]
    source = config.get("source")
    head = next((p for p, info in config["parts"].items() if info.get("type") == "head" and p in built), None)
    hands = next((p for p, info in config["parts"].items() if info.get("type") == "hands" and p in built), None)
    if head:
        info = config["parts"][head]
        lines.append("ix.outfit.RegisterHead(%s, {" % lua_string(ident))
        lines.append("\tname = %s," % lua_string(info.get("name", pretty(ident))))
        lines.append("\trig = %s," % lua_string(rig))
        lines.append("\tmodel = %s," % lua_string(built[head]))
        if hands:
            lines.append("\thands = %s," % lua_string(built[hands]))
        if info.get("skin") is not None:
            lines.append("\tskin = %d," % int(info["skin"]))
        if info.get("gender"):
            lines.append("\tgender = %s," % lua_string(info["gender"]))
        if info.get("factions"):
            lines.append("\tfactions = %s," % lua_list(info["factions"]))
        if source:
            lines.append("\tsource = %s," % lua_string(source))
        lines.append("})")
        lines.append("")
    for part in sorted(built):
        info = config["parts"][part]
        kind = info.get("type")
        if kind == "default":
            lines.append("ix.outfit.RegisterDefault(%s, %s, {model = %s})" % (lua_string(rig), lua_string(info.get("slot", part)), lua_string(built[part])))
            lines.append("")
        elif kind == "clothing":
            lines.append("ix.outfit.RegisterClothing(%s, {" % lua_string("%s_%s" % (ident, part)))
            lines.append("\tname = %s," % lua_string(info.get("name", pretty(part))))
            if info.get("description"):
                lines.append("\tdescription = %s," % lua_string(info["description"]))
            lines.append("\tslot = %s," % lua_string(info.get("slot", part)))
            lines.append("\trig = %s," % lua_string(rig))
            lines.append("\tmodel = %s," % lua_string(built[part]))
            lines.append("\tprice = %d," % int(info.get("price", 0)))
            if info.get("hides"):
                lines.append("\thides = %s," % lua_list(info["hides"]))
            if info.get("lines"):
                lines.append("\tlines = %s," % lua_list(info["lines"]))
            if source:
                lines.append("\tsource = %s," % lua_string(source))
            lines.append("})")
            lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def check_rig(config, model, parts):
    path = os.path.join(RIG_DIR, "%s.json" % config["rig"])
    if not os.path.exists(path):
        print("  note: no rigs/%s.json yet (run the rig command once), so bones weren't checked against the rig." % config["rig"])
        return
    with open(path, encoding="utf-8") as f:
        rig_bones = set(json.load(f)["bones"])
    missing = set()
    for tris in parts.values():
        for _, verts in tris:
            for _, _, links in verts:
                for bone, weight in links:
                    name = model.skeleton.names[bone]
                    if weight > 0 and name not in rig_bones:
                        missing.add(name)
    if missing:
        print("  note: %d bone(s) aren't on the %s rig and won't follow its animation: %s" % (len(missing), config["rig"], ", ".join(sorted(missing)[:8])))
        print("        (fine for jiggle bones like hair or coat tails; a problem for body bones)")


def validate_config(config, path):
    problems = []
    for part, info in config.get("parts", {}).items():
        kind = info.get("type")
        if kind not in ("head", "hands", "clothing", "default", "ignore"):
            problems.append("part %s: type must be head, hands, clothing, default or ignore" % part)
        if kind in ("clothing", "default") and info.get("slot", part) not in SLOTS:
            problems.append("part %s: slot %r isn't one of %s" % (part, info.get("slot", part), ", ".join(SLOTS)))
        for slot in info.get("hides", []):
            if slot not in SLOTS + ["hands"]:
                problems.append("part %s: hides %r isn't a slot" % (part, slot))
        if not re.match(r"^[a-z0-9_]+$", part):
            problems.append("part %s: use lowercase letters, digits and _ only" % part)
    if not re.match(r"^[a-z0-9_]+$", config.get("id", "")):
        problems.append("id: use lowercase letters, digits and _ only")
    if problems:
        raise SystemExit("%s:\n  %s" % (path, "\n  ".join(problems)))


def build_one(config_path, args):
    with open(config_path, encoding="utf-8") as f:
        config = json.load(f)
    validate_config(config, config_path)
    # <model>.outfit.json sits next to <model>.qc
    qc_path = config_path[: -len(".outfit.json")] + ".qc"
    model = Model(qc_path)
    parts, stats = assign(model, config)
    report(model, config, parts, stats)
    check_rig(config, model, parts)

    built, failed = {}, []
    for part, triangles in sorted(parts.items()):
        modelname = "mafiarp/parts/%s/%s.mdl" % (config["id"], part)
        smd_name = "%s%s_%s.smd" % (PREFIX, config["id"], part)
        qc_name = "%s%s_%s.qc" % (PREFIX, config["id"], part)
        write_smd(os.path.join(model.dir, smd_name), model.skeleton, triangles)
        with open(os.path.join(model.dir, qc_name), "w", encoding="utf-8", newline="\n") as f:
            f.write(part_qc(model, config, part, smd_name, triangles, modelname))
        if args.no_compile or compile_qc(os.path.join(model.dir, qc_name), modelname, args):
            built[part] = "models/" + modelname
        else:
            failed.append(part)

    lua_dir = args.lua or DEFAULT_LUA_DIR
    os.makedirs(lua_dir, exist_ok=True)
    lua_path = os.path.join(lua_dir, "sh_%s.lua" % config["id"])
    with open(lua_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(build_lua(config, built, model))
    print("  %s %d part(s)%s; registered in %s" % ("wrote" if args.no_compile else "compiled", len(built),
          (" (%d failed: %s)" % (len(failed), ", ".join(failed))) if failed else "", lua_path))
    return not failed


# ---------------------------------------------------------------------------------------------
# rig
# ---------------------------------------------------------------------------------------------

RIG_DROP = {"$body", "$model", "$bodygroup", "$lod", "$shadowlod", "$texturegroup", "$modelname", "$cdmaterials", "$bonemerge"}
NODRAW_VMT = '"VertexLitGeneric"\n{\n\t"$basetexture" "tools/toolsnodraw"\n\t"$no_draw" 1\n}\n'


def build_rig(args):
    model = Model(args.qc)
    main = [m for m in model.meshes if m.kind != "bodygroup" or m.option == 0]
    if not main:
        raise SystemExit("No meshes in %s" % args.qc)
    model.load([m.file for m in main])
    skeleton = model.skeleton
    if "ValveBiped.Bip01_Pelvis" not in skeleton.index:
        raise SystemExit("%s doesn't use the ValveBiped skeleton; pick a standard player model for the rig." % args.qc)

    # One speck of a triangle per bone, fully weighted to it, so studiomdl keeps every bone
    # (parts bonemerge onto them by name) while nothing is visible.
    triangles = []
    for i, (x, y, z) in enumerate(skeleton.world_positions()):
        verts = []
        for dx, dy in ((0, 0), (0.02, 0), (0, 0.02)):
            geo = ["%.6f" % (x + dx), "%.6f" % (y + dy), "%.6f" % z, "0", "0", "1", "0", "0"]
            verts.append((i, geo, [(i, 1.0)]))
        triangles.append(("mrp_nodraw", verts))

    name = safe_id(args.name)
    smd_name = "%srig_%s.smd" % (PREFIX, name)
    qc_name = "%srig_%s.qc" % (PREFIX, name)
    modelname = "mafiarp/rig/%s.mdl" % name
    write_smd(os.path.join(model.dir, smd_name), skeleton, triangles)

    lines = ["// Generated by tools/outfit/mrp_outfit.py: the invisible %s rig, from %s." % (name, os.path.basename(args.qc)),
             "$modelname %s" % q(modelname), '$cdmaterials "models/mafiarp/rig/"', "$body %s %s" % (q("rig"), q(smd_name))]
    lines += [st.raw for st in model.statements if st.cmd not in RIG_DROP]
    lines += ["$bonemerge %s" % q(b) for b in skeleton.names]
    with open(os.path.join(model.dir, qc_name), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")

    vmt_dir = os.path.join(args.addon, "materials", "models", "mafiarp", "rig")
    os.makedirs(vmt_dir, exist_ok=True)
    with open(os.path.join(vmt_dir, "mrp_nodraw.vmt"), "w", encoding="utf-8", newline="\n") as f:
        f.write(NODRAW_VMT)

    os.makedirs(RIG_DIR, exist_ok=True)
    with open(os.path.join(RIG_DIR, "%s.json" % name), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"name": name, "from": model.source, "bones": skeleton.names}, f, indent="\t")
        f.write("\n")

    ok = args.no_compile or compile_qc(os.path.join(model.dir, qc_name), modelname, args)
    lua_dir = args.lua or DEFAULT_LUA_DIR
    os.makedirs(lua_dir, exist_ok=True)
    lua = ["-- Generated by tools/outfit/mrp_outfit.py rig from %s." % (model.source or os.path.basename(args.qc)),
           "-- The invisible player model every %s part is bonemerged onto." % name, "",
           "ix.outfit.RegisterRig(%s, {" % lua_string(name), "\tmodel = %s," % lua_string("models/" + modelname)]
    if args.gender:
        lua.append("\tgender = %s," % lua_string(args.gender))
    lua.append("})")
    with open(os.path.join(lua_dir, "sh_rig_%s.lua" % name), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lua) + "\n")
    print("%s rig %s with %d bones%s." % ("Wrote" if args.no_compile else "Built", name, len(skeleton.names), "" if ok else " (compile FAILED, see the log)"))
    return ok


# ---------------------------------------------------------------------------------------------
# unpack
# ---------------------------------------------------------------------------------------------


def unpack(args):
    gmod = find_gmod(args.gmod)
    gmad = gmod and os.path.join(gmod, "bin", "gmad.exe")
    if not gmad or not os.path.exists(gmad):
        raise SystemExit("Couldn't find Garry's Mod's bin/gmad.exe. Pass --gmod, or unpack with Crowbar's Unpack tab.")
    found = []
    for root, _, files in os.walk(args.target):
        found += [os.path.join(root, f) for f in files if f.lower().endswith(".gma")]
    if not found:
        raise SystemExit("No .gma files in %s (.bin Workshop files need Crowbar's Unpack tab)." % args.target)
    for gma in sorted(found):
        out = os.path.join(args.out, safe_id(os.path.splitext(os.path.basename(gma))[0]))
        subprocess.run([gmad, "extract", "-file", gma, "-out", out], stdout=subprocess.DEVNULL)
        models = []
        for root, _, files in os.walk(out):
            models += [os.path.join(root, f) for f in files if f.lower().endswith(".mdl")]
        print("%s: %d model(s)" % (os.path.basename(gma), len(models)))
    print("\nNow decompile the player models with Crowbar (see README), then run scan.")
    return 0


# ---------------------------------------------------------------------------------------------


def resolve_paths(args, need_gmod):
    args.gmod_path = None
    if need_gmod and not args.no_compile:
        args.gmod_path = find_gmod(args.gmod)
        if not args.gmod_path:
            raise SystemExit("Couldn't find Garry's Mod (bin/studiomdl.exe). Pass --gmod \"C:/.../GarrysMod\", or --no-compile.")
    if not args.addon:
        base = args.gmod_path or os.path.join(HERE, "out")
        args.addon = os.path.join(base, "garrysmod", "addons", "mafiarp_outfits") if args.gmod_path else os.path.join(base, "mafiarp_outfits")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)

    def common(p):
        p.add_argument("--gmod", help="Garry's Mod install folder (the one with bin/ and garrysmod/)")
        p.add_argument("--addon", help="where compiled models go (default: garrysmod/addons/mafiarp_outfits)")
        p.add_argument("--lua", help="where the registration .lua files go (default: the mafiaoutfit plugin's parts/)")
        p.add_argument("--no-compile", action="store_true", help="write .smd/.qc/.lua only, don't run studiomdl")

    p = sub.add_parser("unpack", help="extract Workshop .gma files with Garry's Mod's gmad")
    p.add_argument("target", help="folder with .gma files (e.g. steamapps/workshop/content/4000)")
    p.add_argument("--out", default="unpacked", help="where to extract to (default: ./unpacked)")
    p.add_argument("--gmod", help="Garry's Mod install folder")

    p = sub.add_parser("rig", help="build an invisible rig from a decompiled player model")
    p.add_argument("qc")
    p.add_argument("--name", required=True, help="rig id, e.g. male or female")
    p.add_argument("--gender", help="Gender dropdown value heads on this rig get, e.g. Male")
    common(p)

    p = sub.add_parser("scan", help="guess how to cut models; writes <model>.outfit.json")
    p.add_argument("target", help="a decompiled .qc or a folder of them")
    p.add_argument("--rig", help="rig id for these models (default: guessed, male unless the name says female)")
    p.add_argument("--force", action="store_true", help="overwrite existing .outfit.json files")

    p = sub.add_parser("build", help="cut, compile and register; scans first if a model has no .outfit.json")
    p.add_argument("target", help="a .outfit.json, a .qc, or a folder")
    p.add_argument("--rig", help="rig id for models scanned on the way")
    p.add_argument("--force", action="store_true", help=argparse.SUPPRESS)
    common(p)

    args = parser.parse_args(argv)

    if args.command == "unpack":
        return unpack(args)

    if args.command == "rig":
        resolve_paths(args, True)
        return 0 if build_rig(args) else 1

    if args.command == "scan":
        qcs = find_qcs(args.target)
        if not qcs:
            raise SystemExit("No .qc files in %s" % args.target)
        for qc in qcs:
            scan_one(qc, args)
        print("\nReview the .outfit.json files, then run build.")
        return 0

    resolve_paths(args, True)
    if args.target.endswith(".outfit.json"):
        configs = [args.target]
    else:
        configs = []
        args.force = False
        for qc in find_qcs(args.target):
            if not os.path.exists(config_path_for(qc)):
                scan_one(qc, args)
            configs.append(config_path_for(qc))
    good = all([build_one(c, args) for c in configs])
    if not args.no_compile:
        print("\nModels are in %s. Restart the server (or change map) to load the new Lua." % args.addon)
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
