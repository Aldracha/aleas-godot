"""Pièces : corps, yeux, sourcils, vêtements. Chaque sommet est une combinaison de points d'origine : il suit les morphologies."""
from base import *; from outils3d import *
import scipy.sparse as sp
from scipy.spatial import cKDTree
S = ("male", "female")
def visible():
    """Ce qui se voit du corps (ni l'intérieur de la bouche, ni le fond des orbites), et l'ombre propre : calculé une fois."""
    import os, tempfile
    f = os.path.join(tempfile.gettempdir(), "aleas_corps_vue.npz")
    if not os.path.exists(f):
        F = tri(G["body"]); vue = np.zeros(len(F), bool); ao = {}
        for s in S:
            p = neutre(s); ao[s], vu = visibilite(p, F); vue |= vu; m = m_tete[F].min(1) > .9; vu2 = visibilite(p, F[m], 160, 1100)[1]; vue[np.where(m)[0][vu2]] = True
        np.savez(f, vue=vue, ao_m=ao["male"], ao_f=ao["female"])
    return f
P0 = {s: neutre(s) for s in S}; PM = (P0["male"] + P0["female"]) / 2
FB = tri(G["body"]); vz = np.load(visible()); FB = FB[vz["vue"]]
AO = (vz["ao_m"] + vz["ao_f"]) / 2
PIECES = {}
def unites(idx): return sp.csr_matrix((np.ones(len(idx)), (np.arange(len(idx)), idx)), (len(idx), NV))
class Piece:
    def __init__(s, nom, B, F, rest=None, role=0, ton=1.0, mat=1, os=None):
        s.nom, s.B, s.F = nom, sp.csr_matrix(B), np.asarray(F, int)
        n = s.B.shape[0]
        s.rest = rest or {x: s.B @ P0[x] for x in S}
        s.role = np.full(n, role) if np.isscalar(role) else np.asarray(role); s.ton = np.full(n, float(ton)) if np.isscalar(ton) else np.asarray(ton, float)
        s.mat = np.full(n, mat) if np.isscalar(mat) else np.asarray(mat)
        s.os = os if os is not None else s.B @ POIDS
        s.masques = np.zeros((n, 4)); s.uv = np.zeros((n, 2)); s.uvb = np.zeros((n, 2)); s.niv = np.zeros(len(s.F), int); s.cache = None; s.lods = []
    @property
    def n(s): return s.B.shape[0]
    def moy(s): return (s.rest["male"] + s.rest["female"]) / 2
    def _par_niveau(s, cond, f, nv, part, poids):
        a, b = [], []
        for k in range(4):
            g = f[nv == k]
            if len(g): g = cond(g, int(len(g) * min(part, 1)), poids); a.append(g); b.append(np.full(len(g), k))
        return np.vstack(a), np.concatenate(b)
    def garder(s):
        """Retire les sommets inutiles."""
        u, inv = np.unique(s.F, return_inverse=True); s.F = inv.reshape(-1, 3); s.B = s.B[u]; s.rest = {k: v[u] for k, v in s.rest.items()}
        for a in ("role", "ton", "mat", "os", "masques", "uv", "uvb"): setattr(s, a, getattr(s, a)[u])
        return s
    def alleger(s, but, poids=None, lods=(0.38, 0.13), poids_attr=0.0):
        cond = lambda f, b, w: reduire(s.moy(), f, b, w, attr=np.c_[s.role * 3.0, s.ton, s.masques] if poids_attr else None, poids_attr=poids_attr, sym=miroir(s.moy()))
        if s.niv.any():
            if len(s.F) > but: s.F, s.niv = s._par_niveau(cond, s.F, s.niv, but / len(s.F), poids); s.garder()
            s.lods, s.lniv = [], []; f, nv = s.F, s.niv
            for k in lods: f, nv = s._par_niveau(cond, f, nv, k * len(s.F) / max(len(f), 1), None); s.lods.append(f); s.lniv.append(nv)
            return s
        if len(s.F) > but: s.F = cond(s.F, but, poids)
        s.niv = np.zeros(len(s.F), int); s.garder(); s.lods = []
        f = s.F
        for k in lods:
            f = cond(f, int(but * k), None); s.lods.append(f)
        return s
