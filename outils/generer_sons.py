#!/usr/bin/env python3
"""Fabrique tous les sons du jeu par synthèse (aucun enregistrement, aucun droit à demander) dans sons/*.ogg.

Usage : python3 outils/generer_sons.py [nom…]        (sans nom : tous)
        python3 outils/generer_sons.py --ecoute f.mp3 (les met bout à bout, pour les juger à l'oreille)

Chaque son est une fonction rendant un tableau numpy ; « SONS » dit combien de variantes en tirer, et leur niveau.
Pour remplacer un son par un vrai enregistrement : déposer un .ogg du même nom dans sons/ et l'ajouter à GARDER.
"""
import pathlib
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.signal import butter, sosfilt, lfilter

R = 44100
DOSSIER = pathlib.Path(__file__).resolve().parent.parent / "sons"
GARDER = set()            # noms de fichiers remplacés à la main : jamais réécrits
rnd = np.random.default_rng(1)


# ------------------------------------------------------------------ outils
def T(d):
    return np.arange(int(d * R)) / R


def bruit(d):
    return rnd.standard_normal(int(d * R))


def rose(d):
    b = np.fft.rfft(rnd.standard_normal(int(d * R)))
    f = np.maximum(np.fft.rfftfreq(int(d * R), 1 / R), 20)
    x = np.fft.irfft(b / np.sqrt(f), int(d * R))
    return x / np.std(x)


def brun(d):
    b = np.fft.rfft(rnd.standard_normal(int(d * R)))
    f = np.maximum(np.fft.rfftfreq(int(d * R), 1 / R), 25)
    x = np.fft.irfft(b / f, int(d * R))
    return x / np.std(x)


def filtre(x, bas=None, haut=None, ordre=2):
    """Garde ce qui est entre bas et haut (Hz)."""
    if bas and haut:
        s = butter(ordre, [bas, min(haut, R * 0.49)], "bandpass", fs=R, output="sos")
    elif bas:
        s = butter(ordre, bas, "highpass", fs=R, output="sos")
    else:
        s = butter(ordre, haut, "lowpass", fs=R, output="sos")
    return sosfilt(s, x)


def env(d, monte, chute, puissance=1.0):
    """Montée linéaire puis chute exponentielle (chute : temps pour perdre 60 dB)."""
    t = T(d)
    e = np.minimum(t / max(monte, 1e-4), 1.0) * np.exp(-6.9 * np.maximum(t - monte, 0) / chute)
    return e ** puissance


def cloche_env(d):
    return np.sin(np.pi * np.linspace(0, 1, int(d * R))) ** 2


def modes(d, liste):
    """Corps frappé : [(fréquence, amplitude, durée de chute)]."""
    t = T(d)
    x = np.zeros_like(t)
    for f, a, c in liste:
        x += a * np.sin(2 * np.pi * f * t + rnd.uniform(0, 0.6)) * np.exp(-6.9 * t / c)
    return x


def poser(x, y, quand, g=1.0):
    i = int(quand * R)
    if i >= len(x):
        return x
    n = min(len(y), len(x) - i)
    x[i:i + n] += y[:n] * g
    return x


def grains(d, par_s, bas, haut, duree=0.004, ampl=1.0, forme=None, crete=1.1):
    """Pluie de petits chocs (graviers, feuilles, crépitement)."""
    x = np.zeros(int(d * R))
    for _ in range(max(1, rnd.poisson(par_s * d))):
        q = rnd.uniform(0, d)
        du = duree * rnd.uniform(0.5, 2.0)
        g = filtre(bruit(du + 0.004), bas * rnd.uniform(0.8, 1.2), haut * rnd.uniform(0.7, 1.0)) * env(du + 0.004, 0.0004, du)
        a = ampl * (0.15 + rnd.pareto(2.5)) if forme is None else ampl * forme(q)
        poser(x, g, q, min(a, crete))
    return x


