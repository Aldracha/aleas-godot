"""Vêtements : coupés dans les patrons (collant, jupe), lissés, écartés du corps, avec leurs ourlets."""
from pieces import *
TI = np.unique(tri(G["helper-tights"])); SK_ = np.unique(tri(G["helper-skirt"]))
def patron(g):
    f = tri(G[g]); v = np.unique(f); inv = np.zeros(NV, int); inv[v] = np.arange(len(v)); return unites(v), inv[f]
def q(B): return B @ PM
def le_long(p, a, b, c):
    """Position le long d'un membre : 0 au départ, 1 à l'articulation, 2 au bout."""
    r = np.zeros(len(p)); d1, d2 = b - a, c - b; t1 = (p - a) @ d1 / (d1 @ d1); t2 = (p - b) @ d2 / (d2 @ d2); return np.where(t1 < 1, t1, 1 + np.maximum(t2, 0))
def bras_de(p):
    r = np.full(len(p), -1.0)
    for L in ("Left", "Right"):
        a, b, c = j[L + "Arm"], j[L + "ForeArm"], j[L + "Hand"]; sg = np.sign(a[0]); t = le_long(p, a, b, c); d = np.linalg.norm(p - (a + np.outer(np.clip(t, 0, 1), b - a) + np.outer(np.clip(t - 1, 0, 1.3), c - b)), axis=1)
        m = (p[:, 0] * sg > abs(a[0]) - .1) & (d < 1.1); r = np.where(m, np.maximum(r, t), r)
    return r
def jambe_de(p):
    r = np.full(len(p), -1.0)
    for L in ("Left", "Right"):
        a, b, c = j[L + "UpLeg"], j[L + "Leg"], j[L + "Foot"]; sg = np.sign(a[0]); t = le_long(p, a, b, c); r = np.where((p[:, 0] * sg >= 0) & (p[:, 1] < a[1] + .2), t, r)
    return r
def couper(B, F, champ, garde=lambda c: c >= 0):
    """Garde ce qui est au-dessus de 0 ; coupe net les triangles traversés (points neufs = mélange de deux points)."""
    champ = np.asarray(champ, float); F2, neufs, cache = [], [], {}; n = B.shape[0]
    def pt(a, b):
        k = (min(a, b), max(a, b))
        if k not in cache:
            t = champ[k[0]] / (champ[k[0]] - champ[k[1]]); cache[k] = n + len(neufs); neufs.append((k[0], k[1], t))
        return cache[k]
    for f in F:
        d = [i for i in f if champ[i] >= 0]
        if len(d) == 3: F2.append(list(f))
        elif len(d) == 2:
            k = [x for x in range(3) if champ[f[x]] < 0][0]; o, a, b = f[k], f[(k + 1) % 3], f[(k + 2) % 3]; pa, pb = pt(o, a), pt(o, b); F2 += [[pa, a, b], [pa, b, pb]]
        elif len(d) == 1:
            k = [x for x in range(3) if champ[f[x]] >= 0][0]; o, a, b = f[k], f[(k + 1) % 3], f[(k + 2) % 3]; F2.append([o, pt(o, a), pt(o, b)])
    if neufs:
        a, b, t = map(np.array, zip(*neufs)); M = sp.csr_matrix((np.r_[1 - t, t], (np.r_[np.arange(len(a)), np.arange(len(a))], np.r_[a, b])), (len(a), n)); B = sp.vstack([B, M @ B]).tocsr()
    F2 = np.array(F2); u, inv = np.unique(F2, return_inverse=True); return B[u], inv.reshape(-1, 3)
def bords(F):
    e = {}
    for f in F:
        for k in range(3): e[(f[k], f[(k + 1) % 3])] = 1
    suite = {a: b for (a, b) in e if (b, a) not in e}; r = []
    while suite:
        a, b = suite.popitem(); l = [a, b]
        while l[-1] in suite: l.append(suite.pop(l[-1]))
        if l[-1] == l[0]: l.pop()
        r.append(l)
    return r
def lisseur(F, n):
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); A = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); A.data[:] = 1
    return sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
