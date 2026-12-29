"""Coiffures et barbes : une calotte, et des mèches qui poussent sur la tête et tombent sur les épaules."""
from habits import *
rnd = np.random.default_rng(7)
PV = np.unique(FB); PV = PV[~np.isin(PV, np.where(zone("ears/ear-scale-incr", True) > .3)[0])]; NP = normales(PM, FB)[PV]; AR = cKDTree(PM[PV])
TETE_V = PV[m_tete[PV] > .5]; HEAD = NOMS.index("Head"); SP2 = NOMS.index("Spine2"); NK = NOMS.index("Neck")
def surface(p, e=.0):
    """Ramène un point hors de la peau, à `e` au moins."""
    d, k = AR.query(p, 3); w = 1 / np.maximum(d, 1e-3) ** 2; w /= w.sum(); n = NP[k].T @ w; n /= np.linalg.norm(n); c = PM[PV[k]].T @ w; h = (p - c) @ n
    return (p + n * (e - h), n) if h < e else (p, n)
def tangent(d, n): d = d - n * (d @ n); return d / max(np.linalg.norm(d), 1e-6)
def front(x, y, champ=None):
    """Le point du visage à la hauteur y, vu de face."""
    v = TETE_V[PM[TETE_V][:, 2] > cz + .3]; d, k = cKDTree(PM[v][:, :2]).query([x, y], 4); w = 1 / np.maximum(d, 1e-3) ** 2; w /= w.sum(); return np.array([x, y, PM[v[k]][:, 2] @ w])
def adoucir(pts, ns, tours=2):
    for _ in range(tours): pts[1:-1] = pts[1:-1] * .4 + (pts[:-2] + pts[2:]) * .3; ns[1:-1] = ns[1:-1] * .3 + (ns[:-2] + ns[2:]) * .35
    return pts, ns / np.maximum(np.linalg.norm(ns, axis=1), 1e-6)[:, None]
def pousser(p0, champ, L, n=6, e0=.03, e1=.07, poids=0.0):
    p, nn = surface(np.array(p0, float), e0); pts, ns = [p], [nn]; d0 = None
    for k in range(1, n + 1):
        t = k / n; d = champ(p, t, nn); d = d / max(np.linalg.norm(d), 1e-6); d = d if d0 is None else d * .7 + d0 * .3; d0 = d
        p = p + d * L / n; p, nn = surface(p, max(e0 + (e1 - e0) * min(1, t * 1.5), .30 if p[1] < MENT - .45 else 0)); pts.append(p); ns.append(nn)
    pts, ns = np.array(pts), np.array(ns); bas = np.clip((MENT + .42 * HT - pts[:, 1]) / .5, 0, 1)[:, None]; ext = pts - [0, 0, cz - .2]; ext[:, 1] = 0; ext /= np.maximum(np.linalg.norm(ext, axis=1), 1e-6)[:, None]; ns = ns * (1 - bas) + ext * bas
    return adoucir(pts, ns)
def meche(pts, ns, larg, ep, ton=1.0, pointe=.12, niv=0, tore=0.0, profil=None):
    """Une mèche : section en losange aplati, qui s'affine vers le bout."""
    n = len(pts); q_, F, t_ = [], [], []
    for k in range(n):
        t = k / (n - 1); a = pts[min(k + 1, n - 1)] - pts[max(k - 1, 0)]; a /= max(np.linalg.norm(a), 1e-6); no = tangent(ns[k], a); c = np.cross(a, no)
        if tore: an = tore * t; no, c = no * np.cos(an) + c * np.sin(an), c * np.cos(an) - no * np.sin(an)
        w = (profil(t) if profil else (np.sin(np.pi * min(.5, .22 + t * 1.1)) * (1 - max(0, (t - .45) / .55) ** 1.6 * (1 - pointe)))); 
        for (x, y) in ((-1, -.25), (0, 1), (1, -.25)): q_.append(pts[k] + c * x * larg * w + no * y * ep * w)
        t_ += [ton * .84, ton * (1.08 + .10 * np.sin(np.pi * t)), ton * .84]
        if k:
            a_ = (k - 1) * 3
            for i in range(2): F += [[a_ + i, a_ + i + 4, a_ + i + 1], [a_ + i, a_ + i + 3, a_ + i + 4]]
    return np.array(q_), np.array(F), np.array(t_), np.full(len(F), niv)
