"""Lecture des données MakeHuman (CC0) : maillage de base, cibles, poids."""
import numpy as np, json, os, functools
D = os.path.join(os.environ.get("MAKEHUMAN", os.path.expanduser("~/makehuman")), "makehuman/data/")
V, G, cur = [], {}, None
for l in open(D + "3dobjs/base.obj"):
    if l.startswith("v "): V.append([float(x) for x in l.split()[1:4]])
    elif l.startswith("g "): cur = l.split()[1]
    elif l.startswith("f "): G.setdefault(cur, []).append([int(x.split("/")[0]) - 1 for x in l.split()[1:]])
V = np.array(V); NV = len(V)
@functools.lru_cache(None)
def cible(nom):
    d = np.zeros((NV, 3))
    for l in open(D + "targets/" + nom + ".target"):
        if l[0] == "#" or not l.strip(): continue
        a = l.split(); d[int(a[0])] = [float(x) for x in a[1:4]]
    return d
def T(nom, deux=False):
    """deux : cible symétrique l- / r-"""
    if deux: p, n = nom.rsplit("/", 1); return cible(f"{p}/l-{n}") + cible(f"{p}/r-{n}")
    return cible(nom)
W = json.load(open(D + "rigs/default_weights.mhw"))["weights"]
SK = json.load(open(D + "rigs/default.mhskel"))
def tri(faces):
    r = []
    for f in faces: r += [[f[0], f[k], f[k + 1]] for k in range(1, len(f) - 1)]
    return np.array(r)
