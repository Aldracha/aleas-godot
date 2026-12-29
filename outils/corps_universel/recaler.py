"""Recale notre premier corps (MakeHuman, CC0) sur ceux d'Universal Base Characters, os par os puis par petites touches.
Tout ce qu'on avait fait dessus (réglages du visage, maigre, fort, âge, robes, coiffures) passe ainsi sur le nouveau corps."""
from lire import *
import scipy.sparse as sp
import scipy.sparse.linalg as spl
from scipy.spatial import cKDTree
from scipy.interpolate import RBFInterpolator

VERS = {"Hips": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03", "Neck": "neck_01", "Head": "Head"}
for L, c in (("Left", "_l"), ("Right", "_r")):
    VERS.update({L + "Shoulder": "clavicle" + c, L + "Arm": "upperarm" + c, L + "ForeArm": "lowerarm" + c, L + "Hand": "hand" + c, L + "HandThumb1": "thumb_01" + c, L + "HandThumb2": "thumb_02" + c,
                 L + "HandIndex1": "middle_01" + c, L + "HandIndex2": "middle_02" + c, L + "UpLeg": "thigh" + c, L + "Leg": "calf" + c, L + "Foot": "foot" + c})
# repères du visage : notre corps -> le nouveau (milieu : y, z)
MILIEU = {"m": [(.8446, .172, 1.7135, .0945), (.8148, .1642, 1.696, .0918), (.7778, .1875, 1.656, .1150), (.7665, .1770, 1.6466, .1098), (.7600, .1733, 1.6405, .0925), (.7490, .1777, 1.6300, .0954), (.7393, .1675, 1.6243, .0880),
                (.7335, .1728, 1.6160, .0911), (.7200, .1653, 1.6071, .0843), (.7075, .1685, 1.5936, .0861), (.6920, .1569, 1.5840, .0750), (.6840, .1010, 1.5785, .0360)],
          "f": [(.7050, .1506, 1.677, .0909), (.6800, .1495, 1.6547, .0884), (.6481, .1691, 1.6171, .1119), (.6379, .1617, 1.6083, .1072), (.6290, .1560, 1.6011, .0928), (.6205, .1604, 1.5925, .0968), (.6118, .1524, 1.5838, .0878),
                (.6060, .1556, 1.5775, .0908), (.5925, .1457, 1.5664, .0828), (.5870, .1466, 1.5560, .0834), (.5730, .1405, 1.5437, .0760), (.5680, .0907, 1.5400, .0370)]}
COIN = {"m": (.0211, .7416, .1661, .0259, 1.6245, .0699), "f": (.0196, .6136, .1491, .0254, 1.5846, .0738)}
OREILLE = {"m": (.0966, .8104, .0356, .0906, 1.7041, -.0280), "f": (.0950, .6683, .0291, .0889, 1.6598, -.0411)}


def tourne(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


class Recalage:
    def __init__(self, anc, s):
        self.s = s
        self.anc = anc
        self.g = Gltf(f"{QB}/Base Characters/Godot - UE/Superhero_{'Male' if s == 'm' else 'Female'}_FullBody.gltf")
        self.osq = self.g.os()
        P = self.g.pieces()
        self.qcorps = [p for p in P if "Superhero" in p["mat"]][0]
        self.qyeux = [p for p in P if "Eyes" in p["mat"]][0]
        self.qsourcils = [p for p in P if "Hair" in p["mat"]][0]
        self.qnoms = [self.g.g["nodes"][j]["name"] for j in self.g.g["skins"][0]["joints"]]
        self.c = anc.piece("corps")
        self.noms = anc.E["os"]
        self.j = np.array(anc.E["joints"][s])
        self.F = self.c["lods"][0][0]
        self._affines()
        self.X0 = self.lbs(self.c[s], self.c["os"], self.c["poids"])[0]
        self._coller()

    def _affines(self):
        s, V = self.s, self.c[self.s]
        i = {n: k for k, n in enumerate(self.noms)}
        q = {n: self.osq[VERS[n]][0] for n in self.noms}
        dom = self.c["os"][np.arange(self.c["n"]), self.c["poids"].argmax(1)]
        qdom = self.qcorps["J"][np.arange(len(self.qcorps["J"])), self.qcorps["W"].argmax(1)]
        A = np.zeros((len(self.noms), 3, 4))
        # buste : une seule règle, des hanches aux épaules
        ya, yb = self.j[i["LeftUpLeg"]][1], self.j[i["LeftArm"]][1]
        qa, qb = q["LeftUpLeg"][1], q["LeftArm"][1]
        ky = (qb - qa) / (yb - ya)
        kx = q["LeftArm"][0] / self.j[i["LeftArm"]][0]
        bu = lambda v: (np.abs(v[:, 1] - np.median(v[:, 1])) < .12)
        tr = V[np.isin(dom, [i["Spine1"], i["Spine2"], i["Spine"]])]
        qt = self.qcorps["V"][np.isin(qdom, [self.qnoms.index(n) for n in ("spine_01", "spine_02", "spine_03")])]
        zc, zq = (tr[:, 2].max() + tr[:, 2].min()) / 2, (qt[:, 2].max() + qt[:, 2].min()) / 2
        kz = (qt[:, 2].max() - qt[:, 2].min()) / (tr[:, 2].max() - tr[:, 2].min())
        B = np.array([[kx, 0, 0, 0], [0, ky, 0, qa - ky * ya], [0, 0, kz, zq - kz * zc]])
        for n in self.noms:
            A[i[n]] = B
        # tête : par les yeux et le sommet du crâne
        yy = self.anc.piece("yeux")[s]
        oy = yy[yy[:, 0] > 0].mean(0)
        qy = self.qyeux["V"][self.qyeux["V"][:, 0] > 0].mean(0)
        kt = (self.qcorps["V"][:, 1].max() - qy[1]) / (V[:, 1].max() - oy[1])
        self.oeil = (oy, yy[:, 2].max(), qy, self.qyeux["V"][:, 2].max(), kt)
        T = np.array([[kt, 0, 0, 0], [0, kt, 0, qy[1] - kt * oy[1]], [0, 0, kt, self.oeil[3] - kt * self.oeil[1]]])
        A[i["Head"]] = T
        A[i["Neck"]] = (T + B) / 2
        # membres
        enf = {"Arm": "ForeArm", "ForeArm": "Hand", "Hand": "HandIndex1", "UpLeg": "Leg", "Leg": "Foot", "HandIndex1": "HandIndex2", "HandThumb1": "HandThumb2"}
        for L in ("Left", "Right"):
            for a in ("Arm", "ForeArm", "Hand", "HandIndex1", "HandIndex2", "HandThumb1", "HandThumb2", "UpLeg", "Leg", "Foot"):
                n = L + a
                if a in enf:
                    d, dq = self.j[i[L + enf[a]]] - self.j[i[n]], q[L + enf[a]] - q[n]
                elif a == "Foot":
                    d, dq = np.array([0, 0, 1.0]), np.array([0, 0, 1.0])
                else:
                    av = L + {"HandIndex2": "HandIndex1", "HandThumb2": "HandThumb1"}[a]
                    d, dq = self.j[i[n]] - self.j[i[av]], q[n] - q[av]
                R = tourne(d, dq)
                u = d / np.linalg.norm(d)
                long_ = np.linalg.norm(dq) / np.linalg.norm(d)
                v, vq = V[dom == i[n]], self.qcorps["V"][qdom == self.qnoms.index(VERS[n])]
                if a in ("Arm", "ForeArm", "UpLeg", "Leg"):
                    uq = dq / np.linalg.norm(dq)
                    r = np.median(np.linalg.norm(np.cross(v - self.j[i[n]], u), axis=1))
                    rq = np.median(np.linalg.norm(np.cross(vq - q[n], uq), axis=1))
                    k = rq / r
                elif a == "Foot":
                    k = long_ = (vq[:, 2].max() - vq[:, 2].min()) / (v[:, 2].max() - v[:, 2].min()) if len(vq) else 1.0
                else:
                    k = long_ = min(long_, 1.15) if a == "Hand" else 1.0
                S = R @ (k * np.eye(3) + (long_ - k) * np.outer(u, u))
                A[i[n]] = np.c_[S, q[n] - S @ self.j[i[n]]]
        self.A = A

    def lbs(self, V, os_, w):
        """(place, partie linéaire) de chaque point."""
        M = np.einsum("nk,nkij->nij", w, self.A[os_])
        return np.einsum("nij,nj->ni", M[:, :, :3], V) + M[:, :, 3], M[:, :, :3]

    def _coller(self):
        s, V = self.s, self.c[self.s]
        X = self.X0.copy()
        # visage : les repères d'abord
        G, H = [], []
        def lier(a, b):
            G.append(a); H.append(b)
        for y, z, qy, qz in MILIEU[s]:
            lier((0, y, z), (0, qy, qz))
        for sg in (1, -1):
            a = COIN[s]; lier((sg * a[0], a[1], a[2]), (sg * a[3], a[4], a[5]))
            a = OREILLE[s]; lier((sg * a[0], a[1], a[2]), (sg * a[3], a[4], a[5]))
            oy, oz, qy, qz, kt = self.oeil
            for dx, dy in ((0, 0), (.016, 0), (-.016, 0), (0, .009), (0, -.009)):
                rq = .0150 if s == "m" else .0165
                lier((sg * oy[0] + dx, oy[1] + dy, oz - .004 * (dx != 0)), (sg * qy[0] + dx * rq / .0172, qy[1] + dy * rq / .0172, qz - .004 * (dx != 0)))
        i = V[:, 1].argmax(); lier(V[i], self.qcorps["V"][self.qcorps["V"][:, 1].argmax()])
        G, H = np.array(G), np.array(H)
        T = self.A[self.noms.index("Head")]
        G2 = G @ T[:, :3].T + T[:, 3]
        # nuque et épaules ne bougent pas
        loin = np.array([[x, y, z] for x in (-.2, .2) for y in (G2[:, 1].min() - .16,) for z in (-.15, .1)] + [[0, G2[:, 1].min() - .14, -.1], [0, G2[:, 1].min() - .14, .1]])
        rbf = RBFInterpolator(np.r_[G2, loin], np.r_[H - G2, 0 * loin], kernel="thin_plate_spline", smoothing=1e-7)
        tete = (self.c["poids"] * np.isin(self.c["os"], [self.noms.index("Head")])).sum(1) + .7 * (self.c["poids"] * np.isin(self.c["os"], [self.noms.index("Neck")])).sum(1)
        self.rbf = rbf
        X += rbf(X) * np.clip(tete, 0, 1)[:, None]
        # puis tout le corps, de moins en moins raide
        QV, QF, _ = souder(self.qcorps["V"], self.qcorps["F"])
        self.QV, self.QF = QV, QF
        QN = normales(QV, QF)
        # points serrés sur la surface d'arrivée
        ba = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [1 / 3] * 3, [.5, .5, 0], [0, .5, .5], [.5, 0, .5]])
        pts = np.einsum("bk,fkj->fbj", ba, QV[QF]).reshape(-1, 3)
        nn = np.einsum("bk,fkj->fbj", ba, QN[QF]).reshape(-1, 3)
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        arbre = cKDTree(pts)
        F, n = self.F, len(X)
        e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
        W = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
        W.data[:] = 1
        L = sp.diags(1 / np.maximum(np.asarray(W.sum(1)).ravel(), 1)) @ W - sp.eye(n)
        LL = (L.T @ L + .15 * (sp.diags(np.asarray(W.sum(1)).ravel()) - W) / 6).tocsr()
        main = (self.c["poids"] * np.isin(self.c["os"], [k for k, x in enumerate(self.noms) if "Hand" in x])).sum(1)
        for it, raide in enumerate(np.geomspace(60, .6, 22)):
            N = normales(X, F)
            d, k = arbre.query(X, 12, distance_upper_bound=np.where(tete > .3, .022, .07 - .002 * it).max())
            d = np.where(d < np.where(tete > .3, .014, .07 - .002 * it)[:, None], d, np.inf)
            ok = np.isfinite(d)
            k = np.where(ok, k, 0)
            al = np.einsum("nkj,nj->nk", nn[k], N)
            cout = np.where(ok & (al > .35), d + .03 * (1 - al), 9.0)
            m = cout.argmin(1)
            bon = cout[np.arange(n), m] < 9
            but = pts[k[np.arange(n), m]]
            # seulement selon la normale d'arrivée au début : la surface glisse sans se tordre
            nb = nn[k[np.arange(n), m]]
            dep = ((but - X) * nb).sum(1)[:, None] * nb if it < 16 else but - X
            w = bon * (1 - .9 * np.clip(main, 0, 1))
            D = spl.spsolve((sp.diags(w + .03) + raide * LL).tocsc(), w[:, None] * dep)
            X = X + D
        self.X = X
        d, _ = arbre.query(X)
        self.ecart = d
        self.res = X - self.X0
        self.arbre0 = cKDTree(self.X0)

    # ------------------------------------------------ passer du premier corps au nouveau
    def deplacer(self, V, os_, w, k=14):
        """Un habit ou une coiffure du premier corps, sur le nouveau : (place, partie linéaire)."""
        Y, M = self.lbs(V, os_, w)
        d, i = self.arbre0.query(Y, k)
        p = 1 / (d + .004) ** 2
        p /= p.sum(1, keepdims=True)
        return Y + np.einsum("nk,nkj->nj", p, self.res[i]), M

    def attache(self, V, k=10):
        """Pour des points du nouveau corps (ou de ses habits) : à quels points de notre premier corps ils tiennent."""
        if not hasattr(self, "_ax"):
            self._bons = np.where(self.ecart < .004)[0]              # pas l'intérieur de la bouche
            self._ax = cKDTree(self.X[self._bons])
            self._M = self.lbs(self.c[self.s], self.c["os"], self.c["poids"])[1]
        d, i = self._ax.query(V, k)
        p = np.exp(-(d / np.maximum(d[:, :1] * 1.6, .006)) ** 2)
        i = self._bons[i]
        return i, p / p.sum(1, keepdims=True)

    def ecart_cible(self, nom, lien):
        """L'écart d'une cible (réglage) à ces points."""
        e = self.anc.cible(nom, "corps", self.c["n"])
        if e is None:
            return None
        e = np.einsum("nij,nj->ni", self._M, e)
        i, p = lien
        return np.einsum("nk,nkj->nj", p, e[i])