def boule(c, r, ton, niv=0, n=(5, 7), ax=(1, 1, 1)):
    q_, F = [], []
    for a in range(n[0] + 1):
        th = np.pi * a / n[0]
        for b in range(n[1]): ph = 2 * np.pi * b / n[1] + a * .4; q_.append(np.array(c) + np.array(r) * [np.sin(th) * np.cos(ph) * ax[0], np.cos(th) * ax[1], np.sin(th) * np.sin(ph) * ax[2]])
    for a in range(n[0]):
        for b in range(n[1]): b2 = (b + 1) % n[1]; x, y, z, w = a * n[1] + b, a * n[1] + b2, (a + 1) * n[1] + b2, (a + 1) * n[1] + b; F += [[x, y, z], [x, z, w]]
    q_ = np.array(q_); return q_, np.array(F), ton * (.8 + .25 * (q_[:, 1] - q_[:, 1].min()) / max(np.ptp(q_[:, 1]), 1e-6)), np.full(len(F), niv)
def demi(b, c):
    """Ne garde d'une boule que le côté qui se voit."""
    q_, F, t, n = b; o = np.array(c); d = surface(o, 9.0)[1]; k = ((q_[F].mean(1) - o) @ d) > -.03; return q_, F[k], t, n[k]
def niveau(p):
    """À quel stade de calvitie cette racine tombe : 1 le front et le sommet, 3 tout le dessus ; 0 jamais."""
    p = np.atleast_2d(p); h, a = haut(p), azimut(p); r = np.zeros(len(p), int); r[(h > .70)] = 3; r[(h > .80)] = 2; r[(h > .80) & (a < 60)] = 1; r[(h > .93)] = 1; return r
def assembler(nom, morceaux, calotte=None, mat=3, lods=True):
    qs = np.vstack([m[0] for m in morceaux]) if morceaux else np.zeros((0, 3)); d = np.cumsum([0] + [len(m[0]) for m in morceaux]); ps = []
    if morceaux:
        F = np.vstack([m[1] + d[k] for k, m in enumerate(morceaux)]); s = np.clip((MENT + .1 - qs[:, 1]) / 1.6, 0, 1); s = s * s * (3 - 2 * s); os = np.zeros((len(qs), len(NOMS))); os[:, HEAD] = 1 - s; os[:, SP2] = s * .75; os[:, NK] = s * .25
        haute = qs[:, 1] > MENT - .2; B1, r1 = suivre(qs, TETE_V, 4); B2, r2 = suivre(qs, PV, 4); B = sp.vstack([B1[i] if haute[i] else B2[i] for i in range(len(qs))]).tocsr(); rest = {x: np.where(haute[:, None], r1[x], r2[x]) for x in S}
        p = Piece(nom, B, F, rest, mat=mat, ton=np.concatenate([m[2] for m in morceaux]), os=os); p.niv = np.concatenate([m[3] for m in morceaux]); ps.append(p)
    if calotte is not None: ps.append(calotte)
    r = joindre(nom, *ps) if len(ps) > 1 else ps[0]
    r.poil = True; return r.alleger(2600 if nom == 'cheveux_8' else 1900, None, (.45, .16)) if nom != 'cheveux_frange' else r.alleger(400, None, (.5, .2))
APL = T("ears/ear-wing-decr", True) * .8 + T("ears/ear-scale-decr", True) * .6
def calotte(champ, ec=.06, lisse=6, ton=.74, but=360, poil=True, plat=False):
    m = m_tete[FB].min(1) > .3; f = FB[m]; v = np.unique(f); inv = np.zeros(NV, int); inv[v] = np.arange(len(v)); B, F = couper(unites(v), inv[f], champ(PM[v]))
    n = B.shape[0]; A = lisseur(F, n); rest = {}; e = ec(B @ PM) if callable(ec) else ec; bd = np.zeros(n, bool)
    for b in bords(F): bd[b] = True
    for s in S:
        p0 = B @ (P0[s] + (APL if plat else 0)); p = p0.copy(); Nn = normales(p0, F)
        for _ in range(lisse): p = np.where(bd[:, None], p, p * .5 + (A @ p) * .5)
        d = ((p - p0) * Nn).sum(1); p = p + Nn * np.maximum(np.where(bd, .012, e) - d, 0)[:, None]; rest[s] = p
    c = Piece("cal", B, F, rest, mat=3, ton=ton, os=np.eye(len(NOMS))[[HEAD] * n]); mo = c.moy(); c.ton = ton * (.8 + .3 * np.clip(haut(mo), 0, 1)); c.ton[bd] *= .9
    c = c.alleger(but, None, (.5, .25)); c.niv = niveau(c.moy()[c.F].mean(1)); return c
