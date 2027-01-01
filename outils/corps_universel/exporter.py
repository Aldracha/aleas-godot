"""Le corps universel : écrit personnages/corps_universel/ (corps.gz, matieres.webp, reliefs.webp), lu par scripts/client/corps_universel.gd.

  UBC="…/Universal Base Characters[Standard]" MCO="…/Modular Character Outfits - Fantasy[Standard]" python3 exporter.py [--sans-planches]

Corps, coiffures et tenues : Quaternius, CC0. Réglages du visage et de la silhouette, autres coiffures et autres habits : notre
premier corps (outils/corps, base MakeHuman CC0), recalé sur celui-ci (recaler.py)."""
import sys, time
sys.path.insert(0, "../corps")
import meshoptimizer as mo
from recaler import *
from empreinte import empreinte, morceau
import planches
from numba import njit

t0 = time.time()
SORTIE = "../../personnages/corps_universel"
COUCHE = {k: i for i, k in enumerate(planches.NOMS)}
A = Ancien("../../personnages/corps/corps.gz")
R = {s: Recalage(A, s) for s in "mf"}
INFOS = {} if "--sans-planches" in sys.argv else planches.fabriquer(SORTIE)
_, ETIQ = planches.etiquettes()

# ================================================================ squelette
OSQ = R["m"].osq
NOMS = [n for n in OSQ if "leaf" not in n and n != "root"]
PARENT = {n: OSQ[n][1] if OSQ[n][1] in NOMS else "" for n in NOMS}
NOMS.sort(key=lambda n: (lambda f: f(f, n))(lambda f, x: 0 if PARENT[x] == "" else 1 + f(f, PARENT[x])))
RANG = {n: i for i, n in enumerate(NOMS)}


def vers_os(nom):
    while nom not in RANG:
        nom = OSQ[nom][1] if nom != "root" and OSQ[nom][1] else "pelvis"
    return RANG[nom]


class Piece:
    """V, N : {sexe: …} ; couche, uv, role (couleur dans la palette), ton, J, W, F."""
    def __init__(self, nom, V, F, uv, couche, J, W, N=None, role=None, ton=None, sexes="mf"):
        self.nom, self.V, self.F, self.uv, self.N, self.J, self.W, self.sexes = nom, V, np.asarray(F), uv, N, J, W, sexes
        n = len(uv)
        self.couche = np.full(n, couche) if np.isscalar(couche) else np.asarray(couche)
        self.role = np.zeros(n, int) if role is None else np.asarray(role)
        self.ton = np.ones(n) if ton is None else np.asarray(ton, float)
        self.niv = None
        self.cibles = {}                 # (réglage, sexe) -> écart
        self.uv2 = None
        self.masques = None

    @property
    def n(self):
        return len(self.uv)


def poids4(J, W):
    """Quatre os au plus par point, dans notre liste."""
    M = np.zeros((len(J), len(NOMS)))
    np.add.at(M, (np.arange(len(J))[:, None], J), W)
    o = np.argsort(-M, axis=1)[:, :4]
    w = np.take_along_axis(M, o, 1)
    w = np.where(w < .02, 0, w)
    return o, w / w.sum(1, keepdims=True)


def du_kit(p, noms):
    t = np.array([vers_os(n) for n in noms])
    return poids4(t[p["J"]], p["W"])


T_ANCIEN = np.array([RANG[VERS[n]] for n in A.E["os"]])


# ================================================================ alléger
import ctypes as _c
from meshoptimizer.simplifier import lib as _lib
_lib.meshopt_simplifyWithAttributes.argtypes = [_c.c_void_p, _c.c_void_p, _c.c_size_t, _c.c_void_p, _c.c_size_t, _c.c_size_t, _c.c_void_p, _c.c_size_t, _c.c_void_p, _c.c_size_t, _c.c_void_p, _c.c_size_t, _c.c_float, _c.c_uint, _c.c_void_p]
_lib.meshopt_simplifyWithAttributes.restype = _c.c_size_t


def alleger(P, F, N, but, erreur=.02, attr=.35):
    """Indices d'un maillage plus léger, sur les mêmes points."""
    F = np.asarray(F)
    if len(F) <= but:
        return F
    d = np.zeros(F.size, np.uint32)
    k = mo.simplify_with_attributes(d, F.astype(np.uint32).ravel(), P.astype(np.float32), N.astype(np.float32), np.full(3, attr, np.float32), vertex_lock=np.zeros(len(P), np.uint8), target_index_count=int(but) * 3, target_error=erreur, options=mo.SIMPLIFY_PRUNE if erreur > .025 else 0)
    r = d[:k].reshape(-1, 3).astype(int)
    if len(r) > but * 1.5:
        k = mo.simplify(d, F.astype(np.uint32).ravel(), P.astype(np.float32), target_index_count=int(but) * 3, target_error=erreur * 3)
        r = d[:k].reshape(-1, 3).astype(int)
    if erreur > .025 and len(r) > but * 1.6:                         # de loin, la silhouette suffit
        k = mo.simplify_sloppy(d, F.astype(np.uint32).ravel(), P.astype(np.float32), target_index_count=int(but) * 3, target_error=.08)
        if k > 90:
            r = d[:k].reshape(-1, 3).astype(int)
    return r


