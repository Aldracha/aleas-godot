"""Assemble tout et écrit personnages/corps.gz (lu par scripts/client/corps_aleas.gd)."""
from tenues import *; import json, gzip, sys, struct, time
t0 = time.time(); cp = corps(); V_ = garde_robe(); R = coiffures(); Bb = barbes()
Z = lambda n, k=1.0, deux=False: k * T(n, deux)
D2 = lambda n, k=1.0: Z(n, k, True)
# réglages : clé -> (vers le moins, vers le plus) ; None : le même, à l'envers
R_V = {
 "visage_larg": (Z("head/head-scale-horiz-decr", .55) + D2("cheek/cheek-volume-decr", .3), Z("head/head-scale-horiz-incr", .55) + D2("cheek/cheek-volume-incr", .3)),
 "machoire": (Z("chin/chin-bones-decr", .8) + Z("chin/chin-width-decr", .8), Z("chin/chin-bones-incr", .9) + Z("chin/chin-width-incr", 1.0)),
 "menton": (Z("chin/chin-height-decr", .7) + Z("chin/chin-prominent-decr", .8), Z("chin/chin-height-incr", .6) + Z("chin/chin-prominent-incr", .9)),
 "joues": (D2("cheek/cheek-volume-decr", 1.0) + D2("cheek/cheek-inner-decr", .7), D2("cheek/cheek-volume-incr", 1.0) + D2("cheek/cheek-inner-incr", .4)),
 "pommettes": (D2("cheek/cheek-bones-decr", 1.0), D2("cheek/cheek-bones-incr", 1.1)),
 "front": (Z("forehead/forehead-scale-vert-decr", .7) + Z("forehead/forehead-trans-backward", .4), Z("forehead/forehead-scale-vert-incr", .7) + Z("forehead/forehead-trans-forward", .4)),
 "sourcils_h": (Z("eyebrows/eyebrows-trans-down", 1.0) + Z("eyebrows/eyebrows-angle-down", .8), Z("eyebrows/eyebrows-trans-up", 1.0) + Z("eyebrows/eyebrows-angle-up", .8)),
 "yeux_taille": (D2("eyes/eye-scale-decr", 1.0), D2("eyes/eye-scale-incr", .9)),
 "yeux_ecart": (D2("eyes/eye-trans-in", .8), D2("eyes/eye-trans-out", .8)),
 "yeux_incl": (D2("eyes/eye-corner2-down", 1.0) + D2("eyes/eye-corner1-up", .4), D2("eyes/eye-corner2-up", 1.0) + D2("eyes/eye-corner1-down", .4)),
 "nez_larg": (Z("nose/nose-scale-horiz-decr", .8) + Z("nose/nose-width2-decr", .7) + Z("nose/nose-width3-decr", .6), Z("nose/nose-scale-horiz-incr", .8) + Z("nose/nose-width2-incr", .7) + Z("nose/nose-width3-incr", .7)),
 "nez_long": (Z("nose/nose-scale-vert-decr", .9) + Z("nose/nose-scale-depth-decr", .6), Z("nose/nose-scale-vert-incr", .9) + Z("nose/nose-scale-depth-incr", .8)),
 "nez_arete": (Z("nose/nose-curve-concave", .9) + Z("nose/nose-point-up", .6), Z("nose/nose-hump-incr", 1.0) + Z("nose/nose-point-down", .6)),
 "bouche_larg": (Z("mouth/mouth-scale-horiz-decr", 1.0), Z("mouth/mouth-scale-horiz-incr", 1.0)),
 "levres": (Z("mouth/mouth-upperlip-height-decr", .7) + Z("mouth/mouth-lowerlip-height-decr", .7) + Z("mouth/mouth-upperlip-volume-decr", .6) + Z("mouth/mouth-lowerlip-volume-decr", .6), Z("mouth/mouth-upperlip-height-incr", .8) + Z("mouth/mouth-lowerlip-height-incr", .8) + Z("mouth/mouth-upperlip-volume-incr", .9) + Z("mouth/mouth-lowerlip-volume-incr", .9)),
 "sourire": (Z("mouth/mouth-angles-down", 1.0), Z("mouth/mouth-angles-up", 1.0)),
 "oreilles": (D2("ears/ear-scale-decr", 1.0) + D2("ears/ear-wing-decr", .7), D2("ears/ear-scale-incr", 1.0) + D2("ears/ear-wing-incr", .8)),
}
import os as _os
torse = {f[:-7] for f in _os.listdir(D + "targets/torso") if f.endswith(".target")}; hip = {f[:-7] for f in _os.listdir(D + "targets/hip") if f.endswith(".target")}; 
R_C = {
 "carrure": (Z("torso/torso-vshape-decr", .9) + Z("torso/torso-scale-horiz-decr", .5), Z("torso/torso-vshape-incr", .9) + Z("torso/torso-scale-horiz-incr", .5)),
 "hanches": (Z("hip/hip-scale-horiz-decr", .8), Z("hip/hip-scale-horiz-incr", .8)),
 "cou": (Z("neck/neck-scale-horiz-decr", .8) + Z("neck/neck-scale-depth-decr", .6), Z("neck/neck-scale-horiz-incr", .9) + Z("neck/neck-scale-depth-incr", .7)),
}
f_ = {s: (lambda *a, s=s, **k: forme(s, *a, **k)) for s in S}
C_ = {}                                                    # nom -> {sexe ou "": écart}
for k, (a, b) in {**R_V, **R_C}.items(): C_[k + "-"] = {"": a * 1.115 if k in R_V else a}; C_[k + "+"] = {"": b * 1.115 if k in R_V else b}
C_["muscles+"] = {s: 1.7 * f_[s](mus="maxmuscle") + Z("torso/torso-muscle-pectoral-incr", .5) + Z("torso/torso-muscle-dorsi-incr", .6) for s in S}; C_["muscles-"] = {s: .55 * f_[s](mus="minmuscle") + Z("torso/torso-muscle-pectoral-decr", .4) for s in S}
gras = Z("head/head-fat-incr", .9) + Z("neck/neck-double-incr", .8) + D2("cheek/cheek-volume-incr", .5); creux = Z("head/head-fat-decr", .7) + D2("cheek/cheek-volume-decr", .8) + D2("cheek/cheek-inner-decr", .5)
C_["maigre"] = {s: (1.5 if s == "female" else 2.4) * f_[s](poi="minweight") + creux for s in S}; C_["fort"] = {s: (2.6 if s == "female" else 2.9) * f_[s](poi="maxweight") + (.35 if s == "male" else .2) * f_[s](mus="minmuscle") + Z("stomach/stomach-pregnant-incr", .32 if s == "male" else .16) + gras for s in S}
C_["vieux"] = {s: f_[s](age="old") * .9 for s in S}
for r in RACES: C_["traits_" + r[:2]] = {s: 1.115 * (T(f"macrodetails/{r}-{s}-young") - sum(k * T(f"macrodetails/{q_}-{s}-young") for q_, k in RACES.items())) for s in S}
C_["taches"] = None; del C_["taches"]
# ================================================================ pièces
PCS = {"corps": cp, "yeux": oeil(), "cils": cils()}
for k in SOURCILS: PCS[f"sourcils_{k}"] = sourcils(k)
for k, v in R.items(): PCS[f"cheveux_{k}"] = v
for k, v in Bb.items(): PCS[f"barbe_{k}"] = v
HAB = list(V_); PCS.update(V_); PCS['ceinture_nue'] = cercle('ce', .50, .19, .13, boucle=True)          # portée sans tunique
for n, p in PCS.items():
    p.couv = np.zeros(p.n, int)
    if n in ("yeux", "cils") or n.startswith(("sourcils", "cheveux", "barbe")): continue
    for b, h in enumerate(HAB):
        if h == n: continue
        g = V_[h]; haut_ = "Capuche" in h or "Chaperon" in h or "Coiffe" in h
        if n == "corps" or (n.startswith("sous") and not haut_) or ("Braies" in n and ("Bottes" in h or any(x in h for x in ("Tuni", "Gamb", "Robe", "Pour", "Tabl", "Taba")))) or (haut_ and False) or (any(x in n for x in ("Tuni", "Gamb", "Robe", "Pour", "Tabl", "Taba")) and ("Chaperon" in h or "Capuche" in h)):
            c = couvert(p, g, 1.4 if "Robe" in h or "Veilleur" in h else .9, .09 if haut_ else .16)
            if n == "corps" and ("Sabots" in h or "Bottes" in h): c |= (jambe_de(p.moy()) > (1.97 if "Sabots" in h else 1.42))
            if n == "corps" and haut_: c &= haut(p.moy()) < 2                          # la tête reste sous la capuche, sauf si elle est bien couverte
            p.couv |= c.astype(int) << b