def racines(champ, ecart, alea=0):
    r = np.random.default_rng(alea); c = TETE_V[champ(PM[TETE_V]) > 0]; c = c[r.permutation(len(c))]; g = []
    for i in c:
        if all(np.linalg.norm(PM[i] - PM[k]) > ecart for k in g): g.append(i)
    return PM[np.array(g)]
BAS = np.array([0, -1.0, 0]); epi = np.array([0, MENT + HT * .985, cz - .55])           # l'épi, au sommet arrière
def peigne(p): d = p - epi; return d / max(np.linalg.norm(d), 1e-6)
def courts(nom, L=.62, ec=.085, folie=.18, larg=.17, ep=.085, esp=.27, alea=1, haut_=0.0):
    r = np.random.default_rng(alea); ms = []
    for p in racines(lambda q_: crane(q_) - .015, esp, alea):
        al = r.normal(0, folie, 3); av = np.clip((p[2] - cz) / .9, 0, 1); l = L * (1.15 if p[1] > MENT + .8 * HT else .72) * r.uniform(.8, 1.15); bord = crane(p[None])[0]
        l = min(l, .22 + bord * 3.2) if azimut(p[None])[0] > 45 else l * (.62 if bord < .06 else 1)
        c = lambda q_, t, n: tangent(peigne(q_) + al + np.array([.22 * np.sign(p[0] + .2), 0, .35 * av]) + BAS * .45 * t, n) + n * (haut_ + .12 * av * (1 - t))
        a, b = pousser(p, c, l, 4, .05, .10); ms.append(meche(a, b, larg * r.uniform(.8, 1.15), ep, r.uniform(.88, 1.1), .25, int(niveau(p)[0])))
    return assembler(nom, ms, calotte(crane, ec))
def cheveux_longs(nom, L, raie=.18, larg=.21, ep=.10, esp=.36, alea=2, onde=.05, franc=None, epaule=.10, bout=.35, but_bas=None):
    """Raie sur le côté ; les mèches descendent, contournent le visage et tombent."""
    r = np.random.default_rng(alea); ms = []
    for p in racines(lambda q_: crane(q_) - .02, esp, alea):
        sg = np.sign(p[0] - raie * (1 if p[2] > cz - .4 else 0)) or 1; az = azimut(p[None])[0]; ph = r.uniform(0, 6)
        def c(q_, t, n):
            sur = np.clip((haut(q_[None])[0] - .52) / .3, 0, 1); cote = np.array([sg * 1.0, -.25, -.55 if az < 80 else -.9 * np.clip((az - 80) / 60, 0, 1)])
            d = tangent(cote, n) * sur + BAS * (1.25 - sur); face = q_[2] > cz + .55 and haut(q_[None])[0] < .78
            if face: d += np.array([sg * .5, 0, -.5])
            if haut(q_[None])[0] < .50: d = BAS + (np.array([sg * .22, 0, -.12]) if q_[2] > cz - .2 and haut(q_[None])[0] > .0 else 0)
            return d + np.array([np.sin(t * 9 + ph), 0, np.cos(t * 9 + ph)]) * onde
        h = p[1] - (MENT + (but_bas if but_bas is not None else 0)); l = (h + .55 if but_bas is not None else L * r.uniform(.9, 1.08) + (p[1] - (MENT + .55 * HT)) * .8)
        a, b = pousser(p, c, max(l, .5), 9 if L > 2 else 7, .05, epaule); 
        ms.append(meche(a, b, larg * r.uniform(.85, 1.2), ep, r.uniform(.88, 1.1), bout, int(niveau(p)[0])))
    return assembler(nom, ms, calotte(crane, .08))
def tires(nom, but, L=None, esp=.30, alea=4, larg=.17):
    """Cheveux tirés vers un ou deux points d'attache (queue, tresses, chignon)."""
    r = np.random.default_rng(alea); ms = []
    for p in racines(lambda q_: crane(q_) - .005, esp, alea):
        b_ = but[0] if len(but) == 1 else but[0 if p[0] > 0 else 1]; l = np.linalg.norm(p - b_)
        if l < .25: continue
        a, b = pousser(p, lambda q_, t, n: tangent(b_ - q_, n) + (b_ - q_) * t, l * 1.12, 6, .035, .09); ms.append(meche(a, b, larg, .06, r.uniform(.9, 1.08), .55, int(niveau(p)[0])))
    return ms
