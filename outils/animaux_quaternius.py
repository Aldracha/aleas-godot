#!/usr/bin/env python3
"""Prépare pour le jeu les animaux animés de Quaternius (CC0, https://quaternius.com, « Animated Animals ») :

  python -I outils/animaux_quaternius.py <dossier des .fbx>          (Python avec le module « bpy » : pip install bpy)

Écrit modeles/animaux/<nom>.glb (un seul maillage, couleurs dans les sommets, huit animations aux noms du jeu) et
donnees/p28_animaux.json (hauteur au garrot, vitesse des allures : pour que les pattes ne glissent pas).
"""
import json, math, os, pathlib, sys
import bpy
from mathutils import Vector

ICI = pathlib.Path(__file__).resolve().parent.parent
SORTIE = ICI / "modeles" / "animaux"
NOMS = {"Horse": "cheval", "Horse_White": "cheval_blanc", "Donkey": "ane", "Cow": "vache", "Bull": "boeuf", "Stag": "cerf", "Deer": "biche", "Fox": "renard", "Wolf": "loup",
        "Husky": "husky", "ShibaInu": "shiba", "Alpaca": "alpaga"}
# modèles sans espèce dans le jeu : seulement dans le mode créatif
ESPECES = {"cheval_blanc": {"nom": "Cheval blanc", "forme": {"L": 1.75, "H": 1.52, "broute": True}}, "alpaga": {"nom": "Alpaga", "forme": {"L": 1.1, "H": 0.95, "broute": True}},
           "husky": {"nom": "Chien gris", "forme": {"L": 0.8, "H": 0.6}}, "shiba": {"nom": "Chien roux", "forme": {"L": 0.6, "H": 0.46}}}
# robes au choix d'une espèce du jeu (le serveur en tire une à la naissance ; la plus courante est répétée)
ROBES = {"cheval": ["", "", "cheval_blanc"], "chien": ["", "shiba"]}
ANIMS = {"Idle": "repos", "Idle_2": "repos2", "Eating": "broute", "Walk": "marche", "Gallop": "galop", "Attack": "coup", "Attack_Headbutt": "coup", "Death": "mort", "Idle_HitReact_Left": "touche"}


