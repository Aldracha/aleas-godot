"""Toute la garde-robe du jeu, et ce que chaque habit recouvre."""
from poils import *
@njit(cache=True)
def touche(O, D, A, B, C, dmax):
    n = O.shape[0]; r = np.full(n, 1e9)
    for i in range(n):
        for t in range(A.shape[0]):
            e1x, e1y, e1z = B[t, 0] - A[t, 0], B[t, 1] - A[t, 1], B[t, 2] - A[t, 2]; e2x, e2y, e2z = C[t, 0] - A[t, 0], C[t, 1] - A[t, 1], C[t, 2] - A[t, 2]
            px = D[i, 1] * e2z - D[i, 2] * e2y; py = D[i, 2] * e2x - D[i, 0] * e2z; pz = D[i, 0] * e2y - D[i, 1] * e2x; d = e1x * px + e1y * py + e1z * pz
            if abs(d) < 1e-12: continue
            tx, ty, tz = O[i, 0] - A[t, 0], O[i, 1] - A[t, 1], O[i, 2] - A[t, 2]; u = (tx * px + ty * py + tz * pz) / d
            if u < 0 or u > 1: continue
            qx = ty * e1z - tz * e1y; qy = tz * e1x - tx * e1z; qz = tx * e1y - ty * e1x; v = (D[i, 0] * qx + D[i, 1] * qy + D[i, 2] * qz) / d
            if v < 0 or u + v > 1: continue
            l = (e2x * qx + e2y * qy + e2z * qz) / d
            if l > -.03 and l < r[i]: r[i] = l
    return r
def couvert(p, g, dmax=.9, marge=.16):
    """Sommets de la pièce p cachés sous l'habit g, sur les deux corps."""
    res = np.ones(p.n, bool)
    for s in S:
        P_, G_ = p.rest[s], g.rest[s]; N = normales(P_, p.F); r = touche(P_, N, *(G_[g.F[:, k]] for k in range(3)), dmax); ok = r < dmax
        bd = np.unique(np.concatenate([np.array(b) for b in bords(g.F)] or [np.zeros(0, int)])).astype(int)
        # loin des bords libres de l'habit (l'ourlet)
        e = [i for i in bd]; 
        if len(e): ok &= cKDTree(G_[e]).query(P_)[0] > (marge if marge else .16)
        res &= ok
    return res
def tete_et_epaules(champ, ec, lisse=26, nom="chaperon", but=560, role=0, mat=1, evase=None, role_ourlet=0, ourlet=.07):
    """Capuche : taillée dans la tête et les épaules, lissée jusqu'à ne plus voir les oreilles."""
    m = (PM[FB][:, :, 1].min(1) > j["Spine2"][1] - .6); f = FB[m]; v = np.unique(f); inv = np.zeros(NV, int); inv[v] = np.arange(len(v)); sauv = {s: P0[s].copy() for s in S}
    for s in S: P0[s][:] = sauv[s] + APL
    try:
        B, F = couper(unites(v), inv[f], champ(PM[v])); r = etoffe(nom, B, F, ecart=ec, lisse=lisse, role=role, role_ourlet=role_ourlet, but=but, mat=mat, ourlet=ourlet, evase=evase)
    finally:
        for s in S: P0[s][:] = sauv[s]
    return r
def fenetre(larg=.62, h0=-.02, h1=.86):
    """> 0 hors de l'ouverture du visage."""
    def f(p): e = np.hypot(p[:, 0] / (tempe * larg * 1.55), (haut(p) - (h0 + h1) / 2) / ((h1 - h0) / 2)) - 1; return np.where(p[:, 2] < cz + .02, 9.0, e)
    return f
def pelerine(bas_y, manche):
    def f(p): b = bras_de(p); return np.where(b > 0, (manche - b), np.where(haut(p) > -.3, 9.0, p[:, 1] - bas_y))
    return f