def tresse(p0, chemin, n, r0, ton=1.0):
    ms = []; q0 = np.array(p0, float)
    for k in range(n):
        t = k / n; c = chemin(t); r_ = r0 * (1 - .42 * t); d = chemin(min(t + .05, 1)) - c; d /= np.linalg.norm(d); cot = np.cross(d, [0, 0, 1.0]); sg = 1 if k % 2 else -1; o = surface(c, r_ * .8)[0] + cot * sg * r_ * .42
        ms.append(boule(o, r_, ton * (1.04 if k % 2 else .9), 0, (4, 6), (1.0, 1.25, .9)))
    c = surface(chemin(1.0), r0 * .5)[0]; ms.append(boule(c, r0 * .5, .55, 0, (3, 6), (1, .6, 1))); a = np.array([c, c + [0, -.12, 0], c + [0, -.3, 0], c + [0, -.42, 0]]); ms.append(meche(a, np.tile([0, 0, 1.0], (4, 1)), r0 * .75, r0 * .6, ton, .15)); return ms
def coiffures():
    R = {}
    R[1] = courts("cheveux_1"); R[2] = courts("cheveux_2", .78, .10, .55, .20, .12, .30, 3, .42)
    R[3] = cheveux_longs("cheveux_3", 1.15, alea=2, bout=.4, larg=.25); R[4] = cheveux_longs("cheveux_4", 2.6, alea=5, onde=.08, larg=.30, esp=.33); R[12] = cheveux_longs("cheveux_12", 4.6, alea=6, larg=.33, esp=.33, onde=.10, bout=.3, raie=0.0)
    R[7] = cheveux_longs("cheveux_7", 1.0, raie=.0, larg=.24, onde=.0, alea=8, bout=.95, but_bas=-.05, esp=.33)
    at = np.array([0, MENT + .66 * HT, arriere - .16]); ms = tires("q", [at]); r = np.random.default_rng(3)
    for k in range(7):
        an = k * 2 * np.pi / 7; o = at + np.array([np.cos(an) * .10, np.sin(an) * .10, -.02]); a, b = pousser(o, lambda q_, t, n: np.array([np.cos(an) * .28, np.sin(an) * .15 - .15 - 1.6 * t, -.9 * (1 - t) ** 2]), 2.2 * r.uniform(.9, 1.1), 8, .02, .10); ms.append(meche(a, np.tile([np.cos(an), .1, np.sin(an) - .6], (len(a), 1)), .17, .14, r.uniform(.9, 1.1), .15))
    ms.append(boule(at + [0, 0, -.02], .15, .5, 0, (3, 8), (1, 1, .55))); R[5] = assembler("cheveux_5", ms, calotte(crane, .05))
    ats = [np.array([sg * (tempe * .80), MENT + .30 * HT, cz - .62]) for sg in (1, -1)]; ms = tires("t", ats)
    for sg, a0 in zip((1, -1), ats):
        fin = np.array([sg * .72, j["Spine2"][1] + .25, j["Spine2"][2] + 1.35]); mil = np.array([sg * .95, cou[1] - .05, cz - .1]); ms += tresse(a0, lambda t, a0=a0, mil=mil, fin=fin: a0 * (1 - t) ** 2 + 2 * mil * t * (1 - t) + fin * t * t, 16, .165)
    R[6] = assembler("cheveux_6", ms, calotte(crane, .05))
    r = np.random.default_rng(5); ms = [demi(boule(o, r.uniform(.16, .22), r.uniform(.84, 1.1), int(niveau(p)[0]), (5, 8)), o) for p in racines(lambda q_: np.where(haut(q_) > .42, crane(q_) - .02, np.where(azimut(q_) > 95, crane(q_) - .02, -1)), .235, 5) for o in [surface(p, .10)[0] + r.normal(0, .02, 3)]]; R[8] = assembler("cheveux_8", ms, calotte(crane, .10))
    R[10] = courts("cheveux_10", .5, .07, .12, .15, .07, .24, 9); k = haut(R[10].moy()[R[10].F].mean(1)) < .80; R[10].F, R[10].niv = R[10].F[k], R[10].niv[k]; R[10].garder()
    at = np.array([0, MENT + .74 * HT, arriere - .10]); ms = tires("c", [at], alea=11); c = at + [0, .06, -.20]; ms.append(boule(c, .33, .95, 0, (6, 10), (1, .92, .8)))
    for k in range(5):
        an = np.linspace(0, 2 * np.pi, 9) + k; a = np.array([c + np.array([np.cos(x) * .30, np.sin(x) * .27, -.10 + .10 * np.sin(x * 2 + k) - .05 * k * .5]) for x in an]); ms.append(meche(a, a - c, .10, .07, .85 + .06 * k, .6, 0, 0, lambda t: 1.0))
    R[11] = assembler("cheveux_11", ms, calotte(crane, .05))
    # sous un chaperon ou une coiffe : juste une frange
    r = np.random.default_rng(6); ms = []
    for p in racines(lambda q_: np.where((crane(q_) > 0) & (crane(q_) < .10) & (azimut(q_) < 58), 1, -1), .14, 6):
        sg = np.sign(p[0] - .15) or 1; a, b = pousser(p, lambda q_, t, n: tangent(np.array([sg * .9, -.5 - t, .15]), n), .42, 4, .03, .06); ms.append(meche(a, b, .14, .06, r.uniform(.9, 1.08), .3, int(niveau(p)[0])))
    R["frange"] = assembler("cheveux_frange", ms); return R