# coordonnées d'étoffe : autour du corps et le long des membres
for n, p in PCS.items():
    if n in ("corps", "yeux"): continue
    m = p.moy(); az = np.arctan2(np.abs(m[:, 0]), m[:, 2] - .2); u, v = az * 1.3, m[:, 1].copy(); b = bras_de(m)
    if not n.startswith(("cheveux", "barbe", "sourcils", "cils")):
        for L in ("Left", "Right"):
            a_, c_ = j[L + "Arm"], j[L + "Hand"]; ax_ = (c_ - a_) / np.linalg.norm(c_ - a_); k = (b > .15) & (m[:, 0] * a_[0] > 0); w = (m - a_) @ ax_; r = m - a_ - np.outer(w, ax_); u = np.where(k, np.abs(np.arctan2(r[:, 2], r[:, 1])) * .55, u); v = np.where(k, w, v)
    p.uv = np.c_[u, v] / 1.6
# ================================================================ écriture (mètres)
blob = bytearray(); tab = {}
def ecrire(a, typ):
    a = np.asarray(a); a = np.round(a.astype(np.float64) * 16384) / 16384 if typ == "f" else a; b = a.astype({"f": "<f4", "i": "<i4"}[typ]).tobytes(); o = len(blob); blob.extend(b); return [o, len(b)]
