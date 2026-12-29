"""Animations de Quaternius (Universal Animation Library 1 et 2, CC0) pour le corps universel : même squelette, donc rien à
transposer. Écrit personnages/corps_universel/gestes.gz, lu par scripts/client/clips.gd.

  python3 animations.py UAL1_Standard.glb UAL2_Standard.glb"""
import sys, struct, json, gzip
import numpy as np
from lire import DIM, TYPES, Gltf

IPS = 24
# nom dans le jeu : (fichier, animation, boucle)
CLIPS = {
    "repos": (0, "Idle_Loop", True), "torche": (0, "Idle_Torch_Loop", True), "parle": (0, "Idle_Talking_Loop", True), "bras_croises": (1, "Idle_FoldArms_Loop", True),
    "marche": (0, "Walk_Loop", True), "trot": (0, "Jog_Fwd_Loop", True), "course": (0, "Sprint_Loop", True), "porte": (1, "Walk_Carry_Loop", True), "accroupi": (0, "Crouch_Fwd_Loop", True),
    "assis": (0, "Sitting_Idle_Loop", True), "assis_parle": (0, "Sitting_Talking_Loop", True), "danse": (0, "Dance_Loop", True), "nage": (0, "Swim_Fwd_Loop", True), "flotte": (0, "Swim_Idle_Loop", True), "saut": (0, "Jump_Loop", True),
    "hache": (1, "TreeChopping_Loop", True), "recolte": (1, "Farm_Harvest", False), "seme": (1, "Farm_PlantSeed", False), "arrose": (1, "Farm_Watering", False), 
    "frappe": (0, "Punch_Cross", False), "epee": (0, "Sword_Attack", False), "interagit": (0, "Interact", False), "ramasse": (0, "PickUp_Table", False), "repare": (0, "Fixing_Kneeling", True), "touche": (0, "Hit_Chest", False),
    "mort": (0, "Death01", False), "pousse": (0, "Push_Loop", True), "oui": (1, "Yes", False), "non": (1, "Idle_No_Loop", True), "coffre": (1, "Chest_Open", False), "pare": (1, "Sword_Block", True),
}


