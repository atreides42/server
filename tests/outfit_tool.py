#!/usr/bin/env python3
"""
Checks tools/outfit/mrp_outfit.py on a small made-up model laid out the way Crowbar decompiles one:
a $model head with an eyeball, a one-texture body, a tie, a glasses bodygroup, skins, jiggle bones.
Runs scan, build and rig with --no-compile, checks what they wrote, and leaves the generated
Lua at the path given as argv[1] so the Lua harness can load it into the mock server.
"""
import json, os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "..", "tools", "outfit", "mrp_outfit.py")
OUT_LUA = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else None

BONES = [  # name, parent, local position
    ("ValveBiped.Bip01_Pelvis", -1, (0, 0, 38)),
    ("ValveBiped.Bip01_Spine", 0, (0, 0, 4)),
    ("ValveBiped.Bip01_Spine2", 1, (0, 0, 10)),
    ("ValveBiped.Bip01_Spine4", 2, (0, 0, 8)),
    ("ValveBiped.Bip01_Neck1", 3, (0, 0, 4)),
    ("ValveBiped.Bip01_Head1", 4, (0, 0, 4)),
    ("ValveBiped.Bip01_R_Clavicle", 3, (0, -3, 0)),
    ("ValveBiped.Bip01_R_UpperArm", 6, (0, -5, 0)),
    ("ValveBiped.Bip01_R_Forearm", 7, (0, -11, 0)),
    ("ValveBiped.Bip01_R_Hand", 8, (0, -11, 0)),
    ("ValveBiped.Bip01_R_Finger1", 9, (0, -3, 0)),
    ("ValveBiped.Bip01_R_Thigh", 0, (0, -4, 0)),
    ("ValveBiped.Bip01_R_Calf", 11, (0, 0, -17)),
    ("ValveBiped.Bip01_R_Foot", 12, (0, 0, -16)),
    ("ValveBiped.Bip01_R_Toe0", 13, (4, 0, -3)),
    ("hair_jiggle", 5, (0, 0, 6)),
]
IDX = {b[0]: i for i, b in enumerate(BONES)}


def header():
    out = ["version 1", "nodes"]
    out += ['%d "%s" %d' % (i, n, p) for i, (n, p, _) in enumerate(BONES)]
    out += ["end", "skeleton", "time 0"]
    out += ["%d %g %g %g 0 0 0" % ((i,) + pos) for i, (_, _, pos) in enumerate(BONES)]
    out += ["end", "triangles"]
    return out


def tri(material, bone, weights=None):
    links = weights or [(IDX[bone], 1.0)]
    line = "%d 0 0 0 0 0 1 0 0 %d %s" % (links[0][0], len(links), " ".join("%d %g" % l for l in links))
    return [material, line, line, line]


def smd(path, tris):
    lines = header()
    for t in tris:
        lines += t
    lines.append("end")
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")


QC = r'''// Created by Crowbar 0.74
$modelname "player\fixture\fixture_man.mdl"

$model "head" "fixture_head.smd" {
	eyeball "eye_right" "ValveBiped.Bip01_Head1" -1.2 -3.5 66 "fixture_eyeball_r" 1 4 "pupil_r" 0.63
	mouth 0 "mouth" "ValveBiped.Bip01_Head1" 0 1 0
}
$body "body" "fixture_body.smd"
$bodygroup "glasses"
{
	blank
	studio "fixture_glasses.smd"
}
$lod 1
{
	replacemodel "fixture_body.smd" "fixture_body_lod1.smd"
}

$surfaceprop "flesh"
$contents "solid"
$illumposition 0 0 35
$eyeposition 0 -3 66
$cdmaterials "models\fixture\"
$texturegroup "skinfamilies"
{
	{ "fixture_face" "fixture_body" }
	{ "fixture_face_tan" "fixture_body_dark" }
}
$attachment "eyes" "ValveBiped.Bip01_Head1" 3.4 -3.2 0 rotate 0 -80 -90
$definebone "ValveBiped.Bip01_Pelvis" "" 0 0 38 0 0 0 0 0 0 0 0 0
$jigglebone "hair_jiggle"
{
	is_flexible { length 6 tip_mass 0 }
}
$hboxset "default"
$hbox 1 "ValveBiped.Bip01_Head1" -1 -5 -4 8 4 4
$includemodel "m_anm.mdl"
$sequence "ragdoll" "fixture_anims\ragdoll.smd" { fps 30 activity "ACT_DIERAGDOLL" 1 }
$collisionjoints "fixture_physics.smd"
{
	$mass 90
	$rootbone "valvebiped.bip01_pelvis"
}
'''


