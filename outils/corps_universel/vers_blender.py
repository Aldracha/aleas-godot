"""Les personnages de base du jeu dans un fichier Blender, à partir de personnages/corps_universel/ (ce que le jeu affiche vraiment).

  python3 vers_blender.py sortie.blend [/tmp/vetements.json]        (depuis outils/corps_universel/ ; pip install bpy numpy pillow)

Un homme et une femme, avec squelette, réglages du visage et de la silhouette (clés de forme), coiffures, barbes et vêtements.
Chaque coin de face garde le numéro de son point dans le jeu (attribut « point_du_jeu ») : une retouche peut ainsi revenir.
Corps, coiffures et tenues d'origine : Quaternius, CC0 ; nos retouches aussi."""
import glob, json, math, os, struct, sys, tempfile, zlib
import numpy as np
import bpy, bmesh
from mathutils import Vector
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(ICI, "..", "..")
SORTIE = [os.path.abspath(a) for a in sys.argv[1:] if not a.startswith("--")]
lire = lambda f: json.load(open(os.path.join(R, "donnees", f), encoding="utf-8"))
AP, CO = lire("p14_apparence.json"), lire("p25_corps.json")
NOMS = {}
for f in glob.glob(os.path.join(R, "donnees", "*.json")):
    def voir(d):
        if isinstance(d, dict):
            for k, v in d.items():
                if k.startswith("Item_") and isinstance(v, dict) and "nom" in v: NOMS.setdefault(k, v["nom"])
                else: voir(v)
    voir(json.load(open(f, encoding="utf-8")))

z = open(os.path.join(R, "personnages/corps_universel/corps.gz"), "rb").read()
b = zlib.decompress(z[4:], 47)
n0 = struct.unpack("<I", b[:4])[0]
E = json.loads(b[4:4 + n0]); b = b[4 + n0:]
tr = lambda o, t: np.frombuffer(b, t, o[1] // np.dtype(t).itemsize, o[0])
OS, PAR = E["os"], E["parents"]
LIN = lambda h: np.array([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)])
blender = lambda v: np.stack([v[..., 0], -v[..., 2], v[..., 1]], -1)      # y en haut -> z en haut, de face vers -y

bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
S.unit_settings.system = "METRIC"

# ================================================================ images
TMP = tempfile.mkdtemp()
PL = {k: Image.open(os.path.join(R, "personnages/corps_universel/%s.webp" % k)).convert("RGBA") for k in ("matieres", "reliefs")}
T = PL["matieres"].width // 4
_img = {}