def panneau(nom, x0, x1, y0, y1, nx, ny, devant_, ec, forme=None, role=0, mat=1, but=None, ton=1.0):
    """Un pan d'étoffe posé devant (ou derrière) : tablier, tabard, blason."""
    v = np.r_[TI[bras_de(PM[TI]) < .15], SK_]; sg = 1 if devant_ else -1; v = v[(PM[v][:, 2] - .3) * sg > 0]; ar = cKDTree(PM[v][:, :2]); qs, F = [], []
    for a in range(ny + 1):
        y = y0 + (y1 - y0) * a / ny
        for b in range(nx + 1):
            x = x0 + (x1 - x0) * b / nx; 
            if forme: x, yy = forme(b / nx * 2 - 1, a / ny)
            else: yy = y
            k = ar.query_ball_point([x, yy], .55) or [ar.query([x, yy])[1]]; z = (PM[v[k]][:, 2] * sg).max(); qs.append([x, yy, z * sg])
    for a in range(ny):
        for b in range(nx): x, y, z, w = a * (nx + 1) + b, a * (nx + 1) + b + 1, (a + 1) * (nx + 1) + b + 1, (a + 1) * (nx + 1) + b; F += [[x, y, z], [x, z, w]] if devant_ else [[x, z, y], [x, w, z]]
    qs = np.array(qs); Z = qs[:, 2].reshape(ny + 1, nx + 1)
    for _ in range(3): Z[1:-1] = Z[1:-1] * .5 + (Z[:-2] + Z[2:]) * .25; Z[:, 1:-1] = Z[:, 1:-1] * .5 + (Z[:, :-2] + Z[:, 2:]) * .25
    qs[:, 2] = Z.ravel() + ec * sg; B, rest = suivre(qs, v, 4); p = Piece(nom, B, np.array(F), rest, role=role, mat=mat, ton=ton); bd = np.zeros(p.n, bool)
    for b in bords(p.F): bd[b] = True
    p.ton = np.where(bd, .86, 1.0) * ton; p.lods = [p.F, p.F]; return p