def compacter(p, F):
    """Ne garde que les points utilisés par F."""
    u, inv = np.unique(F, return_inverse=True)
    for k in ("uv", "couche", "role", "ton", "J", "W", "uv2", "masques"):
        v = getattr(p, k)
        if v is not None:
            setattr(p, k, v[u])
    for D in (p.V, p.N):
        if D:
            for s in D:
                D[s] = D[s][u]
    for c in p.cibles:
        p.cibles[c] = p.cibles[c][u]
    p.F = inv.reshape(-1, 3)
    return p


# ================================================================ pièces du kit
MASQUES = A.piece("corps")
PIECES = {}


def lisser_ecart(e, F, inv, n, fois=2):
    """Un écart un peu lissé (le long du maillage soudé) : le premier corps a des triangles plus grands."""
    m = int(inv.max()) + 1
    G = inv[F]
    a = np.vstack([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]])
    W = sp.coo_matrix((np.ones(len(a) * 2), (np.r_[a[:, 0], a[:, 1]], np.r_[a[:, 1], a[:, 0]])), (m, m)).tocsr()
    W.data[:] = 1
    W = sp.diags(1 / np.maximum(np.asarray(W.sum(1)).ravel(), 1)) @ W
    q = np.zeros((m, 3))
    q[inv] = e
    for _ in range(fois):
        q = q * .5 + (W @ q) * .5
    return q[inv]


def corps(s):
    r = R[s]
    p = r.qcorps
    V, F, uv = p["V"], p["F"], p["UV"]
    # le visage a sa planche, deux fois plus fine : les triangles qui tiennent dans le premier quart de la texture
    dans = (uv[F].max((1, 2)) < .4985) & (uv[F].min((1, 2)) >= 0)
    fin = [np.unique(F[~dans]), np.unique(F[dans])]
    inv = np.full((2, len(V)), -1)
    inv[0, fin[0]] = np.arange(len(fin[0]))
    inv[1, fin[1]] = np.arange(len(fin[1])) + len(fin[0])
    src = np.r_[fin[0], fin[1]]
    F2 = np.vstack([inv[0][F[~dans]], inv[1][F[dans]]])
    cb, cv = COUCHE["peau_" + s], COUCHE["visage_" + s]
    J, W = du_kit(p, r.qnoms)
    q = Piece("corps", {s: V[src]}, F2, np.r_[uv[fin[0]], uv[fin[1]] * 2], np.r_[np.full(len(fin[0]), cb), np.full(len(fin[1]), cv)], J[src], W[src], {s: p["N"][src]}, sexes=s)
    i, w = r.attache(q.V[s])
    q.masques = np.einsum("nk,nkj->nj", w, MASQUES["masques"][i])
    q.uv2 = np.c_[np.einsum("nk,nkj->nj", w, MASQUES["uv"][i]), np.einsum("nk,nkj->nj", w, MASQUES["uvb"][i])]
    Fl = alleger(q.V[s], q.F, q.N[s], 9200, .006, .5)
    return compacter(q, Fl)


def yeux(s):
    r = R[s]
    p = r.qyeux
    J, W = du_kit(p, r.qnoms)
    q = Piece("yeux", {s: p["V"]}, p["F"], p["UV"], COUCHE["oeil"], J, W, {s: p["N"]}, sexes=s)
    # l'arrière du globe ne se voit jamais
    c = np.where(q.V[s][:, :1] > 0, 1, -1) * np.abs(q.V[s][q.V[s][:, 0] > 0].mean(0)) * [[1, 1, 1]]
    c[:, 1:] = q.V[s][q.V[s][:, 0] > 0].mean(0)[1:]
    d = (q.V[s] - c)[:, 2]
    f = q.F[(d[q.F] > -.004).all(1)]
    return compacter(q, f)


def zone_des_points(planche, uv, F, n=planches.N):
    """La zone à teindre de chaque point ; un point hors zone prend celle de ses voisins."""
    L = ETIQ[planche]
    x, y = (uv[:, 0] * n).astype(int).clip(0, n - 1), (uv[:, 1] * n).astype(int).clip(0, n - 1)
    z = L[y, x].copy()
    # un peu autour : les points sont souvent sur une couture
    for r_ in (2, 4, 7):
        for dx, dy in ((r_, 0), (-r_, 0), (0, r_), (0, -r_)):
            m = z == 0
            z[m] = L[(y[m] + dy).clip(0, n - 1), (x[m] + dx).clip(0, n - 1)]
    for _ in range(30):
        m = z[F]
        if (z > 0).all():
            break
        best = m.max(1)
        for k in range(3):
            v = F[:, k]
            a = z[v] == 0
            z[v[a]] = np.maximum(z[v[a]], best[a])
    return z


