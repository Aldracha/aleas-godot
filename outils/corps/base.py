"""Corps de base stylisés (homme, femme) et morphologies, sur les 19 158 points d'origine."""
from mh import *; from outils3d import normales
RACES = {"caucasian": .6, "african": .2, "asian": .2}
def macro(s, age="young", mus="averagemuscle", poi="averageweight"):
    return sum(k * T(f"macrodetails/{r}-{s}-{age}") for r, k in RACES.items()) + T(f"macrodetails/universal-{s}-{age}-{mus}-{poi}")
def masque(noms):
    m = np.zeros(NV)
    for b in noms:
        for i, w in W.get(b, []): m[i] += w
    return np.clip(m, 0, 1)
TETE = [b for b in W if b.split(".")[0].rstrip("0123456789-") in ("head", "jaw", "eye", "levator", "oculi", "orbicularis", "oris", "risorius", "special", "temporalis", "tongue")]
MAIN = {c: [b for b in W if b.endswith("." + c) and (b.startswith(("wrist", "metacarpal", "finger")))] for c in "LR"}
PIED = {c: [b for b in W if b.endswith("." + c) and (b.startswith(("foot", "toe")))] for c in "LR"}
m_tete = masque(TETE); m_main = {c: masque(MAIN[c]) for c in "LR"}; m_pied = {c: masque(PIED[c]) for c in "LR"}
def joint(p, nom): return p[SK["joints"][nom]].mean(0)
OS = {"Hips": "root", "Spine": "spine05", "Spine1": "spine03", "Spine2": "spine02", "Neck": "neck01", "Head": "head"}
PAR = {"Hips": "", "Spine": "Hips", "Spine1": "Spine", "Spine2": "Spine1", "Neck": "Spine2", "Head": "Neck"}
for c, L in (("L", "Left"), ("R", "Right")):
    for a, b, p in (("Shoulder", "clavicle", "Spine2"), ("Arm", "upperarm01", L + "Shoulder"), ("ForeArm", "lowerarm01", L + "Arm"), ("Hand", "wrist", L + "ForeArm"), ("HandThumb1", "finger1-1", L + "Hand"),
                    ("HandThumb2", "finger1-2", L + "HandThumb1"), ("HandIndex1", "finger3-1", L + "Hand"), ("HandIndex2", "finger3-2", L + "HandIndex1"), ("UpLeg", "upperleg01", "Hips"), ("Leg", "lowerleg01", L + "UpLeg"), ("Foot", "foot", L + "Leg")):
        OS[L + a] = b + "." + c; PAR[L + a] = p
NOMS = list(OS)
def vers(b):
    n, c = (b.split(".") + [""])[:2]; L = {"L": "Left", "R": "Right", "": ""}[c]
    if b in TETE: return "Head"
    if n.startswith("neck"): return "Neck"
    if n in ("root", "pelvis"): return "Hips"
    if n in ("spine05", "spine04"): return "Spine"
    if n == "spine03": return "Spine1"
    if n in ("spine02", "spine01", "breast"): return "Spine2"
    if n in ("clavicle", "shoulder01"): return L + "Shoulder"
    if n.startswith("upperarm"): return L + "Arm"
    if n.startswith("lowerarm"): return L + "ForeArm"
    if n.startswith(("wrist", "metacarpal")): return L + "Hand"
    if n == "finger1-1": return L + "HandThumb1"
    if n.startswith("finger1"): return L + "HandThumb2"
    if n.startswith("finger"): return L + ("HandIndex1" if n.endswith("-1") else "HandIndex2")
    if n.startswith("upperleg"): return L + "UpLeg"
    if n.startswith("lowerleg"): return L + "Leg"
    return L + "Foot"
POIDS = np.zeros((NV, len(NOMS)))
for b, l in W.items():
    k = NOMS.index(vers(b))
    for i, w in l: POIDS[i, k] += w
seul = POIDS.sum(1) < 1e-6; POIDS[seul, 0] = 1; POIDS /= POIDS.sum(1, keepdims=True)
def styliser(p, s):
    """Proportions du jeu : tête, yeux, mains et pieds un peu plus grands, cou plus fin."""
    p = p.copy(); f = s == "female"
    p += T("eyes/eye-scale-incr", True) * (.95 if f else .75) + T("eyes/eye-height2-incr", True) * (.55 if f else .2)
    p += T("nose/nose-scale-vert-decr") * .25 + T("nose/nose-point-up") * (.25 if f else 0) + T("nose/nose-scale-horiz-decr") * (.3 if f else .05)
    p += T("mouth/mouth-upperlip-volume-incr") * (.35 if f else 0) + T("mouth/mouth-lowerlip-volume-incr") * (.25 if f else 0) + T("cheek/cheek-bones-incr", True) * .35
    p += (T("chin/chin-width-incr") * .35 + T("chin/chin-prominent-incr") * .2 + T("eyebrows/eyebrows-trans-forward") * .3) if not f else (T("head/head-oval") * .3 + T("chin/chin-width-decr") * .25)
    n = joint(p, "neck03____head"); k = 1 + .115 * m_tete[:, None]; p = n + (p - n) * k
    for c in "LR":
        j = joint(p, f"wrist.{c}____head"); p = j + (p - j) * (1 + .09 * m_main[c][:, None])
        j = joint(p, f"foot.{c}____head"); sol = p[:13380, 1].min(); q = j + (p - j) * (1 + .10 * m_pied[c][:, None]); p = q
    return p
def neutre(s): return styliser(V + macro(s), s)
def forme(s, *a, **k):
    """Une morphologie : écart, une fois le style appliqué."""
    return styliser(V + macro(s, *a, **k), s) - neutre(s)
