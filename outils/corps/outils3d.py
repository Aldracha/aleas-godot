import numpy as np, heapq
try:
    from numba import njit
except ImportError:
    njit = lambda *a, **k: (a[0] if a and callable(a[0]) else (lambda f: f))

@njit(cache=True)
def profondeur(X, Y, Z, F, n):
    zb = np.full((n, n), -1e18)
    fi = np.full((n, n), -1)
    for t in range(F.shape[0]):
        i, j, k = F[t]
        x0, y0, x1, y1, x2, y2 = X[i], Y[i], X[j], Y[j], X[k], Y[k]
        d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-12: continue
        a0, a1 = max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 1, n - 1)
        b0, b1 = max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 1, n - 1)
        for yy in range(b0, b1 + 1):
            for xx in range(a0, a1 + 1):
                px, py = xx + .5, yy + .5
                b = ((px - x0) * (y2 - y0) - (x2 - x0) * (py - y0)) / d
                c = ((x1 - x0) * (py - y0) - (px - x0) * (y1 - y0)) / d
                a = 1 - b - c
                if a < -1e-6 or b < -1e-6 or c < -1e-6: continue
                z = a * Z[i] + b * Z[j] + c * Z[k]
                if z > zb[yy, xx]:
                    zb[yy, xx] = z; fi[yy, xx] = t
    return zb, fi

def directions(n):
    k = np.arange(n) + .5; ph = np.arccos(1 - 2 * k / n); th = np.pi * (1 + 5 ** .5) * k
    return np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)

def normales(P, F):
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, F[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)

def visibilite(P, F, nd=96, n=900, biais=0.02):
    """(ouverture 0-1 de chaque sommet, triangles vus de dehors)"""
    N = normales(P, F); vu = np.zeros(len(F), bool); num = np.zeros(len(P)); den = np.zeros(len(P))
    c = (P.max(0) + P.min(0)) / 2; r = np.linalg.norm(P.max(0) - P.min(0)) / 2 * 1.02; s = n / 2 / r
    for d in directions(nd):
        u = np.cross(d, [0, 1, 0.01]); u /= np.linalg.norm(u); w = np.cross(d, u); Q = P - c
        X, Y, Z = Q @ u * s + n / 2, Q @ w * s + n / 2, Q @ d
        zb, fi = profondeur(X, Y, Z, F, n); vu[np.unique(fi[fi >= 0])] = True
        co = N @ d; m = co > 0.05
        px, py = np.clip(X.astype(int), 0, n - 1), np.clip(Y.astype(int), 0, n - 1)
        ok = Z >= zb[py, px] - biais - 2 / s * np.sqrt(np.maximum(1 - co ** 2, 0)) / np.maximum(co, .2)
        den[m] += co[m]; num[m] += (co * ok)[m]
    return num / np.maximum(den, 1e-9), vu

def reduire(P, F, but, poids=None, garder=None, attr=None, poids_attr=0.0, sym=None):
    """Allège un maillage par effondrement d'arêtes sur un sommet EXISTANT : chaque sommet gardé est un sommet d'origine,
    donc toutes les morphologies restent valables. poids : importance par sommet ; garder : sommets intouchables."""
    P = np.asarray(P, float); F = [list(map(int, f)) for f in F]; n = len(P)
    poids = np.ones(n) if poids is None else poids
    Q = np.zeros((n, 4, 4)); inc = [set() for _ in range(n)]
    aretes = {}
    for t, f in enumerate(F):
        a, b, c = P[f]; nn = np.cross(b - a, c - a); A = np.linalg.norm(nn)
        if A > 1e-12:
            nn = nn / A; q = np.append(nn, -nn @ a); K = np.outer(q, q) * A
            for i in f: Q[i] += K * poids[i]
        for i in f: inc[i].add(t)
        for k in range(3):
            e = (min(f[k], f[k - 1]), max(f[k], f[k - 1])); aretes.setdefault(e, []).append(t)
    bord = set()
    for (i, j), ts in aretes.items():
        if len(ts) == 1:                       # bord libre : un plan perpendiculaire le retient
            bord |= {i, j}; f = P[F[ts[0]]]; nn = np.cross(f[1] - f[0], f[2] - f[0]); m = np.cross(P[j] - P[i], nn); l = np.linalg.norm(m)
            if l > 1e-12:
                m /= l; q = np.append(m, -m @ P[i]); K = np.outer(q, q) * np.linalg.norm(P[j] - P[i]) ** 2 * 4
                Q[i] += K * poids[i]; Q[j] += K * poids[j]
    vivant = np.ones(len(F), bool); mort = np.zeros(n, bool); ver = np.zeros(n, int); tas = []
    fixe = np.zeros(n, bool) if garder is None else garder
    def voisins(i): return {k for t in inc[i] for k in F[t]} - {i}
    def cout(i, j):
        """retirer i, le fondre dans j"""
        if fixe[i] or (i in bord and j not in bord): return None
        q = np.append(P[j], 1.0); c = q @ (Q[i] + Q[j]) @ q
        l = np.linalg.norm(P[i] - P[j]); c += 1e-4 * l * l * l * poids[i]
        if attr is not None: c += poids_attr * np.abs(attr[i] - attr[j]).sum() * l * l * poids[i]
        return c
    def pousser(i):
        for j in voisins(i):
            for a, b in ((i, j), (j, i)):
                c = cout(a, b)
                if c is not None: heapq.heappush(tas, (c, a, b, ver[a], ver[b]))
    for (i, j) in aretes:
        for a, b in ((i, j), (j, i)):
            c = cout(a, b)
            if c is not None: tas.append((c, a, b, 0, 0))
    heapq.heapify(tas); nb = len(F)
    def faire(i, j):
        nonlocal nb
        if mort[i] or mort[j] or i == j: return False
        com = voisins(i) & voisins(j); part = inc[i] & inc[j]
        if len(com) > len(part) or not part: return False        # garderait un maillage non propre
        for t in inc[i] - part:
            f = F[t]; a, b, d = P[f]; n0 = np.cross(b - a, d - a); g = [j if k == i else k for k in f]; a, b, d = P[g]; n1 = np.cross(b - a, d - a)
            l1 = np.linalg.norm(n1)
            if n0 @ n1 < 0.25 * np.linalg.norm(n0) * l1 or l1 < 1e-9: return False
        for t in part:
            vivant[t] = False; nb -= 1
            for k in F[t]: inc[k].discard(t)
        for t in list(inc[i]): F[t] = [j if k == i else k for k in F[t]]; inc[j].add(t)
        inc[i] = set(); mort[i] = True; Q[j] += Q[i]; ver[j] += 1; pousser(j)
        return True
    while nb > but and tas:
        c, i, j, vi, vj = heapq.heappop(tas)
        if mort[i] or mort[j] or ver[i] != vi or ver[j] != vj: continue
        if faire(i, j) and sym is not None and sym[i] >= 0 and sym[j] >= 0 and not fixe[sym[i]]:
            faire(sym[i], sym[j])                                 # la même chose de l'autre côté : le visage reste symétrique
    return np.array([F[t] for t in range(len(F)) if vivant[t]])

def miroir(P, tol=0.02):
    from scipy.spatial import cKDTree
    d, k = cKDTree(P).query(P * [-1, 1, 1]); return np.where(d < tol, k, -1)