def tenue(nom, s, planche, morceaux, but, sauf=None):
    """Un vêtement du kit (un maillage par sexe) : plusieurs morceaux cousus en une pièce."""
    ps = []
    for m in morceaux:
        g = Gltf(f"{QM}/Exports/glTF (Godot-Unreal)/Modular Parts/{'Male' if s == 'm' else 'Female'}_{planche}_{m}.gltf")
        noms = [g.g["nodes"][j]["name"] for j in g.g["skins"][0]["joints"]]
        p = g.pieces()[0]
        J, W = du_kit(p, noms)
        F = p["F"]
        if sauf:
            F = F[~sauf(m, p["V"])[F].any(1)]
        if len(F) == 0:
            continue
        if len(p["V"]) > .9 * len(F):                              # arêtes vives partout : on réunit les points de même place et de même texture
            k = np.c_[np.round(p["V"] / 2e-4), np.round(p["UV"] * 2048)].astype(np.int64)
            _, i, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
            inv = inv.ravel()
            nn = np.zeros((len(i), 3))
            np.add.at(nn, inv, p["N"])
            p["N"] = nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
            p["V"], p["UV"], J, W, F = p["V"][i], p["UV"][i], J[i], W[i], inv[F]
            F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
        z = zone_des_points(planche, p["UV"], F)
        q = Piece(nom, {s: p["V"]}, F, p["UV"], COUCHE["paysan" if planche == "Peasant" else "rodeur"], J, W, {s: p["N"]}, role=z, sexes=s)
        ps.append((q, len(F)))
    tot = sum(n for _, n in ps)
    r = []
    for q, n in ps:
        b = max(int(but * n / tot), 60)
        f = alleger(q.V[s], q.F, q.N[s], b, .012, .4)
        if len(f) > b * 1.25:                                    # boucles et lanières : des dizaines de petits morceaux
            f = alleger(q.V[s], q.F, q.N[s], b, .024, .15)
        r.append(compacter(q, f))
    return coudre(nom, r, s)


def coudre(nom, ps, sexes):
    dec = np.cumsum([0] + [p.n for p in ps])
    N = {s: np.vstack([p.N[s] for p in ps]) for s in sexes} if all(p.N for p in ps) else None
    q = Piece(nom, {s: np.vstack([p.V[s] for p in ps]) for s in sexes}, np.vstack([p.F + d for p, d in zip(ps, dec)]), np.vstack([p.uv for p in ps]), np.concatenate([p.couche for p in ps]),
              np.vstack([p.J for p in ps]), np.vstack([p.W for p in ps]), N, np.concatenate([p.role for p in ps]), np.concatenate([p.ton for p in ps]), sexes)
    return q


# ================================================================ coiffures du kit : faites pour un corps, passées à l'autre
CHEV = f"{QB}/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/"


def passer(V, a, b, k=12):
    """Du corps `a` au corps `b`, par notre premier corps recalé sur les deux."""
    ra, rb = R[a], R[b]
    ok = np.where((ra.ecart < .004) & (rb.ecart < .004))[0]
    d, i = cKDTree(ra.X[ok]).query(V, k)
    w = 1 / (d + .006) ** 2
    w /= w.sum(1, keepdims=True)
    return V + np.einsum("nk,nkj->nj", w, (rb.X - ra.X)[ok][i])


def poil(nom, fichier, de, but=1500):
    p = Gltf(CHEV + fichier + ".gltf").pieces()[0]
    autre = "f" if de == "m" else "m"
    V = {de: p["V"], autre: passer(p["V"], de, autre)}
    n = len(p["V"])
    J = np.tile([RANG["Head"], 0, 0, 0], (n, 1))
    W = np.tile([1.0, 0, 0, 0], (n, 1))
    q = Piece(nom, V, p["F"], p["UV"], COUCHE["poil_1" if p["mat"].endswith("1") else "poil_2"], J, W, {"m": p["N"], "f": p["N"]})
    return compacter(q, alleger(q.V[de], q.F, q.N[de], but, .01, .4))


# ================================================================ nos pièces, passées sur le nouveau corps
MAT = {1: "etoffe", 2: "cuir", 3: "meches", 4: "oeil", 5: "uni", 6: "bois", 7: "matelasse", 8: "mailles"}
ECHELLE = {"etoffe": .30, "cuir": .5, "bois": .8, "matelasse": .55, "mailles": .75, "uni": 1.0}


def brins(P, F, n):
    """Dépliage des mèches : v le long de chaque mèche, u en travers."""
    import scipy.sparse.csgraph as cg
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]]])
    _, l = cg.connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)
    uv = np.zeros((n, 2))
    for c in np.unique(l):
        m = l == c
        q = P[m] - P[m].mean(0)
        if m.sum() < 4:
            continue
        w, v = np.linalg.eigh(q.T @ q)
        if w[2] > 3.0 * w[1]:
            a = q @ v[:, 2]
            b = q @ v[:, 1]
            uv[m] = np.c_[b / .10 + .37 * c, a / .22]
        else:                                                    # la calotte : du sommet vers le bord
            uv[m] = np.c_[np.arctan2(q[:, 0], q[:, 2]) * .9 + .2 * c, q[:, 1] / .22]
    return uv