def joindre(nom, *ps):
    d = np.cumsum([0] + [p.n for p in ps]); r = Piece(nom, sp.vstack([p.B for p in ps]), np.vstack([p.F + d[k] for k, p in enumerate(ps)]), {x: np.vstack([p.rest[x] for p in ps]) for x in S},
              np.concatenate([p.role for p in ps]), np.concatenate([p.ton for p in ps]), np.concatenate([p.mat for p in ps]), np.vstack([p.os for p in ps]))
    r.masques = np.vstack([p.masques for p in ps]); r.niv = np.concatenate([p.niv for p in ps])
    if all(len(p.lods) == len(ps[0].lods) and p.lods for p in ps):
        r.lods = [np.vstack([p.lods[i] + d[k] for k, p in enumerate(ps)]) for i in range(len(ps[0].lods))]
    return r
# ================================================================ mesures utiles
j = {n: joint(PM, OS[n] + "____head") for n in NOMS}
yeux = {c: PM[np.unique(tri(G[f"helper-{c}-eye"]))].mean(0) for c in "lr"}
sommet = PM[np.unique(FB)][:, 1].max(); menton = None
def zone(nom, deux=False, p=1.0):
    d = np.linalg.norm(T(nom, deux), axis=1); return np.clip(d / d.max(), 0, 1) ** p
levres = np.clip(np.maximum(zone("mouth/mouth-upperlip-volume-incr"), zone("mouth/mouth-lowerlip-volume-incr")) * 2.2 - .5, 0, 1)
hb = j["Head"]; bouche = (PM * levres[:, None]).sum(0) / levres.sum()
tete_v = np.where(m_tete[:13380] > .9)[0]; yt = PM[tete_v]
ax = (yt[:, 0].max() - yt[:, 0].min()) / 2                       # demi-largeur, oreilles comprises
devant = yt[:, 2].max(); arriere = yt[:, 2].min()
tempe = np.abs(yt[(np.abs(yt[:, 1] - yeux["l"][1]) < .35) & (yt[:, 2] > yeux["l"][2] - 1.1)][:, 0]).max()
print("tête : sommet %.2f, yeux %.2f, bouche %.2f, demi-largeur %.2f (oreilles %.2f), z %.2f à %.2f" % (sommet, yeux["l"][1], bouche[1], tempe, ax, arriere, devant))
cz = yeux["l"][2] - .95; MENT = bouche[1] - .42; HT = sommet - MENT       # axe des oreilles, bas du menton, hauteur de la tête
def azimut(p): return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - cz))          # 0 devant, 180 derrière
def haut(p): return (p[:, 1] - MENT) / HT
def ligne(az, pts):
    a, b = zip(*pts); return np.interp(az, a, b)
IMPLANT = [(0, .785), (22, .795), (38, .755), (52, .70), (66, .59), (74, .46), (82, .44), (92, .58), (112, .56), (124, .34), (140, .20), (180, .13)]
def crane(p): return haut(p) - ligne(azimut(p), IMPLANT)             # > 0 : cheveux
BARBE = [(0, .36), (18, .33), (30, .28), (44, .29), (58, .36), (70, .46), (80, .48), (86, .30), (180, -.5)]
def barbe_z(p):
    """> 0 : zone de barbe (mâchoire, menton, moustache), sans les lèvres."""
    a = ligne(azimut(p), BARBE) - haut(p); b = haut(p) + .20 + .10 * np.clip((azimut(p) - 40) / 45, 0, 1) * 2.0; return np.minimum(a, b) * HT