def ouvrir(f):
    g = Gltf.__new__(Gltf)
    b = open(f, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g.g = json.loads(b[20:20 + n])
    g.b = b[28 + n:]
    g.par = {c: i for i, m in enumerate(g.g["nodes"]) for c in m.get("children", [])}
    return g


def mul(a, b):
    ax, ay, az, aw = np.moveaxis(a, -1, 0)
    bx, by, bz, bw = np.moveaxis(b, -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


conj = lambda q: q * [-1, -1, -1, 1]


def tourner(q, v):
    return mul(mul(q, np.concatenate([v, np.zeros(v.shape[:-1] + (1,))], -1)), conj(q))[..., :3]


def echantillon(t, v, ts, rot):
    i = np.clip(np.searchsorted(t, ts, "right") - 1, 0, len(t) - 1)
    j = np.minimum(i + 1, len(t) - 1)
    k = np.where(j > i, (ts - t[i]) / np.maximum(t[j] - t[i], 1e-9), 0)[:, None]
    a, b = v[i], v[j]
    if rot:
        b = np.where((a * b).sum(1, keepdims=True) < 0, -b, b)
    r = a * (1 - k) + b * k
    return r / np.linalg.norm(r, axis=1, keepdims=True) if rot else r


def main():
    E = json.loads(gzip.decompress(open("../../personnages/corps_universel/corps.gz", "rb").read()[4:])[4:].split(b'"habits"')[0].rstrip(b", ") + b"}")
    noms, par = E["os"], E["parents"]
    blob = bytearray()
    R = {"os": noms, "ips": IPS, "clips": {}}
    G = [ouvrir(f) for f in sys.argv[1:3]]
    for cle, (k, anim, boucle) in CLIPS.items():
        g = G[k]
        N = g.g["nodes"]
        ind = {n.get("name"): i for i, n in enumerate(N)}
        a = [x for x in g.g["animations"] if x["name"] == anim][0]
        P = {(c["target"]["node"], c["target"]["path"]): a["samplers"][c["sampler"]] for c in a["channels"]}
        duree = max(g.acc(s["input"]).max() for s in a["samplers"])
        n = max(int(round(duree * IPS)), 2)
        ts = np.linspace(0, duree, n + 1)
        memo = {}

        def monde(i):
            if i in memo:
                return memo[i]
            m = N[i]
            q = np.tile(np.array(m.get("rotation", [0, 0, 0, 1]), float), (len(ts), 1))
            p = np.tile(np.array(m.get("translation", [0, 0, 0]), float), (len(ts), 1))
            if (i, "rotation") in P:
                s = P[(i, "rotation")]
                q = echantillon(g.acc(s["input"]).ravel().astype(float), g.acc(s["output"]).astype(float), ts, True)
            if (i, "translation") in P:
                s = P[(i, "translation")]
                p = echantillon(g.acc(s["input"]).ravel().astype(float), g.acc(s["output"]).astype(float), ts, False)
            if i in g.par:
                qp, pp = monde(g.par[i])
                p = pp + tourner(qp, p)
                q = mul(qp, q)
            memo[i] = (q, p)
            return memo[i]

        def repos(i):
            m = g.monde(i)
            from scipy.spatial.transform import Rotation
            return Rotation.from_matrix(m[:3, :3]).as_quat(), m[:3, 3]

        glob = np.zeros((len(ts), len(noms), 4))
        for b, nom in enumerate(noms):
            q, _ = monde(ind[nom])
            q0, _ = repos(ind[nom])
            glob[:, b] = mul(q, np.broadcast_to(conj(np.array(q0)), q.shape))
        loc = glob.copy()
        for b in range(len(noms)):
            if par[b] >= 0:
                loc[:, b] = mul(conj(glob[:, par[b]]), glob[:, b])
        for t in range(1, len(ts)):
            m = (loc[t] * loc[t - 1]).sum(-1) < 0
            loc[t][m] *= -1
        h0 = repos(ind["pelvis"])[1]
        h = (monde(ind["pelvis"])[1] - h0) / h0[1]                            # en part de la hauteur des hanches
        if "Fwd" in anim or anim in ("Walk_Loop", "Sprint_Loop", "Walk_Carry_Loop"):
            h[:, 0] -= h[:, 0].mean() * 0
        q = np.clip(np.round(loc * 32767), -32767, 32767).astype("<i2")
        while len(blob) % 4:
            blob.append(0)
        o = len(blob)
        blob.extend(q.tobytes())
        c = {"n": len(ts), "duree": round(float(duree), 4), "boucle": boucle, "q": o, "h": [[round(float(x), 4) for x in v] for v in h]}
        # la foulée : ce que parcourt un pied posé
        pg, pd = monde(ind["ball_l"])[1], monde(ind["ball_r"])[1]
        if cle in ("marche", "trot", "course", "porte", "accroupi"):
            v = []
            for p in (pg, pd):
                bas = p[:, 1] < p[:, 1].min() + .022
                dz = -np.diff(p[:, 2]) / np.diff(ts)
                m = bas[1:] & bas[:-1] & (dz > .2)
                v += list(dz[m])
            c["vitesse"] = round(float(np.median(v)), 3)
            av = pg[:, 2] - pd[:, 2]
            c["pas_g"] = round(float(ts[av[:-1].argmax()] / duree), 3)            # pied gauche le plus en avant
            c["pas_d"] = round(float(ts[av[:-1].argmin()] / duree), 3)
        md, mg = monde(ind["hand_r"])[1], monde(ind["hand_l"])[1]
        R["clips"][cle] = c
        print("%-13s %-22s %.2f s, hanches y %.2f a %.2f, pieds y min %.3f, main d y %.2f a %.2f z max %.2f a %.2f s %s" % (cle, anim, duree, h[:, 1].min(), h[:, 1].max(), min(pg[:, 1].min(), pd[:, 1].min()), md[:, 1].min(), md[:, 1].max(), md[:, 2].max(), ts[md[:, 2].argmax()], {x: c[x] for x in ("vitesse", "pas_g", "pas_d") if x in c}))
    t = json.dumps(R, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    brut = struct.pack("<I", len(t)) + t + bytes(blob)
    z = gzip.compress(brut, 9, mtime=0)
    open("../../personnages/corps_universel/gestes.gz", "wb").write(struct.pack("<I", len(brut)) + z)
    print("brut %.2f Mo, écrit %.2f Mo" % (len(brut) / 1e6, len(z) / 1e6))


main()