def notre(nom, vers=None):
    p = A.piece(nom)
    V, M = {}, {}
    for s in "mf":
        V[s], M[s] = R[s].deplacer(p[s], p["os"], p["poids"])
    mat = p["role"] >> 8
    poilu = nom.startswith(("cheveux", "barbe", "sourcils"))
    if nom.startswith(("cheveux", "barbe")):
        # d'un bloc avec la tête, puis sortis des épaules s'il le faut : les tresses restent entières
        for s in "mf":
            r = R[s]
            T = r.A[r.noms.index("Head")]
            Y = p[s] @ T[:, :3].T + T[:, 3]
            t = np.where((r.c["poids"] * (r.c["os"] == r.noms.index("Head"))).sum(1) > .6)[0]
            t = t[r.ecart[t] < .004]
            d, i = cKDTree(r.X0[t]).query(Y, 24)
            w = 1 / (d + .012) ** 2
            w /= w.sum(1, keepdims=True)
            Y = Y + np.einsum("nk,nkj->nj", w, r.res[t][i])
            d, i = cKDTree(r.QV).query(Y)
            nq = normales(r.QV, r.QF)[i]
            prof = ((Y - r.QV[i]) * nq).sum(1)
            bas = Y[:, 1] < r.osq["Head"][0][1] - .03
            pousse = nq * (np.maximum(.010 - prof, 0) * bas)[:, None]
            ay = cKDTree(Y)
            for _ in range(2):                                  # les voisins suivent : une tresse ne se défait pas
                l_ = np.linalg.norm(pousse, axis=1)
                v = ay.query(Y, 30, distance_upper_bound=.07)[1]
                l_ = np.r_[l_, -1]
                k = np.take_along_axis(v, l_[v].argmax(1)[:, None], 1)[:, 0]
                pousse = np.vstack([pousse, [0, 0, 0]])[k]
            pousse = np.vstack([pousse, [0, 0, 0]])[ay.query(Y, 30)[1]].mean(1)
            V[s] = Y + pousse
            M[s] = np.repeat(T[None, :, :3], p["n"], 0)
    F = p["lods"][0][0]
    if poilu:
        uv, couche = brins(p["m"], F, p["n"]), np.full(p["n"], COUCHE["meches"])
    else:
        noms = [MAT.get(int(m), "etoffe") for m in mat]
        couche = np.array([COUCHE[x] for x in noms])
        uv = p["uv"] * np.array([ECHELLE.get(x, 1.0) for x in noms])[:, None]
    J, W = poids4(T_ANCIEN[p["os"]], p["poids"])
    q = Piece(vers or nom, V, F, uv, couche, J, W, None, p["role"] & 255, p["ton"])
    q.lods = [l[0] for l in p["lods"]]
    q.niv = [l[1] for l in p["lods"]] if p["lods"][0][1] is not None else None
    # les réglages, déjà connus pour ces pièces
    for c in A.E["cibles"]:
        k, _, sx = c.partition("|")
        e = A.cible(c, nom, p["n"])
        if e is None:
            continue
        for s in (sx or "mf"):
            q.cibles[(k, s)] = np.einsum("nij,nj->ni", M[s], e)
    return q


def resserrer(q, haut, bas, ec=.022):
    """À la taille, la jupe d'une tunique rejoint le buste au lieu de flotter."""
    for s in "mf":
        r = R[s]
        V = q.V[s]
        d, i = cKDTree(r.QV).query(V)
        N = normales(r.QV, r.QF)
        ya, yb = r.osq["spine_01"][0][1] + haut, r.osq["spine_01"][0][1] + bas
        k = np.clip((V[:, 1] - yb) / (ya - yb), 0, 1) * (V[:, 1] < ya + .05)
        trop = np.maximum(((V - r.QV[i]) * N[i]).sum(1) - ec, 0)
        V -= N[i] * (trop * k)[:, None]
    return q


# ================================================================ la liste
KIT = {
    "Item_Vet_TuniqueToile": ("Peasant", ["Body", "Arms"], 4200),
    "Item_Vet_Braies": ("Peasant", ["Legs"], 1200),
    "Item_Vet_Bottes": ("Peasant", ["Feet"], 1700),
    "Item_Vet_TuniqueVeilleur": ("Ranger", ["Body", "Arms", "Arms_Bracer", "Body_Belts", "Acc"], 6200),
    "Item_Vet_Pourpoint": ("Ranger", ["Body", "Arms"], 4200),
    "Item_Vet_Capuche": ("Ranger", ["Head_Hood"], 1300),
    "ceinture_rodeur": ("Ranger", ["Body_Belts"], 900),
}
L = []
for s in "mf":
    L += [corps(s), yeux(s)]
    for nom, (pl, mo_, but) in KIT.items():
        mm = [("Acc_Pauldron" if s == "m" else "Acc_Pauldrons") if x == "Acc" else x for x in mo_]
        L.append(tenue(nom, s, pl, mm, but))
        L[-1].kit = True
for nom, f, de in (("cheveux_1", "Hair_SimpleParted", "m"), ("cheveux_9", "Hair_Buzzed", "m"), ("cheveux_7", "Hair_Long", "f"), ("cheveux_11", "Hair_Buns", "f"), ("barbe_4", "Hair_Beard", "m")):
    L.append(poil(nom, f, de))
for nom, de in (("sourcils_1", "f"), ("sourcils_2", "m")):
    p = R[de].qsourcils
    autre = "f" if de == "m" else "m"
    n = len(p["V"])
    q = Piece(nom, {de: p["V"], autre: passer(p["V"], de, autre)}, p["F"], p["UV"], COUCHE["poil_1" if de == "m" else "poil_2"], np.tile([RANG["Head"], 0, 0, 0], (n, 1)), np.tile([1.0, 0, 0, 0], (n, 1)), {"m": p["N"], "f": p["N"]})
    L.append(compacter(q, alleger(q.V[de], q.F, q.N[de], 420, .02)))