def make_fixture(folder):
    smd(os.path.join(folder, "fixture_head.smd"), [
        tri("fixture_face", "ValveBiped.Bip01_Head1"), tri("fixture_face", "ValveBiped.Bip01_Head1"),
        tri("fixture_face", "ValveBiped.Bip01_Neck1"),
        tri("fixture_eyeball_r", "ValveBiped.Bip01_Head1"),
        tri("fixture_hair", "hair_jiggle"),
    ])
    body = []
    body += [tri("fixture_body", "ValveBiped.Bip01_Spine2")] * 4                     # shirt front
    body += [tri("fixture_body", "ValveBiped.Bip01_R_UpperArm")] * 2                 # sleeves
    body += [tri("fixture_body", "ValveBiped.Bip01_R_Hand"), tri("fixture_body", "ValveBiped.Bip01_R_Finger1")]
    body += [tri("fixture_body", "ValveBiped.Bip01_R_Thigh")] * 3
    body += [tri("fixture_body", "ValveBiped.Bip01_R_Foot"), tri("fixture_body", "ValveBiped.Bip01_R_Toe0")]
    # a wrist triangle split between hand (0.7) and forearm (0.3) goes with the hand
    body += [tri("fixture_body", None, [(IDX["ValveBiped.Bip01_R_Hand"], 0.7), (IDX["ValveBiped.Bip01_R_Forearm"], 0.3)])]
    body += [tri("Fixture_Tie.bmp", "ValveBiped.Bip01_Spine4")]
    smd(os.path.join(folder, "fixture_body.smd"), body)
    smd(os.path.join(folder, "fixture_glasses.smd"), [tri("fixture_glasses", "ValveBiped.Bip01_Head1")])
    with open(os.path.join(folder, "fixture_man.qc"), "w") as f:
        f.write(QC)