# ================================================================ corps
def corps():
    idx = np.unique(FB); inv = -np.ones(NV, int); inv[idx] = np.arange(len(idx)); F = inv[FB]
    p = Piece("corps", unites(idx), F, mat=0, role=0)
    # le détail du buste est lissé : ce corps porte toujours au moins ses sous-vêtements
    for s in S:
        for c in "LR":
            pt = joint(P0[s], f"breast.{c}____tail"); d = np.linalg.norm(p.rest[s] - pt, axis=1); w = np.exp(-(d / .42) ** 2)[:, None]
            A = sp.coo_matrix((np.ones(len(F) * 6), (np.r_[F[:, 0], F[:, 1], F[:, 2], F[:, 1], F[:, 2], F[:, 0]], np.r_[F[:, 1], F[:, 2], F[:, 0], F[:, 0], F[:, 1], F[:, 2]])), (p.n, p.n)).tocsr(); A = sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
            for _ in range(25): p.rest[s] = p.rest[s] * (1 - w) + (A @ p.rest[s]) * w
    q = PM[idx]; t = m_tete[idx] > .5
    p.ton = .66 + .36 * np.clip(AO[idx], 0, 1) ** .8
    rou = .9 * zone("cheek/cheek-volume-incr", True)[idx] + .8 * zone("nose/nose-point-up")[idx] + .5 * zone("ears/ear-scale-incr", True, .5)[idx] + .25 * zone("chin/chin-prominent-incr")[idx]
    mains = np.maximum(m_main["L"], m_main["R"])[idx]; bouts = np.zeros(p.n)
    for a in ("LeftHandIndex2", "RightHandIndex2", "LeftHandThumb2", "RightHandThumb2"): bouts += POIDS[idx, NOMS.index(a)]
    p.masques[:, 0] = levres[idx] * t; p.masques[:, 1] = np.clip(rou + .45 * bouts + .15 * mains, 0, 1)
    p.masques[:, 2] = np.clip(barbe_z(q) * 2.2 + .1, 0, 1) * t * (1 - levres[idx]); p.masques[:, 3] = np.clip(crane(q) * HT * 2.2 + .15, 0, 1) * t
    # les marques : à plat sur le visage, et sur le haut du bras gauche
    u = q[:, 0] / (tempe * 2.3) + .5; v_ = 1 - (haut(q) + .06) / 1.12; loin = ~t | (q[:, 2] < cz + .25)
    p.uv = np.c_[np.where(loin, np.where(u > .5, 1, 0), np.clip(u, 0, 1)), np.clip(v_, 0, 1)]
    e, c_ = j["LeftArm"], j["LeftForeArm"]; axe = (c_ - e) / np.linalg.norm(c_ - e); l = np.linalg.norm(c_ - e); a_ = (q - e) @ axe / l; dz = q[:, 2] - (e + np.outer(a_ * l, axe))[:, 2]
    bras = (POIDS[idx, NOMS.index("LeftArm")] + POIDS[idx, NOMS.index("LeftShoulder")] > .5) & (q[:, 0] > j["LeftArm"][0] - .2)
    p.uvb = np.c_[np.where(bras, np.clip(dz / 1.3 + .5, 0, 1), 0), np.where(bras, np.clip(a_ * 1.1, 0, 1), 0)]
    # allègement : le visage garde son dessin, le reste est simple
    poids = np.ones(p.n) * 1.0
    vis = t & (q[:, 2] > cz + .15) & (haut(q) < .74); poids[vis] = 45; poids[vis & (p.masques[:, 0] > .1)] = 160
    for c in "lr": poids[np.linalg.norm(q - yeux[c], axis=1) < .36] = 420
    poids[zone("ears/ear-scale-incr", True)[idx] > .25] = 7
    poids[mains > .5] = 3.2; poids[np.maximum(m_pied["L"], m_pied["R"])[idx] > .5] = .8
    poids[t & ~vis & (zone("ears/ear-scale-incr", True)[idx] <= .25)] = 1.3
    p.masques[:, 1] *= .9
    return p.alleger(7600, poids, (.42, .13), .012)
# ================================================================ yeux : une calotte, l'iris en anneaux nets
def lier(q, base, k=3):
    """Lie des points neufs (moyenne des deux corps) aux points `base` les plus proches : ils en suivront les morphologies."""
    base = np.asarray(base); d, i = cKDTree(PM[base]).query(q, k); d = np.asarray(d).reshape(len(q), -1); i = np.asarray(i).reshape(len(q), -1)
    w = 1 / np.maximum(d, 1e-3) ** 2; w /= w.sum(1, keepdims=True)
    return sp.csr_matrix((w.ravel(), (np.repeat(np.arange(len(q)), i.shape[1]), base[i].ravel())), (len(q), NV))
def suivre(q, base, k=3):
    """(B, rest) : le point garde son écart à ses points d'attache, sur chaque corps."""
    B = lier(q, base, k); return B, {s: q + B @ (P0[s] - PM) for s in S}