FAITES = {p.nom for p in L}
for nom in A.E["pieces"]:
    if nom in FAITES or nom in ("corps", "yeux", "cils", "sous_m", "sous_f", "Item_Vet_CapucheVeilleur"):
        continue
    q = notre(nom)
    if any(x in nom for x in ("Robe", "Gambison", "Tablier", "Tabard")):
        resserrer(q, .02, -.10)
        cordon = (q.role == 2) & (q.couche == COUCHE["cuir"])
        for s in "mf":
            c = q.V[s][~cordon]
            d, i = cKDTree(c).query(q.V[s][cordon], 6)
            u = q.V[s][cordon] * [1, 0, 1]
            m = np.r_[0, 0, u[:, 2].mean()]
            u = u - m
            u /= np.maximum(np.linalg.norm(u, axis=1, keepdims=True), 1e-6)
            manque = np.maximum((((c[i] - q.V[s][cordon][:, None]) * u[:, None]).sum(2)).max(1) + .007, 0)
            q.V[s][cordon] += u * np.minimum(manque, .03)[:, None]
    if "Tablier" in nom or "Tabard" in nom:
        # tablier et blason : posés devant l'étoffe, jamais dedans
        dev = (q.role == (2 if "Tablier" in nom else 3)) & (q.couche == COUCHE["etoffe"])
        for s in "mf":
            c = q.V[s][~dev]
            c = c[c[:, 2] > .0]
            ar = cKDTree(c[:, :2])
            for k in np.where(dev)[0]:
                v = ar.query_ball_point(q.V[s][k, :2], .045)
                if v:
                    q.V[s][k, 2] = max(q.V[s][k, 2], c[v, 2].max() + .016)
    L.append(q)
PIECES = {}
for p in L:
    PIECES[p.nom + ("|" + p.sexes if len(p.sexes) == 1 else "")] = p

# ================================================================ réglages : sur les pièces du kit, d'après la peau la plus proche
REGLAGES = sorted({c.partition("|")[0] for c in A.E["cibles"]})
OBJETS = {}


def souplesse(s):
    """Moins musclé : on efface le relief des muscles et on affine les membres."""
    r = R[s]
    V, F, N = r.QV, r.QF, normales(r.QV, r.QF)
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    W = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(V), len(V))).tocsr()
    W.data[:] = 1
    W = sp.diags(1 / np.maximum(np.asarray(W.sum(1)).ravel(), 1)) @ W
    Q = V.copy()
    for k in range(60):
        Q = Q + (W @ Q - Q) * (.6 if k % 2 == 0 else -.61)
    d = Q - V
    _, i = cKDTree(r.qcorps["V"]).query(V)
    J, Wt = du_kit(r.qcorps, r.qnoms)
    part = lambda noms: (Wt[i] * np.isin(J[i], [RANG[n] for n in NOMS if n.startswith(noms)])).sum(1)
    bras, buste, cuisse, tete = part(("upperarm", "lowerarm")), part(("spine", "clavicle")), part(("thigh", "calf")), part(("Head", "neck", "hand", "index", "middle", "ring", "pinky", "thumb", "foot", "ball"))
    fin = (bras * (.0115 if s == "m" else .005) + buste * (.0075 if s == "m" else .002) + cuisse * (.005 if s == "m" else .002))
    return (d - N * fin[:, None]) * np.clip(1 - tete, 0, 1)[:, None]


MOU = {s: souplesse(s) for s in "mf"}
for cle, p in PIECES.items():
    for s in p.sexes:
        lien = R[s].attache(p.V[s], 10 if p.nom == "corps" else 14)
        ar = cKDTree(R[s].QV)
        d, i = ar.query(p.V[s], 1 if p.nom == "corps" else 8)
        w = np.ones((p.n, 1)) if p.nom == "corps" else np.exp(-(d / np.maximum(d[:, :1] * 1.6, .012)) ** 2)
        if p.nom == "corps":
            i = i[:, None]
        w = w / w.sum(1, keepdims=True)
        p.cibles[("muscles-", s)] = np.einsum("nk,nkj->nj", w, MOU[s][i])
        if p.cibles and p.N is None:
            continue                                               # nos pièces les ont déjà
        inv = souder(p.V[s], p.F)[2]
        for c in REGLAGES:
            if c == "muscles-":
                continue
            nom = c if c in A.E["cibles"] else c + "|" + s
            if p.nom == "yeux":
                # chaque œil suit ses paupières, d'un bloc : place et taille
                e0 = R[s].ecart_cible(nom, lien)
                e = np.zeros_like(p.V[s])
                for sg in (1, -1):
                    m = p.V[s][:, 0] * sg > 0
                    q0 = p.V[s][m]
                    c0 = q0.mean(0)
                    X = np.c_[q0 - c0, np.ones(m.sum())]
                    k = np.linalg.lstsq(X, e0[m], rcond=None)[0]
                    tr = np.clip((k[0, 0] + k[1, 1]) / 2, -.2, .3)
                    e[m] = (k[3] + (q0 - c0) * tr) * (1.25 if c.startswith("yeux_ecart") else 1.0)
            else:
                e = R[s].ecart_cible(nom, lien)
                e = lisser_ecart(e, p.F, inv, p.n, (1 if c.startswith(("yeux", "pommettes", "sourcils", "levres", "nez", "sourire")) else 3) if p.nom == "corps" else 4)
                e = e * {"yeux_taille": 1.7, "yeux_incl": 1.7, "pommettes": 1.7, "yeux_ecart": 1.25, "fort": 1.15}.get(c.rstrip("+-"), 1.0)
                if c.startswith("machoire"):
                    e = lisser_ecart(e, p.F, inv, p.n, 6)
            p.cibles[(c, s)] = e