def corde(f, d, brillance=0.5, chute=0.996):
    """Corde pincée (Karplus-Strong)."""
    n = max(2, int(R / f))
    ex = np.zeros(int(d * R))
    ex[:n] = filtre(rnd.uniform(-1, 1, n), None, 1500 + brillance * 7000)
    a = np.zeros(n + 2)
    a[0] = 1.0
    a[n] = -chute * 0.5
    a[n + 1] = -chute * 0.5
    return lfilter([1.0], a, ex)


def reverb(x, d=0.5, melange=0.15, haut=5000):
    q = filtre(bruit(d), 150, haut) * np.exp(-6.9 * T(d) / d)
    q /= np.sqrt(np.sum(q ** 2))
    y = np.concatenate([x, np.zeros(int(d * R))])
    n = len(y)
    L = 1 << int(np.ceil(np.log2(n + len(q))))
    h = np.fft.irfft(np.fft.rfft(y, L) * np.fft.rfft(q, L), L)[:n]
    return y + melange * h / max(np.std(h), 1e-9) * np.std(x)


def boucle(x, fondu=1.5):
    """Raccorde la fin au début, sans trou ni bosse (fondu à puissance égale)."""
    n = int(fondu * R)
    k = np.linspace(0, np.pi / 2, n)
    y = x[:-n].copy()
    y[:n] = y[:n] * np.sin(k) + x[-n:] * np.cos(k)
    return y


def lent(d, hz, bas=0.0, haut=1.0):
    """Une valeur qui se promène lentement entre bas et haut."""
    n = max(4, int(d * hz) + 3)
    p = np.interp(np.linspace(0, n - 1, int(d * R)), np.arange(n), rnd.uniform(0, 1, n))
    p = filtre(np.concatenate([np.full(R, p[0]), p]), None, max(hz, 0.2), 1)[R:]
    return bas + (haut - bas) * np.clip(p, 0, 1)


# ------------------------------------------------------------------ pas
def _pas(corps, matiere):
    """Un pas : le talon (sourd), puis la semelle qui se pose."""
    d = 0.32
    x = np.zeros(int(d * R))
    poser(x, filtre(bruit(0.09), 45, corps[0]) * env(0.09, 0.003, 0.08), 0.0, corps[1])
    matiere(x, 0.0, 1.0)
    matiere(x, rnd.uniform(0.07, 0.10), 0.6)
    return x


def pas_herbe():
    def m(x, q, g):
        poser(x, filtre(bruit(0.17), 1800, 8000) * cloche_env(0.17), q, 0.22 * g)
        poser(x, grains(0.15, 260, 1500, 7000, 0.006), q, 0.30 * g)
    return _pas((160, 1.0), m)


def pas_terre():
    def m(x, q, g):
        poser(x, filtre(bruit(0.1), 300, 1800) * env(0.1, 0.004, 0.08), q, 0.30 * g)
        poser(x, grains(0.12, 110, 900, 4500, 0.003), q, 0.35 * g)
    return _pas((220, 1.4), m)


def pas_pierre():
    def m(x, q, g):
        poser(x, modes(0.08, [(rnd.uniform(900, 1200), 0.5, 0.03), (rnd.uniform(2100, 2600), 0.35, 0.02), (4100, 0.2, 0.012)]), q, 0.5 * g)
        poser(x, filtre(bruit(0.06), 1500, 7000) * env(0.06, 0.001, 0.045), q, 0.30 * g)
    return reverb(_pas((260, 0.9), m), 0.25, 0.08)


def pas_bois():
    def m(x, q, g):
        f = rnd.uniform(135, 175)
        poser(x, modes(0.2, [(f, 1.0, 0.14), (f * 2.3, 0.5, 0.08), (f * 4.1, 0.25, 0.05), (f * 6.7, 0.12, 0.03)]), q, 0.8 * g)
        poser(x, filtre(bruit(0.04), 700, 4000) * env(0.04, 0.001, 0.03), q, 0.2 * g)
    return _pas((180, 0.7), m)


def pas_neige():
    def m(x, q, g):
        poser(x, grains(0.2, 420, 1200, 5200, 0.004, 1.0, lambda s: np.sin(np.pi * min(s / 0.2, 1)) * rnd.uniform(0.3, 1.0)), q, 0.5 * g)
    return _pas((140, 0.6), m)