def barbes():
    R = {}; r = np.random.default_rng(12); zb = lambda q_: barbe_z(q_) - .04; levre = lambda q_: np.linalg.norm((q_ - bouche) * [.72, 1.6, .0], axis=1) - .17
    def poils(champ, L, esp, larg, ep, alea, ouvre=.12, gauchi=0.0):
        ms = []
        for p in racines(champ, esp, alea):
            a, b = pousser(p, lambda q_, t, n: BAS * (.7 + t) + n * (.34 * (1 - t)) + np.array([p[0] * ouvre, 0, .10]), L(p) * r.uniform(.85, 1.12), 5, .02, .06); ms.append(meche(a, b, larg, ep, r.uniform(.86, 1.08), .2))
        return ms
    def moustache(L=.36, l=.115):
        ms = []
        for sg in (1, -1):
            for k in range(3):
                p = front(sg * (.02 + .07 * k), bouche[1] + .185 - .02 * k)
                a, b = pousser(p, lambda q_, t, n: tangent(np.array([sg * 1.0, -.22 - .9 * t, -.1]), n), L * (1 - .10 * k), 5, .035, .05); ms.append(meche(a, b, l, .055, 1 - .05 * k, .15))
        return ms
    joue = lambda q_: np.minimum(zb(q_), levre(q_)); bas = lambda q_: np.where(haut(q_) < .26, zb(q_), -1)
    cal = lambda c, e: calotte(c, e, 5, .76, 260)
    def coller(nom, ms, c):
        p = assembler(nom, ms, c); p.niv[:] = 0; p.lniv = [x * 0 for x in getattr(p, 'lniv', [])]; return p
    R[1] = coller("barbe_1", moustache(.42, .125), None)
    men = lambda q_: np.where((np.abs(q_[:, 0]) < .30) & (haut(q_) < .13) & (q_[:, 2] > devant - .62), zb(q_), -1); R[2] = coller("barbe_2", moustache(.34, .10) + poils(men, lambda p: .40, .105, .085, .045, 2, -.5), None)
    ep = lambda q_: .045 + .10 * np.clip((.30 - haut(q_)) / .3, 0, 1)
    R[4] = coller("barbe_4", moustache() + poils(bas, lambda p: .24 + .16 * (azimut(p[None])[0] < 40), .15, .105, .045, 4, .0), cal(joue, ep))
    R[5] = coller("barbe_5", moustache(.52, .13) + poils(bas, lambda p: .34 + 1.0 * np.clip(1 - azimut(p[None])[0] / 55, 0, 1), .155, .125, .06, 5, -.42), cal(joue, ep))
    fav = lambda q_: np.where((azimut(q_) > 48) & (haut(q_) > .10), zb(q_), -1); R[6] = coller("barbe_6", poils(lambda q_: fav(q_) - .02, lambda p: .10, .13, .09, .035, 6), cal(fav, .055)); return R
