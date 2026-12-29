import numpy as np
from PIL import Image
def normales(P, F):
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, F[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
def rendre(P, F, C, yaw=0, cadre=None, taille=(420, 640), lisse=True, dos=True):
    """cadre : (cx, cy, demi-hauteur). C : couleur par sommet (0-1)."""
    a = np.radians(yaw); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    Q = P @ R.T; N = normales(Q, F); w, h = taille
    cx, cy, dh = cadre or (0, (P[:, 1].max() + P[:, 1].min()) / 2, (P[:, 1].max() - P[:, 1].min()) / 2 * 1.04)
    s = h / 2 / dh; X = (Q[:, 0] - cx) * s + w / 2; Y = h / 2 - (Q[:, 1] - cy) * s; Z = Q[:, 2]
    L = np.array([0.45, 0.55, 0.7]); L = L / np.linalg.norm(L); L2 = np.array([-0.7, 0.2, 0.4]); L2 /= np.linalg.norm(L2)
    img = np.full((h, w, 3), 0.80); zb = np.full((h, w), -1e9)
    fn = np.cross(Q[F[:, 1]] - Q[F[:, 0]], Q[F[:, 2]] - Q[F[:, 0]])
    for t, f in enumerate(F):
        if fn[t, 2] <= 0 and not dos: continue
        x, y = X[f], Y[f]; x0, x1 = max(int(x.min()), 0), min(int(x.max()) + 2, w); y0, y1 = max(int(y.min()), 0), min(int(y.max()) + 2, h)
        if x0 >= x1 or y0 >= y1: continue
        d = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if abs(d) < 1e-9: continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        b = ((gx - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (gy - y[0])) / d; c = ((x[1] - x[0]) * (gy - y[0]) - (gx - x[0]) * (y[1] - y[0])) / d; a_ = 1 - b - c
        m = (a_ >= -1e-6) & (b >= -1e-6) & (c >= -1e-6)
        if not m.any(): continue
        z = a_ * Z[f[0]] + b * Z[f[1]] + c * Z[f[2]]; s_ = zb[y0:y1, x0:x1]; m &= z > s_
        if not m.any(): continue
        s_[m] = z[m]
        n = (a_[..., None] * N[f[0]] + b[..., None] * N[f[1]] + c[..., None] * N[f[2]]) if lisse else np.broadcast_to(fn[t], a_.shape + (3,))
        n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        if fn[t, 2] <= 0: n = -n
        lum = 0.42 + 0.62 * np.clip(n @ L, 0, 1) + 0.16 * np.clip(n @ L2, 0, 1)
        col = a_[..., None] * C[f[0]] + b[..., None] * C[f[1]] + c[..., None] * C[f[2]]
        img[y0:y1, x0:x1][m] = np.clip(col * lum[..., None], 0, 1)[m]
    return Image.fromarray((img * 255).astype(np.uint8))
def planche(ims, chemin):
    w = sum(i.width for i in ims); h = max(i.height for i in ims); r = Image.new("RGB", (w, h), (204, 204, 204)); x = 0
    for i in ims: r.paste(i, (x, 0)); x += i.width
    r.save(chemin)