def etoffe(nom, B, F, ecart=.09, lisse=4, role=0, ourlet=.07, role_ourlet=1, sauf=None, evase=None, plis=0.0, but=900, mat=1, ton=1.0, repli=True):
    """Une pièce de tissu : écartée du corps, lissée, avec un ourlet roulé à chaque bord libre."""
    n = B.shape[0]; A = lisseur(F, n); rest = {}; bs = [b for b in bords(F) if len(b) > 4]; fixe = np.zeros(n, bool)
    for b in bs: fixe[b] = True
    ec = ecart(q(B)) if callable(ecart) else np.full(n, float(ecart))
    for s in S:
        p0 = B @ P0[s]; p = p0.copy(); Nn = normales(p0, F)
        for _ in range(lisse):
            p = np.where(fixe[:, None], p * .8 + (A @ p) * .2, p * .45 + (A @ p) * .55)
        d = ((p - p0) * Nn).sum(1); p = p + Nn * np.maximum(ec - d, 0)[:, None] * 1.0        # jamais sous la peau
        if evase is not None: p = evase(p, p0, s)
        if plis:
            y = p[:, 1]; an = np.arctan2(p[:, 0], p[:, 2] - .3); bas = np.clip((q(B)[:, 1].max() - q(B)[:, 1]) / 4.0, 0, 1); p = p + np.c_[np.sin(an), 0 * an, np.cos(an)] * (plis * bas * np.sin(an * 9 + 1.0))[:, None]
        rest[s] = p
    pc = Piece(nom, B, F, rest, role=role, mat=mat); pc.B = sp.csr_matrix(B)
    AOt = visibilite(pc.moy(), F, 48, 400, .05)[0]; pc.ton = ton * (.72 + .30 * np.clip(AOt * 1.15, 0, 1))
    # ourlets : une bande qui déborde un peu, puis rentre
    ps = [pc]
    if ourlet:
        for b in bs:
            if sauf is not None and sauf(q(B)[b].mean(0)): continue
            m = len(b); Bn = sp.vstack([B[b]] * 3).tocsr(); r = {}
            for s in S:
                P_ = rest[s]; Nn = normales(P_, F)[b]; pb = P_[b]; dedans = (A @ P_)[b] - pb; dedans -= Nn * (dedans * Nn).sum(1)[:, None]; dedans /= np.maximum(np.linalg.norm(dedans, axis=1), 1e-6)[:, None]
                r[s] = np.vstack([pb + Nn * .022 + dedans * ourlet, pb + Nn * .034 - dedans * ourlet * .25, pb - Nn * .05 + dedans * ourlet * .3])
            Fo = []
            for k in range(m):
                k2 = (k + 1) % m
                for h in (0, 1): x, y, z, w = h * m + k, h * m + k2, (h + 1) * m + k2, (h + 1) * m + k; Fo += [[x, y, z], [x, z, w]]
            o = Piece(nom, Bn, np.array(Fo), r, role=role_ourlet, mat=mat, ton=np.r_[np.full(m, .98), np.full(m, .9), np.full(m, .5)]); ps.append(o)
    r = joindre(nom, *ps) if len(ps) > 1 else pc
    r.couvre = B; return r.alleger(but, None, (.42, .15), .01)
def cercle(nom, hauteur, h=.16, ecart=.12, role=2, mat=2, seg=20, boucle=False, but=None):
    """Une ceinture à la hauteur `hauteur` (fraction entre hanches 0 et taille 1)."""
    y = j["Hips"][1] + hauteur; B, F = patron("helper-tights"); p = q(B); m = bras_de(p) < .15
    pts = p[m & (np.abs(p[:, 1] - y) < .5)]; idx = TI[m & (np.abs(p[:, 1] - y) < .6)]; qs, Fs = [], []
    c = np.array([0, y, (pts[:, 2].max() + pts[:, 2].min()) / 2])
    for (dy, ex) in ((-h / 2, -.03), (-h / 2, .025), (h / 2, .025), (h / 2, -.03)):
        for k in range(seg):
            a = 2 * np.pi * k / seg; d = np.array([np.sin(a), 0, np.cos(a)]); r = max((pts - c) @ d); qs.append(c + d * (r + ecart + ex) + [0, dy, 0])
    for a in range(3):
        for k in range(seg): k2 = (k + 1) % seg; x, y_, z, w = a * seg + k, a * seg + k2, (a + 1) * seg + k2, (a + 1) * seg + k; Fs += [[x, y_, z], [x, z, w]]
    qs = np.array(qs); role_ = np.full(len(qs), role); mat_ = np.full(len(qs), mat); ton = np.tile([.6, .95, 1.0, .7], (seg, 1)).T.ravel()
    if boucle:
        n0 = len(qs); z = qs[seg][2]; e = []
        for (l, H, pr) in ((.15, .13, .05),):
            for (x, yy, zz) in ((-l, -H, 0), (l, -H, 0), (l, H, 0), (-l, H, 0), (-l, -H, pr), (l, -H, pr), (l, H, pr), (-l, H, pr)): e.append([x, qs[:, 1].mean() + yy, z + zz])
        Fs += [[n0 + a for a in t] for t in ((4, 5, 6), (4, 6, 7), (0, 1, 5), (0, 5, 4), (1, 2, 6), (1, 6, 5), (2, 3, 7), (2, 7, 6), (3, 0, 4), (3, 4, 7))]; qs = np.vstack([qs, e]); role_ = np.r_[role_, np.full(8, 3)]; mat_ = np.r_[mat_, np.full(8, 5)]; ton = np.r_[ton, np.ones(8)]
    B, rest = suivre(qs, idx, 4); p = Piece(nom, B, np.array(Fs), rest, role=role_, mat=mat_, ton=ton); p.lods = [p.F, p.F]; return p