E_ = {"os": NOMS, "parents": [NOMS.index(PAR[n]) if PAR[n] else -1 for n in NOMS], "habits": HAB, "pieces": {}, "cibles": {}, "joints": {}}
for s in S: E_["joints"][s[0]] = [[round(float(x) / 10, 5) for x in joint(P0[s], OS[n] + "____head")] for n in NOMS]
for n, p in PCS.items():
    o4 = np.argsort(-p.os, axis=1)[:, :4]; w4 = np.take_along_axis(np.asarray(p.os), o4, 1); w4 = np.where(w4 < .02, 0, w4); w4 /= w4.sum(1, keepdims=True)
    lods = [(p.F, p.niv)] + [(f, (p.lniv if len(getattr(p, "lniv", [])) == len(p.lods) else [np.zeros(len(x), int) for x in p.lods])[k]) for k, f in enumerate(p.lods)]
    while len(lods) < 3: lods.append(lods[-1])
    e = {"n": p.n, "m": ecrire(p.rest["male"] / 10, "f"), "f": ecrire(p.rest["female"] / 10, "f"), "os": ecrire(o4, "i"), "poids": ecrire(w4, "f"),
         "role": ecrire(p.role | (p.mat.astype(int) << 8), "i"), "ton": ecrire(p.ton, "f"), "couv": ecrire(p.couv, "i"), "uv": ecrire(p.uv, "f"), "lods": [[ecrire(f[:, [0, 2, 1]], "i"), ecrire(nv, "i") if np.any(nv) else []] for f, nv in lods]}
    if n == "corps": e["masques"] = ecrire(p.masques, "f"); e["uvb"] = ecrire(p.uvb, "f")
    E_["pieces"][n] = e
for c, d in C_.items():
    for s, dd in d.items():
        nom = c + ("" if s == "" else "|" + s[0]); r = {}
        for n, p in PCS.items():
            if (n == "sous_m" and s == "female") or (n == "sous_f" and s == "male"): continue
            x = np.asarray(p.B @ dd) / 10; k = np.where(np.abs(x).max(1) > .00025)[0]
            if len(k): r[n] = [ecrire(k, "i"), ecrire(x[k], "f")]
        jo = np.array([dd[SK["joints"][OS[n] + "____head"]].mean(0) for n in NOMS]) / 10
        E_["cibles"][nom] = {"p": r, "j": [[round(float(x), 5) for x in y] for y in jo] if np.abs(jo).max() > .0003 else []}
tete_ = json.dumps(E_, separators=(",", ":")).encode(); tete_ += b" " * (-len(tete_) % 4); brut = struct.pack("<I", len(tete_)) + tete_ + bytes(blob)
sortie = sys.argv[1]; z = gzip.compress(brut, 9, mtime=0); open(sortie, "wb").write(struct.pack("<I", len(brut)) + z)
print("%.1f s ; %d pièces, %d sommets, brut %.1f Mo, écrit %.2f Mo" % (time.time() - t0, len(PCS), sum(p.n for p in PCS.values()), len(brut) / 1e6, len(z) / 1e6))
print({n: (p.n, len(p.F), [len(f) for f in p.lods]) for n, p in PCS.items()})