def pas_eau():
    x = np.zeros(int(0.55 * R))
    poser(x, filtre(bruit(0.3), 400, 5000) * env(0.3, 0.02, 0.24), 0.0, 0.4)
    for _ in range(9):
        poser(x, _bulle(rnd.uniform(500, 1500), 0.06), rnd.uniform(0.03, 0.35), rnd.uniform(0.1, 0.5))
    return x


def _bulle(f, d):
    t = T(d)
    return np.sin(2 * np.pi * (f * t + f * 1.6 * t * t)) * np.exp(-6.9 * t / d) * np.minimum(t / 0.002, 1)


# ------------------------------------------------------------------ gestes de travail
def hache():
    f = rnd.uniform(170, 215)
    x = modes(0.4, [(f, 1.0, 0.16), (f * 2.4, 0.7, 0.10), (f * 4.3, 0.45, 0.06), (f * 7.1, 0.25, 0.035)])
    poser(x, filtre(bruit(0.05), 900, 7000) * env(0.05, 0.0006, 0.035), 0, 0.9)
    poser(x, filtre(bruit(0.03), 60, 200) * env(0.03, 0.001, 0.03), 0, 1.0)
    poser(x, grains(0.2, 60, 1500, 6000, 0.004), 0.04, 0.12)
    return reverb(x, 0.5, 0.12, 3000)


def pioche():
    f = rnd.uniform(1900, 2300)
    x = modes(0.5, [(f, 0.45, 0.22), (f * 1.52, 0.35, 0.16), (f * 2.31, 0.25, 0.10), (f * 3.4, 0.15, 0.06), (340, 0.7, 0.05)])
    poser(x, filtre(bruit(0.06), 1200, 9000) * env(0.06, 0.0005, 0.04), 0, 0.9)
    poser(x, grains(0.35, 70, 1200, 6500, 0.004), 0.05, 0.25)
    return reverb(x, 0.5, 0.10)


def burin():
    f = rnd.uniform(2700, 3200)
    x = modes(0.22, [(f, 0.5, 0.12), (f * 1.47, 0.35, 0.08), (f * 2.1, 0.2, 0.05)])
    poser(x, filtre(bruit(0.03), 1500, 9000) * env(0.03, 0.0005, 0.02), 0, 0.8)
    poser(x, grains(0.15, 60, 2000, 8000, 0.003), 0.02, 0.2)
    return x


def marteau():
    f = rnd.uniform(330, 400)
    x = modes(0.3, [(f, 0.9, 0.09), (f * 2.6, 0.5, 0.05), (3100, 0.22, 0.09), (4700, 0.14, 0.06)])
    poser(x, filtre(bruit(0.03), 1000, 8000) * env(0.03, 0.0005, 0.02), 0, 0.8)
    return reverb(x, 0.3, 0.10)


def scie():
    d = 0.42
    t = T(d)
    dents = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(70 + 60 * np.sin(np.pi * t / d)) / R))
    x = filtre(bruit(d), 700, 6000) * (0.35 + 0.65 * dents)
    x += 0.8 * filtre(bruit(d) * dents, 350, 900)
    return x * np.sin(np.pi * t / d) ** 0.7


def rabot():
    d = 0.8
    e = np.interp(np.linspace(0, 1, int(d * R)), [0, 0.12, 0.75, 1], [0, 1, 0.8, 0])
    return (filtre(bruit(d), 1800, 7500) * (0.7 + 0.3 * lent(d, 30)) + 0.5 * filtre(bruit(d), 300, 900)) * e


def faux():
    d = 0.45
    x = filtre(bruit(d), 2200, 9000) * cloche_env(d) ** 1.5
    poser(x, grains(0.25, 220, 2000, 9000, 0.004), 0.12, 0.6)
    return x


def feuilles():
    d = 0.5
    g = grains(d, 260, 1800, 9000, 0.006, 1.0, lambda s: np.sin(np.pi * min(s / d, 1)) * rnd.uniform(0.2, 1.0))
    return g + 0.12 * filtre(bruit(d), 2500, 8000) * cloche_env(d)