T_, TF = patron("helper-tights"); J_, JF = patron("helper-skirt"); hanche = j["Hips"][1]; cou = j["Neck"]
def haut_corps(manche, col=.0, bas=None, large=None):
    """Le buste du collant, manches jusqu'à `manche` (1 coude, 2 poignet), encolure ouverte de `col`."""
    B, F = T_, TF; bas = hanche - .35 if bas is None else bas
    p = q(B); B, F = couper(B, F, np.where(bras_de(p) > .3, 9.0, p[:, 1] - bas)); p = q(B)
    B, F = couper(B, F, np.where(bras_de(p) > -.5, manche - bras_de(p), 9.0)); p = q(B)
    enc = cou[1] + .12 - col - p[:, 1] + .30 * np.clip(-(p[:, 2] - cou[2]), -1.2, 1) * (1 if col else .5)
    return couper(B, F, np.where(bras_de(p) > .1, 9.0, enc))
def jupe(long_, haut=None):
    """La jupe du patron, coupée à `long_` (1 genou, 2 cheville)."""
    g = j["LeftLeg"][1]; c = j["LeftFoot"][1]; y = hanche + .4 - long_ * (hanche + .4 - g) if long_ <= 1 else g - (long_ - 1) * (g - c); return couper(J_, JF, q(J_)[:, 1] - y)
def jambes(debut, fin, haut=None):
    B, F = T_, TF; p = q(B); B, F = couper(B, F, np.where(bras_de(p) > .0, -9.0, (hanche + (haut or .55)) - p[:, 1])); p = q(B); B, F = couper(B, F, np.where(jambe_de(p) > -.5, fin - jambe_de(p), 9.0)); p = q(B)
    return couper(B, F, np.where(jambe_de(p) > -.5, jambe_de(p) - debut, 9.0 if debut < 0 else -9.0)) if debut >= 0 else (B, F)
def elargir_manches(k, depuis=1.0):
    def f(p, p0, s):
        t = bras_de(p0 + (0)); P = P0[s]; r = p.copy()
        for L in ("Left", "Right"):
            c, d = joint(P, OS[L + "ForeArm"] + "____head"), joint(P, OS[L + "Hand"] + "____head"); u = (d - c) / np.linalg.norm(d - c); m = (t > depuis) & (np.sign(p[:, 0]) == np.sign(c[0])); a = c + np.outer((p - c) @ u, u); w = np.clip((t - depuis) / (2 - depuis), 0, 1.1)[:, None] * k
            r = np.where(m[:, None], a + (p - a) * (1 + w), r)
        return r
    return f
def draper(ec):
    """La jupe tombe autour des hanches et des cuisses, sans jamais les toucher."""
    def f(p, p0, s):
        v = TI[(bras_de(PM[TI]) < .1) & (PM[TI][:, 1] < hanche + 1.2)]; g = P0[s][v]; r = p.copy()
        for i in range(len(p)):
            m = np.abs(g[:, 1] - p[i, 1]) < .35
            if not m.any(): continue
            h = g[m]; c = np.array([0, 0, (h[:, 2].max() + h[:, 2].min()) / 2]); d = p[i] - c; d[1] = 0; d /= max(np.linalg.norm(d), 1e-6); manque = ((h - c) @ d).max() + ec - (p[i] - c) @ d
            if manque > 0: r[i] += d * manque
        return r
    return f
def tunique(nom, manche, long_, col, ec=.10, evm=0.0, plis=.05, r0=0, r1=1, but=1500, mat=1, cordon=True, ourlet=.08):
    h = etoffe(nom, *haut_corps(manche, col), ecart=ec, lisse=7, role=r0, role_ourlet=r1, evase=elargir_manches(evm) if evm else None, sauf=lambda c: c[1] < hanche + .1 and abs(c[0]) < .6, but=int(but * .62), mat=mat, ourlet=ourlet)
    b = etoffe(nom, *jupe(long_), ecart=ec * 1.0, lisse=3, role=r0, role_ourlet=r1, plis=plis, evase=draper(ec + .10), sauf=lambda c: c[1] > hanche, but=int(but * .38), mat=mat, ourlet=ourlet)
    l = [h, b] + ([cercle(nom, .52, .075, ec + .15, role=2, mat=2)] if cordon else []); r = joindre(nom, *l); r.couvre = sp.vstack([h.couvre]); return r
def semelle(nom, haut_, ec, role=0, mat=2, bout=0.0, but=420):
    B, F = jambes(haut_, 9.0); 
    def f(p, p0, s):
        r = p.copy(); y0 = P0[s][:13380, 1].min(); z = P0[s][np.unique(FB)][:, 2]
        for sg in (1, -1):
            m = np.sign(p[:, 0]) == sg; pied = m & (p[:, 1] < y0 + 1.0); av = np.clip((p[:, 2] - (p[pied][:, 2].max() - .9)) / .9, 0, 1)
            r[:, 1] = np.where(pied, np.maximum(r[:, 1], y0 - .02) + bout * av ** 3 * np.clip(1, 0, 1), r[:, 1])
        return r
    pc = etoffe(nom, B, F, ecart=ec, lisse=6, role=role, role_ourlet=1, evase=f, but=but, mat=mat, ourlet=.09 if haut_ < 1.85 else .05); p = pc.moy(); sol = p[:, 1].min(); pc.role = np.where((p[:, 1] < sol + .13) & (pc.role == 0), 2, pc.role); return pc