# les habits du kit et la coiffure ne suivent pas les réglages fins du visage au-delà du nécessaire
print("pièces : %.0f s" % (time.time() - t0))

# ================================================================ articulations et leurs écarts
JOINTS = {s: np.array([R[s].osq[n][0] for n in NOMS]) for s in "mf"}
ECARTS_J = {}
for s in "mf":
    p = PIECES["corps|" + s]
    M = np.zeros((p.n, len(NOMS)))
    np.add.at(M, (np.arange(p.n)[:, None], p.J), p.W)
    for c in REGLAGES:
        e = p.cibles[(c, s)]
        r = np.zeros((len(NOMS), 3))
        for k, n in enumerate(NOMS):
            pa = PARENT[n]
            w = M[:, k] * (M[:, RANG[pa]] if pa else M[:, k])
            if w.sum() < .3:
                w = M[:, k]
            r[k] = (w[:, None] * e).sum(0) / max(w.sum(), 1e-9)
        # symétrie : le milieu reste au milieu
        for k, n in enumerate(NOMS):
            if not n.endswith(("_l", "_r")):
                r[k, 0] = 0
        ECARTS_J[(c, s)] = r

# ================================================================ ce que chaque habit recouvre
@njit(cache=True)
def touche(O, D, T0, T1, T2, dmax, arriere):
    n = O.shape[0]
    r = np.full(n, 1e9)
    for i in range(n):
        for t in range(T0.shape[0]):
            # élimination rapide
            if min(T0[t, 1], T1[t, 1], T2[t, 1]) > O[i, 1] + dmax or max(T0[t, 1], T1[t, 1], T2[t, 1]) < O[i, 1] - dmax:
                continue
            if min(T0[t, 0], T1[t, 0], T2[t, 0]) > O[i, 0] + dmax or max(T0[t, 0], T1[t, 0], T2[t, 0]) < O[i, 0] - dmax:
                continue
            e1 = T1[t] - T0[t]
            e2 = T2[t] - T0[t]
            p = np.array([D[i, 1] * e2[2] - D[i, 2] * e2[1], D[i, 2] * e2[0] - D[i, 0] * e2[2], D[i, 0] * e2[1] - D[i, 1] * e2[0]])
            d = e1[0] * p[0] + e1[1] * p[1] + e1[2] * p[2]
            if abs(d) < 1e-14:
                continue
            q0 = O[i] - T0[t]
            u = (q0[0] * p[0] + q0[1] * p[1] + q0[2] * p[2]) / d
            if u < 0 or u > 1:
                continue
            q = np.array([q0[1] * e1[2] - q0[2] * e1[1], q0[2] * e1[0] - q0[0] * e1[2], q0[0] * e1[1] - q0[1] * e1[0]])
            v = (D[i, 0] * q[0] + D[i, 1] * q[1] + D[i, 2] * q[2]) / d
            if v < 0 or u + v > 1:
                continue
            l = (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) / d
            if l > -arriere and l < r[i]:
                r[i] = l
    return r


def bords_de(V, F, plis=False):
    """Les bords libres, en points serrés ; plis : aussi les rebords d'une étoffe repliée sur elle-même."""
    P, G, _ = souder(V, F, 1e-4)
    n = np.cross(P[G[:, 1]] - P[G[:, 0]], P[G[:, 2]] - P[G[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    e = {}
    for t, f in enumerate(G):
        for k in range(3):
            x, y = int(f[k]), int(f[(k + 1) % 3])
            e.setdefault((min(x, y), max(x, y)), []).append(t)
    u = [k for k, l in e.items() if len(l) == 1 or (plis and len(l) == 2 and n[l[0]] @ n[l[1]] < -.1)]
    if not u:
        return np.zeros((0, 3))
    a, b = np.array(u).T
    t = np.linspace(0, 1, 9)[:, None, None]
    return (P[a] * (1 - t) + P[b] * t).reshape(-1, 3)


def couvert(p, g, s, dmax, marge, arriere=.012):
    P_, G_ = p.V[s], g.V[s]
    N = p.N[s] if p.N else normales(P_, p.F)
    # la normale, et quelques directions autour : un pli ou une couture ne laisse pas de trou
    vus = np.zeros(p.n)
    for dx, dy, dz in ((0, 0, 0), (.35, 0, 0), (-.35, 0, 0), (0, .35, 0), (0, -.35, 0), (0, 0, .35), (0, 0, -.35)):
        D = N + [dx, dy, dz]
        D /= np.maximum(np.linalg.norm(D, axis=1, keepdims=True), 1e-9)
        vus += touche(P_.astype(float), D.astype(float), *(G_[g.F[:, k]].astype(float) for k in range(3)), dmax, arriere) < dmax
    ok = vus >= 5
    b = bords_de(G_, g.F)
    if len(b):
        ok &= cKDTree(b).query(P_)[0] > marge
    return ok


def remplace(p, g, s, dmax=.06, bord=.012):
    """Les habits du kit remplacent le corps au lieu de l'envelopper : la peau qu'ils cachent est celle dont le point le plus
    proche, sur un de leurs morceaux, n'est pas sur un bord libre."""
    import scipy.sparse.csgraph as cg
    V, F, _ = souder(g.V[s], g.F, 2e-4)
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]]])
    _, l = cg.connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(V), len(V))), directed=False)
    ok = np.zeros(p.n, bool)
    ba = np.array([[a, b, 6 - a - b] for a in range(7) for b in range(7 - a)]) / 6
    for c in np.unique(l):
        f = F[l[F[:, 0]] == c]
        aire = np.linalg.norm(np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]), axis=1).sum() / 2
        if aire < .02:
            continue
        P = np.einsum("bk,fkj->fbj", ba, V[f]).reshape(-1, 3)
        d, i = cKDTree(P).query(p.V[s])
        b = bords_de(V, f)
        if len(b) > 3:
            # les bords, en points serrés
            db = cKDTree(b).query(P[i])[0]
        else:
            db = np.full(p.n, 9.0)
        ok |= (d < dmax) & (db > bord)
    return ok