def creuse():
    x = np.zeros(int(0.6 * R))
    poser(x, filtre(bruit(0.16), 250, 3500) * env(0.16, 0.01, 0.14), 0, 0.8)
    poser(x, filtre(bruit(0.07), 60, 220) * env(0.07, 0.002, 0.07), 0, 1.3)
    poser(x, grains(0.35, 130, 600, 4000, 0.005), 0.18, 0.5)
    return x


def graines():
    return grains(0.4, 90, 1500, 6000, 0.003, 1.0, lambda s: np.exp(-s * 5) * rnd.uniform(0.3, 1))


def navette():
    x = np.zeros(int(0.35 * R))
    poser(x, filtre(bruit(0.16), 900, 4000) * cloche_env(0.16), 0, 0.12)
    f = rnd.uniform(420, 520)
    poser(x, modes(0.15, [(f, 1, 0.07), (f * 2.5, 0.5, 0.04), (f * 4.4, 0.3, 0.03)]), 0.15, 0.7)
    return x


def arrose():
    d = 1.8
    x = filtre(bruit(d), 1200, 7000) * np.interp(np.linspace(0, 1, int(d * R)), [0, .15, .8, 1], [0, 1, .8, 0]) * 0.25
    for _ in range(90):
        poser(x, _bulle(rnd.uniform(900, 2600), 0.03), rnd.uniform(0.1, 1.6), rnd.uniform(0.05, 0.35))
    return x


def boire():
    x = np.zeros(int(1.3 * R))
    for k in range(3):
        q = 0.05 + k * 0.4 + rnd.uniform(-0.03, 0.03)
        t = T(0.16)
        f = 230 + 160 * t / 0.16
        poser(x, np.sin(2 * np.pi * np.cumsum(f) / R) * cloche_env(0.16), q, 0.8)
        poser(x, _bulle(rnd.uniform(420, 620), 0.07), q + 0.11, 0.5)
        poser(x, filtre(bruit(0.1), 800, 3000) * cloche_env(0.1), q, 0.05)
    return x


def manger():
    x = np.zeros(int(0.32 * R))
    poser(x, grains(0.16, 260, 700, 5000, 0.006, 1.0, lambda s: np.exp(-s * 12) * rnd.uniform(0.3, 1)), 0, 0.8)
    poser(x, filtre(bruit(0.09), 200, 900) * env(0.09, 0.004, 0.08), 0, 0.5)
    return x


def lait():
    d = 0.28
    return filtre(bruit(d), 1500, 6500) * env(d, 0.02, 0.24) + 0.2 * filtre(bruit(d), 300, 700) * cloche_env(d)


def ramasse():
    x = np.zeros(int(0.3 * R))
    poser(x, filtre(bruit(0.14), 700, 4500) * cloche_env(0.14), 0, 0.3)
    poser(x, modes(0.1, [(260, 1, 0.06), (610, 0.4, 0.04)]), 0.1, 0.5)
    return x


def arc():
    x = corde(rnd.uniform(95, 115), 0.45, 0.3, 0.97) * 1.2
    poser(x, filtre(bruit(0.2), 900, 5000) * env(0.2, 0.005, 0.16), 0.0, 0.25)
    poser(x, modes(0.08, [(420, 1, 0.05), (980, 0.4, 0.03)]), 0, 0.5)
    return x


def fleche():
    x = modes(0.35, [(190, 1, 0.09), (470, 0.6, 0.05), (72, 0.8, 0.12)])
    poser(x, filtre(bruit(0.02), 1200, 6000) * env(0.02, 0.0005, 0.018), 0, 0.9)
    t = T(0.3)
    poser(x, np.sin(2 * np.pi * 46 * t) * np.exp(-t * 14), 0.01, 0.4)
    return x


def coup():
    x = np.zeros(int(0.35 * R))
    t = T(0.18)
    poser(x, np.sin(2 * np.pi * np.cumsum(120 * np.exp(-t * 9) + 45) / R) * np.exp(-t * 26), 0, 1.4)
    poser(x, filtre(bruit(0.07), 300, 2600) * env(0.07, 0.001, 0.05), 0, 0.6)
    return x