def oeil():
    ps = []
    for c, sg in (("l", 1), ("r", -1)):
        v = np.unique(tri(G[f"helper-{c}-eye"])); o = (PM[v].max(0) + PM[v].min(0)) / 2; r = np.linalg.norm(PM[v] - o, axis=1).mean() * 1.005
        anneaux = [(0, 1), (11, 1), (12.5, 2), (24, 2), (26, 3), (28.5, 3), (30, 4), (52, 4), (80, 4)]; m = 14; q, role, F = [], [], []
        dv = np.array([sg * .035, -.02, 1.0]); dv /= np.linalg.norm(dv); ux = np.cross([0, 1, 0], dv); ux /= np.linalg.norm(ux); uy = np.cross(dv, ux)
        for k, (a, ro) in enumerate(anneaux):
            for i in range(m):
                t = 2 * np.pi * i / m; a_ = np.radians(a); q.append(o + r * (np.cos(a_) * dv + np.sin(a_) * (np.cos(t) * ux + np.sin(t) * uy))); role.append(ro)
                if k:
                    x, y = (k - 1) * m + i, (k - 1) * m + (i + 1) % m; F += [[x, x + m, y + m], [x, y + m, y]] if k > 1 else [[x, x + m, y + m]]
        n0 = len(q)                                        # le reflet
        for (dx, dy) in ((-.3, .22), (-.12, .22), (-.12, .42), (-.3, .42)):
            w = dv + dx * ux + dy * uy; q.append(o + r * 1.012 * w / np.linalg.norm(w)); role.append(5)
        F += [[n0, n0 + 1, n0 + 2], [n0, n0 + 2, n0 + 3]]
        B, rest = suivre(np.array(q), v); p = Piece("oeil", B, F, rest, role=np.array(role), mat=4, os=np.eye(len(NOMS))[[NOMS.index("Head")] * len(q)])
        p.ton = np.where(np.array(role) == 4, 1.0, 1.0); p.garder(); ps.append(p)
    p = joindre("yeux", *ps); p.lods = [p.F, p.F[: 0]]; return p
def cils():
    """Le trait de la paupière du haut."""
    ps = []
    for c in "lr":
        f = tri(G[f"helper-{c}-eyelashes-2"]); v = np.unique(f); inv = np.zeros(NV, int); inv[v] = np.arange(len(v))
        p = Piece("cils", unites(v), inv[f], role=0, mat=3); ps.append(p)
    return joindre("cils", *ps)
SOURCILS = {1: (.055, 1.0, .0), 2: (.115, 1.0, .0), 3: (.10, .68, .0), 4: (.075, 1.04, .09)}       # hauteur, longueur, arc
def sourcils(k):
    h, L, arc = SOURCILS[k]; ps = []; face = np.unique(FB); face = face[(m_tete[face] > .5) & (PM[face][:, 2] > cz + .3)]; ar = cKDTree(PM[face][:, :2]); N = normales(PM, FB)[face]
    for c, sg in (("l", 1), ("r", -1)):
        o = yeux[c]; q, F, m = [], [], 7
        for i in range(m + 1):
            t = i / m; x = o[0] + sg * (-.27 + .60 * t * L); y = o[1] + .222 + .05 * np.sin(min(t * 1.25, 1) * np.pi * .62) - .075 * max(t - .62, 0) / .38 + arc * np.sin(np.pi * t * .9) * .8
            e = h * (.62 + .5 * np.sin(np.pi * min(t * 1.1 + .15, 1)) ** 1) * (1 - .72 * max(t - .5, 0) / .5) * (.75 if i == 0 else 1)
            for dy, hors in ((-e / 2, .004), (0, .05 + h * .22), (e / 2, .004)):
                d, w = ar.query([x, y + dy], 4); w_ = 1 / np.maximum(d, 1e-3) ** 2; w_ /= w_.sum(); z = PM[face[w]][:, 2] @ w_; nn = N[w].T @ w_; nn /= np.linalg.norm(nn); q.append(np.array([x, y + dy, z]) + nn * hors)
            if i:
                a = (i - 1) * 3
                for b in (0, 1): F += [[a + b, a + b + 3, a + b + 4], [a + b, a + b + 4, a + b + 1]] if sg > 0 else [[a + b, a + b + 4, a + b + 3], [a + b, a + b + 1, a + b + 4]]
        B, rest = suivre(np.array(q), face); ps.append(Piece("s", B, F, rest, mat=3, ton=np.tile([.8, 1.05, .95], m + 1), os=np.eye(len(NOMS))[[NOMS.index("Head")] * len(q)]))
    p = joindre(f"sourcils_{k}", *ps); p.lods = [p.F, p.F]; return p