def cache_kit(p, g, s, h):
    """La peau sous un habit du kit : tout ce qu'il touche, sauf près de ses ouvertures (col, poignets, bas)."""
    V, G = p.V[s], g.V[s]
    o = R[s].osq
    dom = np.array(NOMS)[p.J[np.arange(p.n), p.W.argmax(1)]]
    de = lambda *n: np.isin(dom, [x for x in NOMS if x.startswith(n)])
    c = remplace(p, g, s) | couvert(p, g, s, .05, .0, .05)
    y, x = V[:, 1], np.abs(V[:, 0])
    if any(k in h for k in HAUTS):
        cou = o["neck_01"][0]
        # le haut du col, tout autour du cou
        m = (np.hypot(G[:, 0], G[:, 2] - cou[2] - .01) < .12) & (G[:, 1] > cou[1] - .10)
        az = np.arctan2(G[m, 0], G[m, 2] - cou[2] - .01)
        haut_ = np.array([G[m, 1][np.abs((az - a + np.pi) % (2 * np.pi) - np.pi) < .5].max(initial=cou[1] - .10) for a in np.linspace(-np.pi, np.pi, 25)])
        a = np.arctan2(V[:, 0], V[:, 2] - cou[2] - .01)
        col = np.interp(a, np.linspace(-np.pi, np.pi, 25), haut_)
        buste = de("spine", "pelvis", "clavicle", "upperarm") & (x < o["upperarm_l"][0][0] + .10)
        encolure = (x < .075) & (V[:, 2] > .0) & (y > cou[1] - .15) if ("Toile" in h and s == "m") else np.zeros(p.n, bool)
        c |= buste & ~encolure & (y > G[:, 1].min() + .07)
        c &= ~((de("neck", "Head") | (y > cou[1] - .04)) & (x < .10)) | (y < col - .028)
        c &= (y > G[:, 1].min() + .05) | ~de("pelvis", "thigh")
        c &= ~de("lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb") | (x < G[:, 0].max() - .035) & (("Veilleur" in h) | ("Pourpoint" in h) | ~de("index", "middle", "ring", "pinky", "thumb"))
    elif "Braies" in h:
        c |= de("pelvis", "thigh") & (y < G[:, 1].max() - .04)
        c &= (y > G[:, 1].min() + .012) & (y < G[:, 1].max() - .03)
    elif "Bottes" in h:
        c = de("calf", "foot", "ball") & (y < G[:, 1].max() + .004)
    return c


HABITS = [h for h in A.E["habits"] if h.startswith("Item") and h != "Item_Vet_CapucheVeilleur"]
HAUTS = ("Tuni", "Gamb", "Robe", "Pour", "Tabl", "Taba")
TETES = ("Chaperon", "Capuche", "Coiffe")
trouver = lambda nom, s: PIECES.get(nom + "|" + s) or PIECES.get(nom)
for cle, p in PIECES.items():
    p.couv = np.zeros(p.n, int)
    if p.nom.startswith(("yeux", "sourcils", "barbe")):
        continue
    for b, h in enumerate(HABITS):
        if h == p.nom or h == "Item_Out_Ceinture":
            continue
        tete = any(x in h for x in TETES)
        haut = any(x in h for x in HAUTS)
        cas = p.nom == "corps" or ("Braies" in p.nom and ("Bottes" in h or haut)) or (any(x in p.nom for x in HAUTS) and "Vet_Cha" in h or any(x in p.nom for x in HAUTS) and "Vet_Capuche" in h)
        if p.nom.startswith("cheveux"):
            cas = False
        if not cas:
            continue
        tout = np.ones(p.n, bool)
        for s in p.sexes:
            g = trouver(h, s)
            # les habits du kit remplacent le corps : la peau peut les dépasser de quelques centimètres
            kit = hasattr(g, "kit")
            if kit and p.nom == "corps":
                c = couvert(p, g, s, .06, .004, .03) if tete else cache_kit(p, g, s, h)
            else:
                c = couvert(p, g, s, .11 if "Robe" in h or "Bottes" in h else .07, .0 if kit else (.006 if tete else .012), .035 if kit else .012)
            y = p.V[s][:, 1]
            r = R[s]
            if p.nom == "corps":
                if "Sabots" in h:
                    c |= y < r.osq["foot_l"][0][1] + (.0 if "Sabots" in h else .10)
                    c &= y < r.osq["calf_l"][0][1]
                if haut:
                    main = np.isin(p.J[np.arange(p.n), p.W.argmax(1)], [RANG[n] for n in NOMS if n.startswith(("hand", "index", "middle", "ring", "pinky", "thumb", "Head"))])
                    c &= ~main if "Veilleur" not in h and "Pourpoint" not in h else ~np.isin(p.J[np.arange(p.n), p.W.argmax(1)], [RANG["Head"]])
                if tete and not kit:
                    c &= y < r.osq["Head"][0][1] - .01
            tout &= c
        p.couv |= tout.astype(int) << b
    # un sommet isolé non couvert au milieu d'une zone couverte : on le couvre