def lame():
    d = 0.32
    t = T(d)
    c = 900 + 2400 * np.sin(np.pi * t / d)
    return filtre(bruit(d), 700, 5200) * np.sin(np.pi * t / d) ** 3 * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(c) / R) ** 2)


def arbre_tombe():
    d = 4.2
    x = np.zeros(int(d * R))
    q = 0.0
    while q < 1.5:                      # les fibres qui cèdent
        f = rnd.uniform(180, 520)
        poser(x, modes(0.12, [(f, 1, 0.06), (f * 2.7, 0.6, 0.035), (f * 5.2, 0.4, 0.02)]) + 0.5 * filtre(bruit(0.12), 1500, 7000) * env(0.12, 0.0006, 0.02), q, rnd.uniform(0.15, 0.6))
        q += rnd.exponential(0.13)
    e = np.interp(T(1.9) / 1.9, [0, 0.7, 1], [0, 0.6, 1])
    poser(x, filtre(rose(1.9), 900, 6000) * e, 0.9, 0.16)      # le houppier dans l'air
    t = T(0.8)
    poser(x, np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t * 5) + 34) / R) * np.exp(-t * 7), 2.75, 2.2)
    poser(x, filtre(bruit(0.4), 60, 500) * env(0.4, 0.004, 0.35), 2.75, 1.5)
    poser(x, grains(1.1, 240, 900, 6500, 0.008, 1.0, lambda s: np.exp(-s * 3.5) * rnd.uniform(0.2, 1)), 2.76, 0.9)
    return reverb(x, 1.0, 0.12, 3000)


# ------------------------------------------------------------------ objets, maisons, ville
def porte_ouvre():
    d = 1.1
    t = T(d)
    x = np.zeros(int(d * R))
    poser(x, modes(0.12, [(700, 0.7, 0.05), (1900, 0.4, 0.04), (3300, 0.2, 0.03)]), 0, 0.6)      # le loquet
    f = 45 + 75 * np.sin(np.pi * t / d) ** 1.5 + 14 * np.sin(2 * np.pi * 2.3 * t)          # le grincement : frottement saccadé
    ph = np.cumsum(f) / R
    dent = np.exp(-((ph % 1.0) * 9.0))
    g = sum(filtre(dent, c * 0.94, c * 1.06) * a for c, a in [(520, 1), (1130, 0.8), (1840, 0.45), (2900, 0.2)])
    return poser(x, g * np.sin(np.pi * np.clip((t - 0.08) / (d - 0.1), 0, 1)) ** 1.2, 0.0, 1.1)


def porte_ferme():
    x = modes(0.6, [(92, 1.3, 0.22), (178, 0.8, 0.14), (365, 0.5, 0.08), (820, 0.25, 0.04)])
    poser(x, filtre(bruit(0.05), 200, 2500) * env(0.05, 0.001, 0.045), 0, 0.7)
    poser(x, modes(0.1, [(760, 0.7, 0.04), (2100, 0.4, 0.03)]), 0.07, 0.45)
    return reverb(x, 0.5, 0.14, 2500)


def coffre():
    x = np.zeros(int(0.7 * R))
    poser(x, porte_ouvre()[int(0.08 * R):int(0.5 * R)] * cloche_env(0.42), 0, 0.5)
    poser(x, modes(0.25, [(150, 1, 0.12), (390, 0.5, 0.06), (900, 0.3, 0.03)]), 0.42, 0.8)
    return x


def pieces():
    x = np.zeros(int(0.7 * R))
    for k in range(4):
        f = rnd.uniform(3600, 5200)
        poser(x, modes(0.35, [(f, 0.5, 0.22), (f * 1.41, 0.35, 0.16), (f * 1.93, 0.25, 0.10), (f * 2.6, 0.12, 0.06)]), k * 0.065 + rnd.uniform(0, 0.03), rnd.uniform(0.4, 1.0))
    return x