def garde_robe():
    V_ = {}; V = lambda n: "Item_" + n
    V_["sous_m"] = etoffe("sous_m", *jambes(-1, .42, .16), ecart=.045, lisse=5, but=420, ourlet=.05)
    a = etoffe("s", *jambes(-1, .30, .16), ecart=.045, lisse=5, but=380, ourlet=.05); B, F = haut_corps(.0, .0, j["Spine2"][1] - .35); p = q(B); B, F = couper(B, F, (j["LeftArm"][1] - .28) - p[:, 1]); b = etoffe("s", B, F, ecart=.055, lisse=7, but=300, ourlet=.05); V_["sous_f"] = joindre("sous_f", a, b)
    V_[V("Vet_Braies")] = etoffe("braies", *jambes(-1, 1.9), ecart=lambda p: .085 + .05 * np.clip(jambe_de(p) - .1, 0, .9), lisse=5, but=760)
    V_[V("Vet_TuniqueToile")] = tunique("t", 1.75, .82, .22)
    V_[V("Vet_TuniqueVeilleur")] = tunique("t", 1.96, 1.18, .02, ec=.12, evm=.25, plis=.07)
    V_[V("Arm_Gambison")] = tunique("t", 1.93, .74, -.02, ec=.19, plis=.0, mat=7, ourlet=.10)
    V_[V("Vet_Robe")] = tunique("t", 1.92, 1.94, .30, evm=.55, plis=.10, but=1800)
    pp = tunique("t", 1.95, .34, -.06, ec=.12, plis=.0, but=1250); y0, y1 = j["Hips"][1] + .75, cou[1] - .18
    bts = [boule(np.array([0, y, 0]), .045, 1.0, 0, (3, 6)) for y in np.linspace(y0, y1, 8)]; v = TI[(PM[TI][:, 2] > 0) & (np.abs(PM[TI][:, 0]) < .3)]
    for b_ in bts: y = b_[0][:, 1].mean(); k = v[np.argsort(np.abs(PM[v][:, 1] - y))[:5]]; b_[0][:, 2] += PM[k][:, 2].max() + .13
    qs = np.vstack([b_[0] for b_ in bts]); F = np.vstack([b_[1] + 24 * k for k, b_ in enumerate(bts)]); B, rest = suivre(qs, v, 3); bo = Piece("b", B, F, rest, role=3, mat=5); bo.lods = [bo.F, bo.F[:0]]; V_[V("Vet_Pourpoint")] = joindre("p", pp, bo)
    t = tunique("t", 1.45, .82, .20); ys, yb = j["Spine2"][1] + .75, j["LeftLeg"][1] + .45
    tab = panneau("a", -.62, .62, yb, hanche + .62, 10, 8, True, .34, lambda x, v_: (x * (1.28 - .22 * v_), yb + (hanche + .62 - yb) * v_), role=2); bav = panneau("a", -.5, .5, hanche + .5, ys, 6, 6, True, .20, lambda x, v_: (x * (1.0 - .20 * v_), hanche + .5 + (ys - hanche - .5) * v_), role=2)
    V_[V("Vet_Tablier")] = joindre("tb", t, tab, bav)
    mai = etoffe("m", *haut_corps(1.55, .05), ecart=.10, lisse=6, role=4, role_ourlet=4, mat=8, but=420); t = joindre("t", tunique("t", .10, .95, .16, ec=.23, plis=.05, but=1100), mai)
    c_ = np.array([0, j["Spine2"][1] + .35]); bl = panneau("a", 0, 0, 0, 0, 6, 6, True, .31, lambda x, v_: (x * .34 * (1 - abs(v_ * 2 - 1)) + 1e-3, c_[1] + (v_ - .5) * .95), role=3); V_[V("Arm_Tabard")] = joindre("tbd", t, bl)
    fe = fenetre(.60, -.06, .84); pe = pelerine(j["LeftArm"][1] - .55, .22); epais = lambda a, b: (lambda p: a + (b - a) * np.clip((MENT + .15 - p[:, 1]) / .7, 0, 1)); ch = tete_et_epaules(lambda p: np.minimum(fe(p), pe(p)), epais(.15, .34))
    o = np.array([0, MENT + .82 * HT, arriere + .05]); cr = [o + np.array([0, .18 - 1.7 * t ** 1.5, -.10 - .62 * np.sin(t * 2.0)]) for t in np.linspace(0, 1, 8)]; qs, F, n_ = [], [], 7
    for k, c in enumerate(cr):
        r_ = .34 * (1 - k / 7) ** .8 + .035; d = cr[min(k + 1, 7)] - cr[max(k - 1, 0)]; d /= np.linalg.norm(d); u = np.array([1.0, 0, 0]); w = np.cross(d, u); 
        for a_ in range(n_): x = 2 * np.pi * a_ / n_; qs.append(c + r_ * (np.cos(x) * u + np.sin(x) * w))
        if k:
            for a_ in range(n_): a2 = (a_ + 1) % n_; x, y, z, w_ = (k - 1) * n_ + a_, (k - 1) * n_ + a2, k * n_ + a2, k * n_ + a_; F += [[x, y, z], [x, z, w_]]
    B, rest = suivre(np.array(qs), TETE_V, 4); co = Piece("c", B, np.array(F), rest, os=np.eye(len(NOMS))[[HEAD] * len(qs)], ton=np.linspace(.95, .85, len(qs))); co.lods = [co.F, co.F]; V_[V("Vet_Chaperon")] = joindre("ch", ch, co)
    COIF = [(0, .80), (30, .80), (50, .70), (68, .50), (80, .22), (100, .20), (130, .12), (180, .04)]; V_[V("Vet_Coiffe")] = tete_et_epaules(lambda p: np.where(m_haute(p), haut(p) - ligne(azimut(p), COIF), -1), .085, 22, "coiffe", 340)
    br = [np.array([sg * tempe * (1.03 - .6 * t ** 2), MENT + HT * (.24 - .30 * t), cz + .22 + .55 * t]) for sg in (1, -1) for t in np.linspace(0, 1, 6)]; ms = []
    for k in (0, 6): a_ = np.array([surface(p, .02)[0] for p in br[k:k + 6]]); ms.append(meche(a_, np.array([surface(p, 5)[1] for p in br[k:k + 6]]), .045, .02, .9, 1.0, 0, 0, lambda t: 1.0))
    qs = np.vstack([m[0] for m in ms]); B, rest = suivre(qs, TETE_V, 4); li = Piece("l", B, np.vstack([m[1] + 18 * k for k, m in enumerate(ms)]), rest, os=np.eye(len(NOMS))[[HEAD] * len(qs)], ton=.88); li.lods = [li.F, li.F[:0]]; V_[V("Vet_Coiffe")] = joindre("co", V_[V("Vet_Coiffe")], li)
    pe2 = pelerine(j["LeftArm"][1] - .30, .10); fe2 = fenetre(.64, -.10, .86); V_[V("Vet_Capuche")] = tete_et_epaules(lambda p: np.minimum(fe2(p), pe2(p)), epais(.18, .34), 30)
    pe3 = pelerine(j["Spine2"][1] - .50, .62); fe3 = fenetre(.58, -.12, .80)
    def pro(p, p0, s): d = np.clip((haut(p0) - .25) / .5, 0, 1) * np.clip((p0[:, 2] - cz) / .7, 0, 1); return p + np.outer(d, [0, .06, .22])           # le bord avance au-dessus des yeux
    V_[V("Vet_CapucheVeilleur")] = tete_et_epaules(lambda p: np.minimum(fe3(p), pe3(p)), epais(.22, .36), 34, but=700, evase=pro, role_ourlet=1)
    V_[V("Vet_Sabots")] = semelle("s", 1.90, .13, bout=.22, mat=6); V_[V("Vet_Bottes")] = semelle("b", 1.32, .155)
    V_[V("Out_Ceinture")] = cercle("ce", .50, .19, .30, boucle=True); return V_
def m_haute(p): return p[:, 1] > MENT - .25
