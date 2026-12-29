"""Ce que chaque pièce prend dans sa planche de texture."""
from lire import *
from numba import njit
from PIL import Image


@njit(cache=True)
def _peindre(uv, F, n, val, out):
    for t in range(F.shape[0]):
        a, b, c = F[t]
        x0, y0, x1, y1, x2, y2 = uv[a, 0] * n, uv[a, 1] * n, uv[b, 0] * n, uv[b, 1] * n, uv[c, 0] * n, uv[c, 1] * n
        d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-9:
            continue
        for yy in range(max(int(min(y0, y1, y2)) - 1, 0), min(int(max(y0, y1, y2)) + 2, n)):
            for xx in range(max(int(min(x0, x1, x2)) - 1, 0), min(int(max(x0, x1, x2)) + 2, n)):
                px, py = xx + .5, yy + .5
                u = ((px - x0) * (y2 - y0) - (x2 - x0) * (py - y0)) / d
                v = ((x1 - x0) * (py - y0) - (px - x0) * (y1 - y0)) / d
                if u >= -.02 and v >= -.02 and u + v <= 1.02:
                    out[yy, xx] = val


def empreinte(p, n):
    o = np.zeros((n, n), np.int32)
    _peindre(p["UV"] % 1.0 if p["UV"].max() > 1.001 else p["UV"], p["F"].astype(np.int64), n, 1, o)
    return o > 0


def morceau(s, nom):
    f = f"{QM}/Exports/glTF (Godot-Unreal)/Modular Parts/{'Male' if s == 'm' else 'Female'}_{nom}.gltf"
    return Gltf(f).pieces()[0]


def image(f, n):
    return np.asarray(Image.open(f).convert("RGB").resize((n, n), Image.LANCZOS)).astype(np.float32) / 255