def papier():
    d = 0.55
    a = 0.3 + 0.7 * np.abs(lent(d, 14, -1, 1))
    return filtre(bruit(d), 1800, 9500) * a * cloche_env(d) * 0.6 + 0.5 * grains(d, 90, 2500, 9000, 0.004)


def cloche():
    f = 293.7
    d = 7.0
    l = [(0.5, 0.55, 7.0), (1.0, 0.8, 5.0), (1.19, 0.6, 4.2), (1.5, 0.35, 3.2), (2.0, 0.9, 3.0), (2.51, 0.35, 1.8), (2.99, 0.35, 1.4), (4.1, 0.22, 0.9), (5.4, 0.12, 0.5)]
    x = modes(d, [(f * a, b, c) for a, b, c in l] + [(f * a * 1.0025, b * 0.5, c) for a, b, c in l[:5]])
    poser(x, filtre(bruit(0.04), 700, 5000) * env(0.04, 0.0006, 0.03), 0, 0.5)
    return reverb(x, 1.6, 0.15, 2500)


# ------------------------------------------------------------------ interface (discrète : bois et parchemin)
def clic():
    return modes(0.08, [(880, 1, 0.03), (2150, 0.35, 0.018)])


def ouvrir():
    d = 0.22
    return filtre(bruit(d), 1500, 6500) * cloche_env(d) * 0.5 + modes(d, [(420, 0.5, 0.05), (1020, 0.25, 0.03)])


def fabrique():
    x = np.zeros(int(0.9 * R))
    for k, f in enumerate([392.0, 587.3]):
        poser(x, corde(f, 0.8, 0.35, 0.992), k * 0.09, 0.7)
    return x


def talent():
    x = np.zeros(int(2.2 * R))
    for k, f in enumerate([293.7, 440.0, 587.3, 740.0]):
        poser(x, corde(f, 1.8, 0.4, 0.996), k * 0.11, 0.7)
    return reverb(x, 1.2, 0.12)


def refus():
    return modes(0.25, [(175, 1, 0.13), (262, 0.4, 0.08)])


# ------------------------------------------------------------------ ambiances (en boucle)
def feu():
    d = 11.5
    x = 0.30 * filtre(brun(d), 40, 400) * lent(d, 5, 0.6, 1.0) + 0.035 * filtre(bruit(d), 700, 5000) * lent(d, 7, 0.4, 1.0)
    poser(x, grains(d, 17, 900, 8500, 0.0035, 0.45, None, 3.0), 0)
    poser(x, grains(d, 2.2, 300, 3500, 0.010, 0.8, None, 3.0), 0)
    return boucle(x)


def pluie():
    d = 11.5
    x = 0.45 * filtre(bruit(d), 1000, 9000) * lent(d, 0.7, 0.85, 1.0) + 0.25 * filtre(rose(d), 250, 1200)
    poser(x, grains(d, 160, 1200, 8000, 0.003, 0.35), 0)
    for _ in range(140):
        poser(x, _bulle(rnd.uniform(1100, 3000), 0.02), rnd.uniform(0, d - 0.1), rnd.uniform(0.05, 0.4))
    return boucle(x)


def vent():
    d = 17.5
    n = rose(d)
    x = np.zeros(int(d * R))
    for c, l, v in [(220, 0.5, 0.35), (420, 0.35, 0.25), (780, 0.22, 0.3)]:
        x += filtre(n, c * (1 - l), c * (1 + l)) * lent(d, v, 0.1, 1.0) ** 1.6
    return boucle(x + 0.05 * filtre(bruit(d), 1500, 5000) * lent(d, 0.3, 0.0, 1.0) ** 2, 2.5)


def riviere():
    d = 11.5
    x = 0.16 * filtre(rose(d), 300, 3500) * lent(d, 1.5, 0.75, 1.0)
    for _ in range(900):
        f = rnd.uniform(350, 1700)
        poser(x, _bulle(f, rnd.uniform(0.02, 0.08)), rnd.uniform(0, d - 0.1), rnd.uniform(0.05, 0.45) * (600 / f) ** 0.5)
    return boucle(x)


