"""Essai : deux pièces modelées dans Blender sur le corps d'HOMME de référence (comme le ferait une modeleuse), exportées en .glb.
  python3 pieces_essai.py Aleas-personnages-de-base.blend dossier/"""
import bpy, math, sys, os
import numpy as np
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); D = sys.argv[2]
o = bpy.data.objects["Corps (homme)"]
V = np.array([v.co for v in o.data.vertices]); V = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)      # repère du jeu
mats = {}
def mat(n, c):
    if n not in mats: mats[n] = bpy.data.materials.new(n); mats[n].diffuse_color = c
    return mats[n]
def objet(nom, parts):
    vs, fs, mi, uvs, ms = [], [], [], [], []
    for (G, U, boucle, m) in parts:                      # une grille de points : lignes x colonnes
        b = len(vs); L, C = G.shape[:2]
        vs += [(p[0], -p[2], p[1]) for p in G.reshape(-1, 3)]; u = U.reshape(-1, 2)
        if m not in ms: ms.append(m)
        for i in range(L - 1):
            for j in range(C - 1):
                q = [b + i * C + j, b + i * C + j + 1, b + (i + 1) * C + j + 1, b + (i + 1) * C + j]
                fs.append(q); mi.append(ms.index(m)); uvs.append([u[k - b] for k in q])
    me = bpy.data.meshes.new(nom); me.from_pydata(vs, [], fs); uv = me.uv_layers.new(name="UV")
    for m in ms: me.materials.append(m)
    for p, i, u in zip(me.polygons, mi, uvs):
        p.material_index = i; p.use_smooth = True
        for l, q in zip(p.loop_indices, u): uv.data[l].uv = (q[0], 1 - q[1])
    ob = bpy.data.objects.new(nom, me); bpy.context.scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=1e-5); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(D, nom + ".glb"), use_selection=True, export_format="GLB", export_yup=True)
    print(nom, len(me.vertices), "points", sum(len(p.vertices) - 2 for p in me.polygons), "triangles")
E1, E2 = mat("Étoffe 1", (.5, .1, .1, 1)), mat("Étoffe 2", (.9, .9, .8, 1))
# ------------------------------------------------ manche à crevés (bras gauche, x > 0)
X0, X1 = .205, .700
bras = V[(V[:, 0] > .15) & (V[:, 0] < .74) & (V[:, 1] > 1.29)]
TH = np.linspace(-math.pi, math.pi, 73)
def gabarit(x):
    q = bras[np.abs(bras[:, 0] - x) < .018]; c = (q[:, 1:].min(0) + q[:, 1:].max(0)) / 2; d = q[:, 1:] - c
    return c, np.array([(d[:, 0] * math.cos(t) + d[:, 1] * math.sin(t)).max() for t in TH])
xs = np.linspace(X0, X1, 52); g = [gabarit(x) for x in xs]
ce = np.array([a for a, _ in g]); ra = np.array([b for _, b in g])
for _ in range(3): ce[1:-1] = (ce[:-2] + 2 * ce[1:-1] + ce[2:]) / 4; ra[1:-1] = (ra[:-2] + 2 * ra[1:-1] + ra[2:]) / 4
def nappe(k, r, t): return np.array([xs[k], ce[k, 0] + math.cos(t) * r, ce[k, 1] + math.sin(t) * r])
rr = lambda k, t: np.interp(t, TH, ra[k])
parts = []
G = np.array([[nappe(k, rr(k, t) + .010 + .010 * abs(math.sin(5 * t)) * math.sin(math.pi * min(1, max(0, (xs[k] - X0) / (X1 - X0)))), t) for t in TH] for k in range(len(xs))])
parts.append((G, np.array([[(t * .07, x - X0) for t in TH] for x in xs]), True, E2))
for a, b, gros, nb in ((X0, .44, .052, 9), (.455, .665, .026, 9)):                 # deux bouffants de bandes
    K = [k for k in range(len(xs)) if a - .004 <= xs[k] <= b + .004]
    for i in range(nb):
        t0 = 2 * math.pi * i / nb - math.pi
        if t0 + 2 * math.pi / nb * .66 > math.pi: t0 -= .0
        ts = np.linspace(t0, t0 + 2 * math.pi / nb * .66, 6)
        def bande(ep):
            return np.array([[nappe(k, rr(k, ((t + math.pi) % (2 * math.pi)) - math.pi) + .016 + ep + gros * math.sin(math.pi * (xs[k] - a) / (b - a)) ** .7 * (1 - .18 * abs((j - 2.5) / 2.5) ** 2) if a < xs[k] < b else rr(k, ((t + math.pi) % (2 * math.pi)) - math.pi) + .016 + ep, t) for j, t in enumerate(ts)] for k in K])
        U = np.array([[(t * .09, xs[k] - X0) for t in ts] for k in K])
        parts.append((bande(0), U, False, E1))
def anneau(x0, x1, haut):                                                     # poignets et bracelets, épais
    ks = [np.argmin(abs(xs - x)) for x in np.linspace(x0, x1, 4)]
    prof = [(0, .012), (0, .016 + haut), (1, .018 + haut), (2, .018 + haut), (3, .016 + haut), (3, .012)]
    return (np.array([[nappe(ks[k], rr(ks[k], t) + h, t) + np.array([(x0 + (x1 - x0) * k / 3) - xs[ks[k]], 0, 0]) for t in TH] for k, h in prof]), np.array([[(t * .07, .01 * i) for t in TH] for i in range(len(prof))]), True, E1)
parts += [anneau(.436, .462, .004), anneau(.655, .700, .003)]
objet("manche_crevee", parts)
# ------------------------------------------------ fraise (col tuyauté) : impossible à faire en réglant une encolure
import json
c, L = json.load(open(os.path.join(D, "bord_col.json"))); L = np.array(L); N = 19      # le bord de l'encolure montante, donné par le générateur
def fraise(l, h, n=8):
    G = []
    for i in range(n + 1):
        u = i / n; G.append([])
        for j in range(N * 14 + 1):
            f = 2 * math.pi * j / (N * 14) - math.pi; t = (f + math.pi) * N
            r = np.interp(f, L[:, 0], L[:, 1]) * (1 - u) + .088 * u + l * u + .002; y = np.interp(f, L[:, 0], L[:, 2]) * (1 - u)
            fa = f - .42 / N * u * math.sin(2 * t)
            G[-1].append((c[0] + math.sin(fa) * r, c[1] + y - .006 + h * (.12 + .88 * u ** .6) * math.sin(t) + .018 * u - .10 * math.cos(fa) * l * u, c[2] + math.cos(fa) * r))
    return np.array(G)
F_ = fraise(.072, .020)
U = np.array([[(j * .006, i * .007) for j in range(F_.shape[1])] for i in range(F_.shape[0])])
objet("fraise", [(F_, U, True, E2)])