print("recouvrements : %.0f s" % (time.time() - t0))

# ================================================================ écriture
import struct, json, gzip
blob = bytearray()


def ecrire(a, typ, pas=0):
    a = np.asarray(a)
    if typ == "f":
        k = pas or 1 / 16384
        a = np.round(a.astype(np.float64) / k) * k
    b = a.astype({"f": "<f4", "i": "<i4", "h": "<i2", "B": "u1"}[typ]).tobytes()
    while len(blob) % 4:
        blob.append(0)
    o = len(blob)
    blob.extend(b)
    return [o, len(b)]


PAS = 1 / 8192
E = {"os": NOMS, "parents": [RANG[PARENT[n]] if PARENT[n] else -1 for n in NOMS], "habits": HABITS, "couches": planches.NOMS, "pas": PAS, "pieces": {}, "cibles": {},
     "joints": {s: [[round(float(x), 5) for x in v] for v in JOINTS[s]] for s in "mf"}, "teintes": INFOS}
BUTS = {"corps": (3000, 900), "yeux": (200, 60), "cheveux": (600, 200), "barbe": (500, 180), "sourcils": (120, 60)}
bilan = {}
for cle, p in PIECES.items():
    s0 = p.sexes[0]
    N0 = p.N[s0] if p.N else normales(p.V[s0], p.F)
    if hasattr(p, "lods"):
        l3 = [p.F] + [f for f in p.lods[1:]]
        while len(l3) < 3:
            l3.append(l3[-1])
        # une coupe raccourcie garde parfois les silhouettes lointaines de la coupe entière, avec des points qu'elle n'a plus
        l3 = [f if len(f) and f.max() < p.n else l3[0] for f in l3]
    else:
        f = p.nom.split("_")[0]
        b1, b2 = BUTS.get(f, (len(p.F) * .36, len(p.F) * .12))
        l3 = [p.F, alleger(p.V[s0], p.F, N0, b1, .03, .15), None]
        l3[2] = alleger(p.V[s0], l3[1], N0, b2, .10, .05)
    e = {"n": p.n, "couche": ecrire(p.couche, "B"), "role": ecrire(p.role, "B"), "ton": ecrire(p.ton, "f", 1 / 255), "couv": ecrire(p.couv, "i"), "uv": ecrire(p.uv, "f", 1 / 4096), "os": ecrire(p.J, "i"), "poids": ecrire(p.W, "f", 1 / 255),
         "lods": [[ecrire(f[:, [0, 2, 1]], "i"), ecrire(p.niv[k], "i") if p.niv is not None and p.niv[k] is not None and len(p.niv[k]) == len(f) else []] for k, f in enumerate(l3)]}
    for s in p.sexes:
        e[s] = ecrire(p.V[s], "f")
        if p.N:
            e["n" + s] = ecrire(p.N[s], "f", 1 / 127)
    if p.N:
        e["fus"] = ecrire(souder(p.V[s0], p.F)[2], "i")
    if p.masques is not None:
        e["masques"] = ecrire(p.masques, "f", 1 / 255)
        e["uv2"] = ecrire(p.uv2, "f", 1 / 1024)
    E["pieces"][cle] = e
    bilan[cle] = (p.n, [len(f) for f in l3])
    for (c, s), d in p.cibles.items():
        k = np.where(np.abs(d).max(1) > .00045)[0]
        if len(k):
            E["cibles"].setdefault(c + "|" + s, {"p": {}, "j": []})["p"][cle] = [ecrire(k, "i"), ecrire(np.clip(np.round(d[k] / PAS), -32767, 32767), "h")]
for (c, s), r in ECARTS_J.items():
    if np.abs(r).max() > .0004:
        E["cibles"].setdefault(c + "|" + s, {"p": {}, "j": []})["j"] = [[round(float(x), 5) for x in v] for v in r]
t = json.dumps(E, separators=(",", ":")).encode()
t += b" " * (-len(t) % 4)
brut = struct.pack("<I", len(t)) + t + bytes(blob)
z = gzip.compress(brut, 9, mtime=0)
open(SORTIE + "/corps.gz", "wb").write(struct.pack("<I", len(brut)) + z)
for k, v in bilan.items():
    print("%-34s %5d points, triangles %s" % (k, v[0], v[1]))
print("%.0f s ; brut %.1f Mo, écrit %.2f Mo" % (time.time() - t0, len(brut) / 1e6, len(z) / 1e6))