def grillons():
    d = 11.5
    x = np.zeros(int(d * R))
    for f, periode, g in [(4350, 0.62, 1.0), (4720, 0.81, 0.5), (3980, 1.13, 0.35)]:
        q = rnd.uniform(0, periode)
        while q < d - 0.3:
            for k in range(3):
                du = 0.032
                t = T(du)
                poser(x, np.sin(2 * np.pi * f * t) * np.sin(np.pi * t / du) ** 2, q + k * 0.055, g * rnd.uniform(0.7, 1.0))
            q += periode * rnd.uniform(0.94, 1.08)
    return boucle(x + 0.02 * filtre(rose(d), 300, 2000))


# ------------------------------------------------------------------ oiseaux : de courtes phrases sifflées
def _siffle(f0, f1, d, courbe=1.0, trille=0.0, vit=28.0):
    t = T(d)
    f = f0 + (f1 - f0) * (t / d) ** courbe + trille * np.sin(2 * np.pi * vit * t)
    p = 2 * np.pi * np.cumsum(f) / R
    return (np.sin(p) + 0.12 * np.sin(2 * p)) * np.sin(np.pi * t / d) ** 0.8


def _phrase(notes):
    fin = max(q + d for q, _, _, d, *_ in notes) + 0.05
    x = np.zeros(int(fin * R))
    for n in notes:
        q, a, b, d = n[:4]
        poser(x, _siffle(a, b, d, *n[4:]), q, rnd.uniform(0.7, 1.0))
    return reverb(x, 0.9, 0.18, 6000)


def oiseau():
    k = oiseau.k = (getattr(oiseau, "k", -1) + 1) % 5
    if k == 0:        # deux notes répétées, façon mésange
        return _phrase([(i * 0.36 + j * 0.17, 4700 - j * 900, 4500 - j * 900, 0.13) for i in range(4) for j in range(2)])
    if k == 1:        # trille qui descend
        return _phrase([(i * 0.085, 5200 - i * 130, 4300 - i * 130, 0.07) for i in range(14)])
    if k == 2:        # sifflement flûté, façon merle
        return _phrase([(0, 2000, 2350, 0.22), (0.27, 2600, 2100, 0.2), (0.52, 1850, 1900, 0.3, 1.0, 45, 22), (0.92, 2900, 3500, 0.09), (1.05, 3600, 2800, 0.12)])
    if k == 3:        # petits cris
        return _phrase([(0, 3700, 5200, 0.06), (0.14, 3700, 5200, 0.06), (0.42, 3500, 5000, 0.07)])
    c = np.zeros(int(0.8 * R))      # coucou, au loin
    poser(c, _siffle(690, 680, 0.2), 0, 0.9)
    poser(c, _siffle(560, 545, 0.32), 0.34, 1.0)
    return reverb(c, 1.6, 0.35, 2500)


def chouette():
    x = np.zeros(int(2.4 * R))
    poser(x, _siffle(390, 370, 0.55, 1.0, 5, 6), 0, 0.8)
    poser(x, _siffle(400, 395, 0.12), 1.0, 0.5)
    poser(x, _siffle(400, 350, 0.95, 1.0, 14, 11), 1.2, 1.0)
    return reverb(x, 1.8, 0.35, 2000)


def tonnerre():
    d = 6.0
    x = filtre(brun(d), 25, 260) * (np.exp(-T(d) * 0.75) * lent(d, 5, 0.3, 1.0)) * np.minimum(T(d) / 0.05, 1)
    poser(x, filtre(bruit(0.5), 200, 3000) * env(0.5, 0.01, 0.4), 0.03, 0.35)
    return x