def run(*args):
    result = subprocess.run([sys.executable, TOOL] + list(args), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    if result.returncode != 0:
        print(result.stdout)
        raise SystemExit("FAIL tool: %s" % " ".join(args))
    return result.stdout


def count_tris(path):
    text = open(path).read().split("triangles\n", 1)[1]
    return (len(text.strip().splitlines()) - 1) // 4


failures = []


def check(cond, name):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        failures.append(name)


def main():
    work = tempfile.mkdtemp(prefix="mrp_outfit_")
    try:
        make_fixture(work)
        qc = os.path.join(work, "fixture_man.qc")
        lua = os.path.join(work, "lua")
        out = run("scan", qc)
        cfg = json.load(open(os.path.join(work, "fixture_man.outfit.json")))
        check(cfg["id"] == "fixture_man" and cfg["rig"] == "male", "tool: id and rig guessed")
        check(cfg["source"] == "models/player/fixture/fixture_man.mdl", "tool: source model path")
        check(cfg["materials"]["fixture_tie"] == "neck", "tool: tie guessed as a neck accessory")
        check(cfg["materials"]["fixture_body"] == "split" and cfg["materials"]["fixture_face"] == "head", "tool: atlas split, face to head")
        check(cfg["meshes"]["fixture_glasses.smd"] == "ignore", "tool: alternate bodygroup option left out")
        check(set(cfg["parts"]) == {"head", "hands", "shirt", "pants", "shoes", "neck"}, "tool: parts found " + ",".join(sorted(cfg["parts"])))

        # Requested edits: the glasses become an accessory, the shoes are the rig's default.
        cfg["meshes"]["fixture_glasses.smd"] = "glasses"
        cfg["parts"]["glasses"] = {"type": "clothing", "slot": "eyewear", "name": "Aviators", "price": 45}
        cfg["parts"]["shoes"]["type"] = "default"
        cfg["parts"]["head"]["name"] = "Fixture Man"
        json.dump(cfg, open(os.path.join(work, "fixture_man.outfit.json"), "w"), indent="\t")

        run("build", os.path.join(work, "fixture_man.outfit.json"), "--no-compile", "--lua", lua)
        part = lambda p, ext: os.path.join(work, "mrp_fixture_man_%s.%s" % (p, ext))
        check(count_tris(part("head", "smd")) == 5, "tool: head has face, neck, eye and hair")
        check(count_tris(part("hands", "smd")) == 3, "tool: hands include the wrist triangle")
        check(count_tris(part("shirt", "smd")) == 6, "tool: shirt has torso and sleeves")
        check(count_tris(part("pants", "smd")) == 3 and count_tris(part("shoes", "smd")) == 2, "tool: pants and shoes")
        check(count_tris(part("neck", "smd")) == 1 and count_tris(part("glasses", "smd")) == 1, "tool: tie and glasses")
        head_qc = open(part("head", "qc")).read()
        check('$model "head" "mrp_fixture_man_head.smd"' in head_qc and "eyeball" in head_qc, "tool: head keeps its eyeball block")
        check('{ "fixture_face" }' in head_qc and '{ "fixture_face_tan" }' in head_qc, "tool: head keeps its skins, face column only")
        check("$jigglebone" in head_qc and "$jigglebone" not in open(part("shirt", "qc")).read(), "tool: jiggle bones only where used")
        check('$modelname "mafiarp/parts/fixture_man/shirt.mdl"' in open(part("shirt", "qc")).read(), "tool: part model path")
        shirt_qc = open(part("shirt", "qc")).read()
        check("$lod" not in shirt_qc and "$includemodel" not in shirt_qc and "$collisionjoints" not in shirt_qc, "tool: parts carry no physics, lods or anims")

        gen = open(os.path.join(lua, "sh_fixture_man.lua")).read()
        check('ix.outfit.RegisterHead("fixture_man"' in gen and 'hands = "models/mafiarp/parts/fixture_man/hands.mdl"' in gen, "tool: head registered with its hands")
        check('ix.outfit.RegisterClothing("fixture_man_glasses"' in gen and 'slot = "eyewear"' in gen, "tool: glasses registered")
        check('ix.outfit.RegisterDefault("male", "shoes"' in gen, "tool: shoes as the rig default")
        check('hides = {"shirt"}' not in gen or "jacket" in gen, "tool: hides only on jackets")

        out = run("rig", qc, "--name", "male", "--gender", "Male", "--no-compile", "--lua", lua, "--addon", os.path.join(work, "addon"))
        rig_qc = open(os.path.join(work, "mrp_rig_male.qc")).read()
        check('$modelname "mafiarp/rig/male.mdl"' in rig_qc and "fixture_body.smd" not in rig_qc and "eyeball" not in rig_qc, "tool: rig drops the meshes")
        check("$includemodel" in rig_qc and "$collisionjoints" in rig_qc and "$hbox" in rig_qc and "$sequence" in rig_qc, "tool: rig keeps anims, physics and hitboxes")
        check(rig_qc.count("$bonemerge") == len(BONES), "tool: every bone marked for bonemerge")
        check(count_tris(os.path.join(work, "mrp_rig_male.smd")) == len(BONES), "tool: one invisible speck per bone")
        rig_smd = open(os.path.join(work, "mrp_rig_male.smd")).read()
        check(re.search(r"\n5 0\.000000 0\.000000 68\.000000", rig_smd) is not None, "tool: specks sit at the bones (head at z 68)")
        check(os.path.exists(os.path.join(work, "addon", "materials", "models", "mafiarp", "rig", "mrp_nodraw.vmt")), "tool: nodraw material written")
        check('ix.outfit.RegisterRig("male"' in open(os.path.join(lua, "sh_rig_male.lua")).read(), "tool: rig registered")
        rig_json = os.path.join(HERE, "..", "tools", "outfit", "rigs", "male.json")
        if os.path.exists(rig_json):
            os.remove(rig_json)  # written by the rig command; the real one comes from the real rig model

        if OUT_LUA:
            os.makedirs(os.path.dirname(OUT_LUA), exist_ok=True)
            shutil.copy(os.path.join(lua, "sh_fixture_man.lua"), OUT_LUA)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print("%d tool checks failed" % len(failures) if failures else "tool checks passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