def images(c):
    if c in _img: return _img[c]
    bo = (c % 4 * T, c // 4 * T, c % 4 * T + T, c // 4 * T + T)
    nom = E["couches"][c]
    a = PL["matieres"].crop(bo); r = np.asarray(PL["reliefs"].crop(bo), float) / 255
    x, y = r[..., 0] * 2 - 1, r[..., 1] * 2 - 1
    nz = np.sqrt(np.clip(1 - x * x - y * y, .02, 1))
    sorties = {"couleur": a.convert("RGB"), "teinture": a.getchannel("A"),
        "relief": Image.fromarray((np.stack([r[..., 0], r[..., 1], nz * .5 + .5], -1) * 255).astype("uint8")),
        "rugosite": Image.fromarray((np.stack([r[..., 2], r[..., 3], r[..., 2] * 0], -1) * 255).astype("uint8"))}
    d = {}
    for k, im in sorties.items():
        f = os.path.join(TMP, "%s_%s.webp" % (nom, k)); im = im.resize((512, 512), Image.LANCZOS) if nom in ("mailles", "uni", "bois") else im; im.save(f, quality=80 if k == "couleur" else 70, method=6)
        i = bpy.data.images.load(f); i.name = "%s_%s" % (nom, k)
        if k != "couleur": i.colorspace_settings.name = "Non-Color"
        i.pack(); d[k] = i
    _img[c] = d
    return d


# ================================================================ couleurs qu'on change d'un seul endroit
def reglage(nom, hexa):
    g = bpy.data.node_groups.new(nom, "ShaderNodeTree")
    g.interface.new_socket("Couleur", in_out="OUTPUT", socket_type="NodeSocketColor")
    o = g.nodes.new("NodeGroupOutput"); c = g.nodes.new("ShaderNodeRGB"); c.label = nom + " : change-moi"; c.location = (-240, 0)
    c.outputs[0].default_value = (*LIN(hexa), 1)
    g.links.new(c.outputs[0], o.inputs[0])
    return g


peau = tuple(int(int(AP["peaux"][2]["c"][i:i + 2], 16) * k) for i, k in ((0, .82), (2, .74), (4, .68)))
REG = {"peau": reglage("Couleur de peau", "%02x%02x%02x" % peau), "poil": reglage("Couleur des cheveux", AP["couleurs_cheveux"][1]["c"]), "yeux": reglage("Couleur des yeux", AP["yeux"][0]["c"]), "habit": None}
BEAUX = {"peau_m": "Peau homme", "peau_f": "Peau femme", "visage_m": "Visage homme", "visage_f": "Visage femme", "poil_1": "Poil fin", "poil_2": "Poil en mèches", "paysan": "Tenue paysan", "rodeur": "Tenue rôdeur", "oeil": "Œil",
    "etoffe": "Étoffe", "meches": "Mèches", "cuir": "Cuir", "mailles": "Mailles", "matelasse": "Matelassé", "bois": "Bois", "uni": "Uni"}
_mat = {}


def matiere(c, genre):
    if (c, genre) in _mat: return _mat[c, genre]
    m = bpy.data.materials.new(BEAUX[E["couches"][c]] + {"peau": "", "poil": " (poils)", "yeux": " (yeux)", "habit": " (habit)"}[genre])
    m.use_backface_culling = False
    try: m.use_nodes = True
    except Exception: pass
    t = m.node_tree; N, L = t.nodes, t.links
    N.clear()
    def nd(k, x, y, **a):
        q = N.new(k); q.location = (x, y)
        for u, v in a.items(): setattr(q, u, v)
        return q
    sortie, bsdf = nd("ShaderNodeOutputMaterial", 700, 0), nd("ShaderNodeBsdfPrincipled", 380, 0)
    L.new(bsdf.outputs[0], sortie.inputs[0])
    I = images(c)
    ti = {k: nd("ShaderNodeTexImage", -760, y, image=I[k]) for k, y in (("couleur", 320), ("teinture", 40), ("rugosite", -520), ("relief", -800))}
    at = nd("ShaderNodeAttribute", -760, -240, attribute_name="teinte")
    clair = nd("ShaderNodeVectorMath", -520, -240, operation="SCALE"); clair.inputs["Scale"].default_value = 4.6
    L.new(at.outputs["Color"], clair.inputs[0])
    src = clair.outputs[0]
    if REG[genre]:
        g = nd("ShaderNodeGroup", -760, -380, node_tree=REG[genre])
        mu = nd("ShaderNodeVectorMath", -320, -240, operation="MULTIPLY")
        L.new(src, mu.inputs[0]); L.new(g.outputs[0], mu.inputs[1]); src = mu.outputs[0]
    me = nd("ShaderNodeVectorMath", -120, 0, operation="MULTIPLY_ADD")     # matière x (1 + teinture x (teinte - 1))
    mo = nd("ShaderNodeVectorMath", -320, -60, operation="SUBTRACT"); mo.inputs[1].default_value = (1, 1, 1)
    L.new(src, mo.inputs[0])
    L.new(mo.outputs[0], me.inputs[0]); L.new(ti["teinture"].outputs["Color"], me.inputs[1]); me.inputs[2].default_value = (1, 1, 1)
    fin = nd("ShaderNodeVectorMath", 80, 160, operation="MULTIPLY")
    L.new(ti["couleur"].outputs["Color"], fin.inputs[0]); L.new(me.outputs[0], fin.inputs[1])
    L.new(fin.outputs[0], bsdf.inputs["Base Color"])
    se = nd("ShaderNodeSeparateColor", -420, -520)
    L.new(ti["rugosite"].outputs["Color"], se.inputs[0]); L.new(se.outputs[0], bsdf.inputs["Roughness"])
    ml = nd("ShaderNodeMath", -200, -560, operation="MULTIPLY"); ml.inputs[1].default_value = .6
    L.new(se.outputs[1], ml.inputs[0]); L.new(ml.outputs[0], bsdf.inputs["Metallic"])
    if E["couches"][c] != "oeil":
        nm = nd("ShaderNodeNormalMap", -420, -800); L.new(ti["relief"].outputs["Color"], nm.inputs["Color"]); L.new(nm.outputs[0], bsdf.inputs["Normal"])
    bsdf.inputs["Specular IOR Level"].default_value = .3
    _mat[c, genre] = m
    return m


# ================================================================ squelette
def squelette(s, col):
    a = bpy.data.armatures.new("Squelette " + QUI[s]); o = bpy.data.objects.new("Squelette " + QUI[s], a)
    col.objects.link(o); bpy.context.view_layer.objects.active = o
    o.select_set(True); bpy.ops.object.mode_set(mode="EDIT")
    J = blender(np.array(E["joints"][s]))
    eb = []
    for i, n in enumerate(OS):
        e = a.edit_bones.new(n); e.head = J[i]
        suite = {"pelvis": "spine_01", "spine_03": "neck_01", "hand_l": "middle_01_l", "hand_r": "middle_01_r"}.get(n)
        fils = [k for k in range(len(OS)) if PAR[k] == i]
        if suite: q = J[OS.index(suite)]
        elif len(fils) >= 1: q = J[fils[0]]
        elif n == "Head": q = J[i] + np.array([0, 0, .2])
        elif n.startswith("ball"): q = J[i] + np.array([0, -.07, 0])
        else: q = J[i] + (J[i] - J[PAR[i]]) * .8
        e.tail = q
        if PAR[i] >= 0: e.parent = eb[PAR[i]]
        eb.append(e)
    bpy.ops.object.mode_set(mode="OBJECT"); o.select_set(False)
    a.display_type = "STICK"; o.show_in_front = True
    return o


# ================================================================ formes
REGL = {r["cle"]: r["nom"] for r in CO["reglages"]}
ORDRE = ["maigre", "fort", "vieux"] + [r["cle"] + x for r in CO["reglages"] for x in "+-"] + ["traits_af", "traits_as", "traits_ca"]
DIT = {"maigre": "Silhouette mince", "fort": "Silhouette forte", "vieux": "Âge (rides)", "traits_af": "Traits 1", "traits_as": "Traits 2", "traits_ca": "Traits 3"}
QUI = {"m": "homme", "f": "femme"}


def teintes(nom, p):
    """La couleur de chaque point, comme dans le jeu (corps_universel.gd, _couleurs) ; peau, poils et yeux : seulement le clair et le sombre."""
    n = p["n"]; ton = np.clip(tr(p["ton"], "<f4"), 0, 4); role = tr(p["role"], "u1")
    court = nom.split("|")[0]
    if court == "corps": return np.ones((n, 3)), "peau"
    f = (ton ** 2.2)[:, None] * np.ones(3)
    if court == "yeux": return f * (.88 ** 2.2), "yeux"
    if court.startswith(("cheveux", "barbe", "sourcils")):
        if court.startswith("sourcils"): f = f * .75 ** 2.2
        return f, "poil"
    h = CO["universel"]["couleurs"].get(court) or CO["habits"].get(court) or CO["habits"]["defaut"]
    pal = [LIN(x) for x in h["couleurs"]]
    return np.array([pal[min(r, len(pal) - 1)] for r in role]) * f, "habit"


def piece(nom, s, titre, col, arm):
    p = E["pieces"][nom]
    V = np.round(blender(tr(p[s], "<f4").reshape(-1, 3)) * 8192) / 8192; n = len(V)      # au dixième de millimètre : le fichier se tasse mieux
    F = tr(p["lods"][0][0], "<i4").reshape(-1, 3)[:, ::-1]
    U = np.round(tr(p["uv"], "<f4").reshape(-1, 2) * 16384) / 16384; cou = tr(p["couche"], "u1")
    os_, w = tr(p["os"], "<i4").reshape(-1, 4), tr(p["poids"], "<f4").reshape(-1, 4)
    C, genre = teintes(nom, p)
    nor = blender(tr(p["n" + s], "<f4").reshape(-1, 3)) if "n" + s in p else None
    # les points doublés par les coutures de texture redeviennent un seul
    cle = tr(p["fus"], "<i4").tolist() if "fus" in p else [tuple(x) for x in np.round(V, 5).tolist()]
    vu, vers, de = {}, [], []
    for i, k in enumerate(cle):
        if k not in vu: vu[k] = len(de); de.append(i)
        vers.append(vu[k])
    bm = bmesh.new()
    vs = [bm.verts.new(V[i]) for i in de]
    uv = bm.loops.layers.uv.new("UV"); num = bm.faces.layers.int.new("tri")
    idl = bm.loops.layers.float.new("point_du_jeu"); te = bm.loops.layers.float_color.new("teinte")
    mats, idc = [], {}
    ng = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    envers = {}
    C = np.round(C * 256) / 256
    for t, f in enumerate(F):
        q = [vs[vers[i]] for i in f]
        if len(set(q)) < 3: continue
        if bm.faces.get(q):                                  # une feuille à deux faces : l'envers a ses propres points
            for k, i in enumerate(f):
                if vers[i] not in envers: envers[vers[i]] = bm.verts.new(V[i]); de.append(i); vs.append(envers[vers[i]])
                q[k] = envers[vers[i]]
            if bm.faces.get(q): continue
        fa = bm.faces.new(q); fa.smooth = True
        c = int(cou[f[0]])
        if c not in idc: idc[c] = len(mats); mats.append(matiere(c, genre))
        fa.material_index = idc[c]
        for l, i in zip(fa.loops, f):
            l[uv].uv = (U[i, 0], 1 - U[i, 1]); l[idl] = float(i); l[te] = (*C[i], 1)
    bm.verts.index_update()
    if nor is not None:                                       # arêtes vives : là où les normales du jeu se séparent
        for e in bm.edges:
            if len(e.link_loops) == 2:
                a, b_ = e.link_loops
                d = [(a, b_.link_loop_next), (a.link_loop_next, b_)]
                if any(np.dot(nor[int(x[idl])], nor[int(y[idl])]) < .80 for x, y in d): e.smooth = False
    bm.normal_update()
    bmesh.ops.join_triangles(bm, faces=bm.faces[:], cmp_seam=False, cmp_sharp=True, cmp_uvs=True, cmp_vcols=False, cmp_materials=True, angle_face_threshold=math.radians(30), angle_shape_threshold=math.radians(45))
    for e in bm.edges:                                        # les coutures de la texture, pour qui veut redéplier
        if len(e.link_loops) == 2:
            a, b_ = e.link_loops
            if (a[uv].uv - b_.link_loop_next[uv].uv).length > 1e-4 or (a.link_loop_next[uv].uv - b_[uv].uv).length > 1e-4: e.seam = True
    me = bpy.data.meshes.new(titre); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    o = bpy.data.objects.new(titre, me); col.objects.link(o)
    o["piece_du_jeu"] = nom
    g = {}
    de = np.array(de)
    for k in range(4):
        for i, (j, x) in enumerate(zip(os_[de, k], w[de, k])):
            if x > .002: g.setdefault(int(j), {}).setdefault(round(float(x) * 255) / 255, []).append(i)
    for j in sorted(g):
        vg = o.vertex_groups.new(name=OS[j])
        for x, l in g[j].items(): vg.add(l, x, "ADD")
    # réglages
    cib = {k[:-2]: v["p"][nom] for k, v in E["cibles"].items() if k.endswith("|" + s) and nom in v["p"]}
    fin = 8192 if nom.startswith("corps") else 2048
    if cib:
        o.shape_key_add(name="Base", from_mix=False)
        base = V[de]
        for k in [x for x in ORDRE if x in cib] + [x for x in cib if x not in ORDRE]:
            i, d = tr(cib[k][0], "<i4"), tr(cib[k][1], "<i2").reshape(-1, 3) * E["pas"]
            D = np.zeros((n, 3)); D[i] = blender(d)
            if np.abs(D[de]).max() < (1e-5 if nom.startswith("corps") else 1e-3): continue            # rien qui se voie
            sk = o.shape_key_add(name=DIT.get(k) or "%s %s" % (REGL[k[:-1]], k[-1].replace("-", "−")), from_mix=False)
            sk.data.foreach_set("co", (base + np.round(D[de] * fin) / fin).astype("f4").ravel()); sk.slider_max = 1.5; sk.value = 0
    # ce que chaque habit cache : le jeu n'y affiche pas la peau ; ici, un modificateur à allumer par habit
    cv = tr(p["couv"], "<i4")[de]
    voisins = [set() for _ in de]
    for f in me.polygons:
        for a in f.vertices: voisins[a].update(f.vertices)
    for k, h in enumerate(E["habits"]):
        dessous = [i for i in range(len(de)) if cv[i] >> k & 1 and all(cv[j] >> k & 1 for j in voisins[i])]
        if not dessous or h == nom.split("|")[0]: continue
        vg = o.vertex_groups.new(name="Sous : " + NOMS[h]); vg.add(dessous, 1, "REPLACE")
        mq = o.modifiers.new("Cacher sous : " + NOMS[h], "MASK"); mq.vertex_group = vg.name; mq.invert_vertex_group = True
        mq.show_viewport = mq.show_render = mq.show_expanded = False
    o.parent = arm
    mo = o.modifiers.new("Squelette", "ARMATURE"); mo.object = arm
    return o


def collection(nom, dans):
    c = bpy.data.collections.new(nom); dans.children.link(c); return c


# ================================================================ vêtements sortis de l'atelier de couture
def etoffe(s, nom):
    """La matière d'une étoffe ou d'un bord : mêmes images et mêmes couleurs que etoffe.gdshader et bord.gdshader, en plus simple."""
    u = s["u"]; m = bpy.data.materials.new(nom); m.use_backface_culling = False
    try: m.use_nodes = True
    except Exception: pass
    N, L = m.node_tree.nodes, m.node_tree.links; N.clear()
    def nd(k, x, y, **a):
        q = N.new(k); q.location = (x, y)
        for c, v in a.items(): setattr(q, c, v)
        return q
    def img(chemin, y, uv, donnees=True):
        f = os.path.join(R, chemin.replace("res://", "")); i = bpy.data.images.get(os.path.basename(f))
        if not i:
            g = os.path.join(TMP, os.path.basename(f)[:-4] + ".webp"); Image.open(f).save(g, quality=82, method=6, exact=True)
            i = bpy.data.images.load(g); i.name = os.path.basename(f); i.pack()
            if donnees: i.colorspace_settings.name = "Non-Color"
            i.alpha_mode = "CHANNEL_PACKED"
        t = nd("ShaderNodeTexImage", -900, y, image=i); L.new(nd("ShaderNodeUVMap", -1100, y, uv_map=uv).outputs[0], t.inputs[0]); return t
    so, b = nd("ShaderNodeOutputMaterial", 500, 0), nd("ShaderNodeBsdfPrincipled", 200, 0); L.new(b.outputs[0], so.inputs[0])
    b.inputs["Roughness"].default_value = .8; b.inputs["Specular IOR Level"].default_value = .3
    if s["quoi"] == "orne":
        a = nd("ShaderNodeAttribute", -300, 0, attribute_name="teinte"); L.new(a.outputs["Color"], b.inputs["Base Color"])
        b.inputs["Metallic"].default_value = .8; b.inputs["Roughness"].default_value = .32
        return m
    def teinte(h, y, titre):
        q = nd("ShaderNodeRGB", -600, y); q.label = titre; q.outputs[0].default_value = (*LIN(h), 1); return q.outputs[0]
    c = teinte(u["fond"], 300, "Teinture du fond")
    if "motif" in u:
        t = img(u["motif"], 0, "motif")
        if s["quoi"] == "dentelle":
            g = nd("ShaderNodeMath", -300, -200, operation="GREATER_THAN"); g.inputs[1].default_value = .42
            L.new(t.outputs["Color"], g.inputs[0]); L.new(g.outputs[0], b.inputs["Alpha"])
        else:
            se = nd("ShaderNodeSeparateColor", -600, 0); L.new(t.outputs["Color"], se.inputs[0])
            for k in range(3):
                if "m%d" % (k + 1) not in u: continue
                mx = nd("ShaderNodeMix", -400 + 160 * k, 200 - 60 * k, data_type="RGBA")
                L.new(se.outputs[k], mx.inputs["Factor"]); L.new(c, mx.inputs[6]); L.new(teinte(u["m%d" % (k + 1)], -200 - 200 * k, "Couleur %d du motif" % (k + 1)), mx.inputs[7]); c = mx.outputs[2]
    if "grain" in u:
        t = img(u["etoffe"], -500, "trame")
        se = nd("ShaderNodeSeparateColor", -600, -900); L.new(t.outputs["Color"], se.inputs[0])
        k = nd("ShaderNodeMath", -400, -900, operation="MULTIPLY_ADD"); k.inputs[1].default_value = .62; k.inputs[2].default_value = .40; L.new(se.outputs[2], k.inputs[0])
        v = nd("ShaderNodeVectorMath", 0, 200, operation="SCALE"); L.new(c, v.inputs[0]); L.new(k.outputs[0], v.inputs["Scale"]); c = v.outputs[0]
        L.new(t.outputs["Alpha"], b.inputs["Roughness"])
    L.new(c, b.inputs["Base Color"])
    if u.get("lustre", 0) > 0:
        b.inputs["Sheen Weight"].default_value = u["lustre"] * .5; L.new(c, b.inputs["Sheen Tint"])
    return m


def cousu(lot, arm, corps, col):
    """Les vêtements d'un lot, sur ce corps ; les seize os de la jupe ; ce que l'étoffe cache de la peau."""
    s = lot["sexe"]; faits = []
    if "baleines" in lot:
        W = {k: blender(np.array(v).reshape(-1, 3)) for k, v in lot["baleines"].items()}
        bpy.context.view_layer.objects.active = arm; arm.select_set(True); bpy.ops.object.mode_set(mode="EDIT")
        eb = arm.data.edit_bones; cb = arm.data.collections.new("Jupe (le jeu les bouge tout seul)")
        for i in range(16):
            e = eb.new("baleine_%d" % i); d = i % 8
            e.head, e.tail = (W["w"][d], W["k"][d]) if i < 8 else (W["k"][d], W["b"][d])
            if (e.tail - e.head).length < .02: e.tail = e.head + Vector((0, 0, -.05))
            e.parent = eb["pelvis"] if i < 8 else eb["baleine_%d" % d]; cb.assign(e)
        bpy.ops.object.mode_set(mode="OBJECT"); arm.select_set(False)
    noms = OS + ["baleine_%d" % i for i in range(16)]
    for p in lot["pieces"]:
        bm = bmesh.new()
        L = {k: bm.loops.layers.uv.new(k) for k in ("mètres", "motif", "trame")}; te = bm.loops.layers.float_color.new("teinte")
        pts, poids, vu, mats = [], [], {}, []
        for q, f in enumerate(p["surfaces"]):
            u = f["u"]; V = np.round(blender(np.array(f["v"]).reshape(-1, 3)) * 8192) / 8192; U = np.round(np.array(f["uv"]).reshape(-1, 2) * 8192) / 8192; C = np.round(np.array(f["c"]).reshape(-1, 3) ** 2.2 * 256) / 256
            O, W_ = np.array(f["os"], int).reshape(-1, 4), np.array(f["w"]).reshape(-1, 4)
            mats.append(etoffe(f, "%s, %s" % (p["nom"], f["etoffe"] or {"orne": "ornements"}.get(f["quoi"], f["quoi"]))))
            if f["quoi"] in ("galon", "dentelle", "franges"):
                mo = np.stack([U[:, 0] / u["large"] / (4 if f["quoi"] == "galon" else 2), U[:, 1]], 1); tra = U
            else:
                po = u.get("pose", [1, 0]); ca, sa = math.cos(po[1]), math.sin(po[1])
                mo = np.stack([ca * U[:, 0] - sa * U[:, 1], sa * U[:, 0] + ca * U[:, 1]], 1) * po[0]; tra = U * u.get("grain", 1)
            vers = []
            for i in range(len(V)):
                k = (q, *np.round(V[i], 5).tolist())
                if k not in vu: vu[k] = bm.verts.new(V[i]); pts.append(k); poids.append((O[i], W_[i]))
                vers.append(vu[k])
            for a in np.array(f["ix"], int).reshape(-1, 3)[:, ::-1]:
                t = [vers[i] for i in a]
                if len(set(t)) < 3 or bm.faces.get(t): continue
                fa = bm.faces.new(t); fa.smooth = f["quoi"] != "orne"; fa.material_index = q
                for l, i in zip(fa.loops, a):
                    l[L["mètres"]].uv = (U[i, 0], -U[i, 1]); l[L["motif"]].uv = (mo[i, 0], 1 - mo[i, 1]); l[L["trame"]].uv = (tra[i, 0], 1 - tra[i, 1]); l[te] = (*C[i], 1)
        bm.normal_update()
        me = bpy.data.meshes.new(p["nom"]); bm.to_mesh(me); bm.free()
        for m in mats: me.materials.append(m)
        o = bpy.data.objects.new("Atelier : %s (%s)" % (p["nom"], QUI[s]), me); col.objects.link(o)
        o["patron"] = json.dumps(p["patron"], ensure_ascii=False)
        g = {}
        for i, (js, ws) in enumerate(poids):
            for j, x in zip(js, ws):
                if x > .0005:
                    if int(j) not in g: g[int(j)] = o.vertex_groups.new(name=noms[int(j)])
                    g[int(j)].add([i], round(float(x) * 255) / 255, "ADD")
        o.parent = arm; mo = o.modifiers.new("Squelette", "ARMATURE"); mo.object = arm
        o.hide_set(True); o.hide_render = True; faits.append(p["nom"])
        bilan[o.name] = (len(me.vertices), len(me.polygons), 0)
    cv = lot["couvert"]; n = len(cv); ou = [set() for _ in range(len(corps.data.vertices))]
    for f in corps.data.polygons:
        for a in f.vertices: ou[a].update(f.vertices)
    vg = corps.vertex_groups.new(name="Sous l'atelier"); vg.add([i for i in range(n) if cv[i] and all(j < n and cv[j] for j in ou[i])], 1, "REPLACE")
    mq = corps.modifiers.new("Cacher sous : " + " et ".join(faits), "MASK"); mq.vertex_group = vg.name; mq.invert_vertex_group = True
    mq.show_viewport = mq.show_render = mq.show_expanded = False


COIF, BARB, SOUR = AP["coiffures"], AP["barbes"], AP["sourcils"]
montres = {"m": {"Corps", "Yeux", "Sourcils épais", "Cheveux courts"}, "f": {"Corps", "Yeux", "Sourcils fins", "Cheveux chignon"}}
bilan = {}
for s, x in (("m", -1.05), ("f", 1.05)):
    Q = collection("HOMME" if s == "m" else "FEMME", S.collection)
    arm = squelette(s, Q); arm.location.x = x
    rang = [collection("%d. %s %s" % (i + 1, t, QUI[s]), Q) for i, t in enumerate(("Corps", "Coiffures", "Barbes", "Vêtements"))]
    for nom in E["pieces"]:
        court = nom.split("|")[0]
        if s not in E["pieces"][nom] or (s == "f" and court.startswith("barbe")): continue
        num = court.split("_")[-1]
        if court in ("corps", "yeux"): t, c = court.capitalize(), 0
        elif court.startswith("sourcils"): t, c = "Sourcils " + SOUR[int(num)].lower(), 0
        elif court == "cheveux_frange": t, c = "Cheveux, la frange seule", 1
        elif court.startswith("cheveux"): t, c = "Cheveux " + COIF[int(num)].lower(), 1
        elif court.startswith("barbe"): t, c = "Poils : " + BARB[int(num)].lower(), 2
        else: t, c = NOMS.get(court, {"ceinture_nue": "Ceinture simple", "ceinture_rodeur": "Ceinture à boucles"}.get(court, court)), 3
        o = piece(nom, s, "%s (%s)" % (t, QUI[s]), rang[c], arm)
        cache = t not in montres[s]
        o.hide_set(cache); o.hide_render = cache
        bilan[o.name] = (len(o.data.vertices), len(o.data.polygons), len(o.data.shape_keys.key_blocks) - 1 if o.data.shape_keys else 0)

for lot in json.load(open(SORTIE[1], encoding="utf-8")) if len(SORTIE) > 1 else []:
    q = QUI[lot["sexe"]]
    cousu(lot, bpy.data.objects["Squelette " + q], bpy.data.objects["Corps (%s)" % q], collection("5. Cousus par l'atelier " + q, bpy.data.collections[q.upper()]))

mode = bpy.data.texts.new("LISEZ-MOI")
mode.write(open(os.path.join(ICI, "lisezmoi_blender.txt"), encoding="utf-8").read())
bpy.data.texts.new("VÊTEMENTS, comment ça marche").write(open(os.path.join(R, "docs/vetements-a-modeler.md"), encoding="utf-8").read())
# de quoi faire une image tout de suite
mo = bpy.data.worlds.new("Atelier"); S.world = mo
try: mo.use_nodes = True
except Exception: pass
fond = mo.node_tree.nodes.get("Background") or mo.node_tree.nodes.new("ShaderNodeBackground")
fond.inputs[0].default_value = (.55, .60, .68, 1); fond.inputs[1].default_value = .55
if not any(l.from_node == fond for l in mo.node_tree.links):
    so = next((q for q in mo.node_tree.nodes if q.type == "OUTPUT_WORLD"), None) or mo.node_tree.nodes.new("ShaderNodeOutputWorld")
    mo.node_tree.links.new(fond.outputs[0], so.inputs[0])
E_ = collection("Lumière et caméra", S.collection)
so = bpy.data.objects.new("Soleil", bpy.data.lights.new("Soleil", "SUN")); so.data.energy = 2.6; so.data.angle = .1; so.rotation_euler = (math.radians(48), 0, math.radians(-32)); E_.objects.link(so)
ca = bpy.data.objects.new("Caméra", bpy.data.cameras.new("Caméra")); ca.location = (0, -7.2, 1.05); ca.rotation_euler = (math.radians(89), 0, 0); ca.data.lens = 50; E_.objects.link(ca); S.camera = ca
S.render.resolution_x, S.render.resolution_y = 1600, 900
S.view_settings.view_transform = "Standard"
for e in bpy.data.screens:                                    # à l'ouverture : en couleurs
    for a in e.areas:
        for v in a.spaces:
            if v.type == "VIEW_3D": v.shading.type = "MATERIAL"; v.region_3d and setattr(v.region_3d, "view_distance", 5)
bpy.ops.wm.save_as_mainfile(filepath=SORTIE[0], compress=True)
print(len(bilan), "pièces ;", sum(v[0] for v in bilan.values()), "points")
for k in ("Corps (homme)", "Corps (femme)", "Yeux (homme)", "Cheveux courts (homme)"): print(k, bilan.get(k))