# nom : (fonction, variantes, crête visée, qualité ogg)
SONS = {
    "pas_herbe": (pas_herbe, 4, 0.55), "pas_terre": (pas_terre, 4, 0.6), "pas_pierre": (pas_pierre, 4, 0.6), "pas_bois": (pas_bois, 4, 0.6),
    "pas_neige": (pas_neige, 4, 0.55), "pas_eau": (pas_eau, 3, 0.6),
    "hache": (hache, 3, 0.9), "pioche": (pioche, 3, 0.8), "burin": (burin, 3, 0.6), "marteau": (marteau, 3, 0.8), "scie": (scie, 2, 0.6),
    "rabot": (rabot, 2, 0.5), "faux": (faux, 2, 0.6), "feuilles": (feuilles, 3, 0.55), "creuse": (creuse, 2, 0.75), "graines": (graines, 2, 0.4),
    "navette": (navette, 2, 0.6), "arrose": (arrose, 1, 0.5), "boire": (boire, 1, 0.6), "manger": (manger, 3, 0.5), "lait": (lait, 2, 0.4),
    "ramasse": (ramasse, 2, 0.5), "arc": (arc, 2, 0.8), "fleche": (fleche, 2, 0.8), "coup": (coup, 3, 0.9), "lame": (lame, 2, 0.5),
    "arbre_tombe": (arbre_tombe, 1, 0.95),
    "porte_ouvre": (porte_ouvre, 2, 0.6), "porte_ferme": (porte_ferme, 2, 0.8), "coffre": (coffre, 1, 0.6), "pieces": (pieces, 2, 0.5),
    "papier": (papier, 2, 0.5), "cloche": (cloche, 1, 0.85),
    "clic": (clic, 1, 0.35), "ouvrir": (ouvrir, 1, 0.35), "fabrique": (fabrique, 1, 0.5), "talent": (talent, 1, 0.6), "refus": (refus, 1, 0.45),
    "feu": (feu, 1, 0.8), "pluie": (pluie, 1, 0.7), "vent": (vent, 1, 0.8), "riviere": (riviere, 1, 0.8), "grillons": (grillons, 1, 0.6),
    "oiseau": (oiseau, 5, 0.5), "chouette": (chouette, 1, 0.5), "tonnerre": (tonnerre, 2, 0.95),
}
BOUCLES = {"feu", "pluie", "vent", "riviere", "grillons"}


def finir(x, crete, en_boucle):
    x = x - np.mean(x)
    # les pointes isolées (crépitements) ne doivent pas écraser le reste : écrêtage doux
    seuil = np.percentile(np.abs(x), 99.95) * (1.3 if en_boucle else 2.0)
    x = np.tanh(x / max(seuil, 1e-9)) * seuil
    if not en_boucle:
        n = min(len(x), int(0.02 * R))
        x[-n:] *= np.linspace(1, 0, n)
        x[:44] *= np.linspace(0, 1, 44)
    return x / max(np.max(np.abs(x)), 1e-9) * crete


def ecrire(x, chemin):
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        with wave.open(f.name, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(R)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f.name, "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis" if chemin.suffix == ".ogg" else "libmp3lame", "-q:a", "3", str(chemin)], check=True)


def main():
    global rnd
    args = sys.argv[1:]
    ecoute = args[args.index("--ecoute") + 1] if "--ecoute" in args else ""
    noms = [a for a in args if a in SONS] or list(SONS)
    DOSSIER.mkdir(exist_ok=True)
    tout, total = [], 0
    for nom in noms:
        fn, n, crete = SONS[nom]
        for k in range(n):
            rnd = np.random.default_rng(1000 + sum(map(ord, nom)) * 17 + k)      # chaque son garde son tirage
            fic = DOSSIER / (f"{nom}_{k + 1}.ogg" if n > 1 else f"{nom}.ogg")
            x = finir(fn(), crete, nom in BOUCLES)
            if ecoute:
                tout += [x[:int(5 * R)], np.zeros(int(0.35 * R))]
            elif fic.name not in GARDER:
                ecrire(x, fic)
                total += fic.stat().st_size
                print(f"{fic.name:20s} {len(x) / R:5.2f} s  {fic.stat().st_size // 1024:4d} ko  RMS {20 * np.log10(np.std(x)):6.1f} dB")
        if ecoute:
            tout.append(np.zeros(int(0.5 * R)))
    if ecoute:
        ecrire(np.concatenate(tout), pathlib.Path(ecoute))
    else:
        print("total :", total // 1024, "ko")


if __name__ == "__main__":
    main()