def preparer(f):
    nom = NOMS[f.stem]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.fbx_import(filepath=str(f))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    corps = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.vertex_groups))
    autres = [o for o in bpy.data.objects if o.type == "MESH" and o is not corps]
    for o in autres:                                      # les bois du cerf : accrochés à la tête, puis soudés au corps
        M = corps.matrix_world.inverted() @ o.matrix_world
        o.parent = None
        o.data.transform(M)
        o.matrix_world = corps.matrix_world.copy()
        g = o.vertex_groups.new(name="Head")
        g.add(range(len(o.data.vertices)), 1.0, "REPLACE")
    for o in [corps] + autres:                            # la couleur de chaque matière passe dans les sommets
        while o.data.color_attributes:                    # la biche en porte déjà une, toute blanche
            o.data.color_attributes.remove(o.data.color_attributes[0])
        c = o.data.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
        for p in o.data.polygons:
            m = o.data.materials[p.material_index]
            oeil = "ye" in m.name and max(m.diffuse_color[:3]) < 0.1
            for i in p.loop_indices:
                c.data[i].color = (*m.diffuse_color[:3], 0.0 if oeil else 1.0)
        o.data.color_attributes.active_color = c
    if autres:
        bpy.ops.object.select_all(action="DESELECT")
        for o in [corps] + autres:
            o.select_set(True)
        bpy.context.view_layer.objects.active = corps
        bpy.ops.object.join()
    mat = bpy.data.materials.new("animal")
    corps.data.materials.clear()
    corps.data.materials.append(mat)
    for p in corps.data.polygons:
        p.material_index = 0
    corps.name = "corps"
    # hauteur au garrot : le dos au-dessus des épaules, sans le cou ni la tête
    noms_g = {g.index: g.name for g in corps.vertex_groups}
    ep = arm.matrix_world @ arm.data.bones["FrontShoulder.L"].head_local
    W = corps.matrix_world
    dos, tout = 0.0, 0.0
    for v in corps.data.vertices:
        p = W @ v.co
        tout = max(tout, p.z)
        g = max(v.groups, key=lambda g: g.weight, default=None)
        n = noms_g.get(g.group, "") if g else ""
        if not any(k in n for k in ("Neck", "Head", "Ear", "Tail")) and p.y > ep.y - 0.1:
            dos = max(dos, p.z)
    # seuls les os qui portent de la peau, et les huit animations utiles
    porte = {noms_g[g.group] for v in corps.data.vertices for g in v.groups if g.weight > 0.001}
    for b in arm.data.bones:
        b.use_deform = b.name in porte
    arm.data.pose_position = "POSE"
    fps = bpy.context.scene.render.fps
    garde, infos = {}, {}
    for a in list(bpy.data.actions):
        court = ANIMS.get(a.name.split("|")[-1])
        if court is None or court in garde:
            bpy.data.actions.remove(a)
            continue
        a.name = court
        garde[court] = a
    pattes = [b for b in arm.data.bones if b.name.endswith("LowerLeg.L") or b.name.endswith("LowerLeg.R")]
    for court in ("marche", "galop"):
        a = garde[court]
        arm.animation_data.action = a
        if hasattr(arm.animation_data, "action_slot") and a.slots:
            arm.animation_data.action_slot = a.slots[0]
        d, fin = [int(round(x)) for x in a.frame_range]
        traces = {b.name: [] for b in pattes}
        for i in range(d, fin + 1):
            bpy.context.scene.frame_set(i)
            for b in pattes:
                traces[b.name].append(arm.matrix_world @ arm.pose.bones[b.name].tail)
        v = []
        for t in traces.values():                         # pied au sol : il recule à la vitesse de l'animal
            bas, haut = min(p.z for p in t), max(p.z for p in t)
            for p, q in zip(t, t[1:]):
                if max(p.z, q.z) < bas + (haut - bas) * 0.3 and q.y > p.y:
                    v.append((q.y - p.y) * fps)
        v.sort()
        infos[court] = v[len(v) // 2] if v else 0.0
    # couché, à la fin de « mort » : de combien le corps reste au-dessus du sol
    a = garde["mort"]
    arm.animation_data.action = a
    if hasattr(arm.animation_data, "action_slot") and a.slots:
        arm.animation_data.action_slot = a.slots[0]
    bpy.context.scene.frame_set(int(round(a.frame_range[1])))
    ev = corps.evaluated_get(bpy.context.evaluated_depsgraph_get())
    tronc = {i for i, n in noms_g.items() if any(k in n for k in ("Body", "Torso", "Hips", "Back", "Shoulder", "Spine", "UpperLeg"))}
    bas = sorted((ev.matrix_world @ ev.data.vertices[v.index].co).z for v in corps.data.vertices if v.groups and max(v.groups, key=lambda g: g.weight).group in tronc)
    couche = bas[len(bas) // 20]                          # le flanc posé au sol, sans compter les cornes
    arm.animation_data.action = garde["repos"]
    if hasattr(arm.animation_data, "action_slot"):
        arm.animation_data.action_slot = garde["repos"].slots[0]
    SORTIE.mkdir(parents=True, exist_ok=True)
    corps.data.calc_loop_triangles()
    tris = len(corps.data.loop_triangles)
    bpy.ops.export_scene.gltf(filepath=str(SORTIE / (nom + ".glb")), export_format="GLB", export_def_bones=True, export_animation_mode="ACTIONS", export_vertex_color="ACTIVE",
                              export_optimize_animation_size=True, export_frame_step=2, export_tangents=False, export_texcoords=False, export_skins=True, export_yup=True, export_lights=False, export_cameras=False)
    return nom, {"garrot": round(dos, 3), "haut": round(tout, 3), "marche": round(infos["marche"] / dos, 3), "galop": round(infos["galop"] / dos, 3), "couche": round(couche / dos, 3), "os": len(porte), "triangles": tris}


def main():
    R = {}
    for f in sorted(pathlib.Path(sys.argv[-1]).glob("*.fbx")):
        n, e = preparer(f)
        R[n] = e
        print("#", n, e, os.path.getsize(SORTIE / (n + ".glb")) // 1024, "ko", flush=True)
    with open(ICI / "donnees" / "p28_animaux.json", "w", encoding="utf-8") as g:
        json.dump({"_note": "Fichier fabriqué par outils/animaux_quaternius.py. garrot et haut : mètres dans le modèle ; marche, galop : vitesse des pattes, en garrots par seconde ; couche : hauteur du corps mort au-dessus du sol, en garrots.", "modeles": R, "especes": ESPECES, "robes": ROBES}, g, ensure_ascii=False, indent=1)


main()
