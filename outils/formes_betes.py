"""Formes des animaux (modèle : scripts/client/bete.gd), en mètres. Partagées par generer_faune.py et generer_elevage.py.
L corps (poitrail-croupe), H garrot, P patte, larg ; cou [longueur, angle°, épais. bas, haut] ; tete et museau
[longueur, largeur, hauteur] ; oreilles [forme, longueur, largeur] ; queue [forme, longueur, épaisseur]."""


def q(L, H, P, larg, cou, tete, museau, oreilles, queue, coul, **o):
    return dict(L=L, H=H, P=P, larg=larg, cou=cou, tete=tete, museau=museau, oreilles=oreilles, queue=queue, coul=coul, **o)


FORMES = {
    # ------------------------------------------------------------ sauvages
    "cerf": q(1.45, 1.2, 0.72, 0.46, [0.62, 52, 0.36, 0.2], [0.27, 0.19, 0.21], [0.2, 0.11, 0.11], ["feuille", 0.2, 0.1], ["courte", 0.13, 0.05],
              dict(corps="8f5c36", ventre="c9a57c", tete="85532f", cou="7a4c2c", museau="6b4329", pattes="6f4528", sabots="2a211b"), bois=True, broute=True, patte=0.075, croupe=0.92, descend=0.95),
    "biche": q(1.3, 1.03, 0.62, 0.38, [0.52, 55, 0.27, 0.15], [0.24, 0.16, 0.18], [0.17, 0.09, 0.09], ["feuille", 0.2, 0.1], ["courte", 0.13, 0.05],
               dict(corps="a06c42", ventre="dcc29c", tete="95623a", cou="966339", museau="7c5030", pattes="80532f", sabots="2a211b"), broute=True, patte=0.062, croupe=1.0, descend=0.95),
    "lapin": q(0.34, 0.2, 0.08, 0.15, [0.05, 40, 0.1, 0.08], [0.09, 0.075, 0.08], [0.035, 0.045, 0.04], ["longues", 0.1, 0.04], ["courte", 0.05, 0.035],
               dict(corps="8b7d6b", ventre="d8cfc0", tete="857764", pattes="9a8d7a", queue="ece4d6"), saute=True, broute=True, griffu=True, patte=0.032, croupe=1.15, poitrail=0.85, jarret=0.7, descend=0.4, oeil=0.26),
    "lievre": q(0.5, 0.34, 0.2, 0.17, [0.09, 50, 0.11, 0.09], [0.12, 0.08, 0.09], [0.05, 0.05, 0.045], ["longues", 0.17, 0.045], ["courte", 0.07, 0.03],
                dict(corps="a4814f", ventre="e3d6bb", tete="9a7848", pattes="b08f5e", queue="2d251e", oreilles="8a6b40"), saute=True, broute=True, griffu=True, patte=0.034, croupe=1.15, poitrail=0.85, jarret=0.65, descend=0.7, oeil=0.28),
    "renard": q(0.68, 0.4, 0.24, 0.2, [0.15, 42, 0.17, 0.13], [0.15, 0.14, 0.13], [0.13, 0.055, 0.05], ["pointues", 0.12, 0.085], ["touffue", 0.48, 0.075],
                dict(corps="c4632a", ventre="efe4d2", tete="c4632a", museau="c86f38", menton="f3ead9", pattes="3a2a22", sabots="2a201b", oreilles="4a2f22", queue="b95a26", bout="f3ead9"), griffu=True, patte=0.038, poitrail=0.95),
    "loup": q(1.1, 0.78, 0.45, 0.33, [0.3, 32, 0.3, 0.22], [0.23, 0.2, 0.19], [0.2, 0.09, 0.09], ["pointues", 0.13, 0.1], ["touffue", 0.5, 0.085],
              dict(corps="6e6a64", ventre="b5afa4", tete="6a665f", museau="8d877c", menton="c4beb2", pattes="8a8478", sabots="4a4641", raie="4d4a46"), griffu=True, patte=0.068, poitrail=1.08, croupe=0.88),
    "sanglier": q(1.25, 0.82, 0.32, 0.46, [0.24, 6, 0.5, 0.34], [0.34, 0.28, 0.32], [0.26, 0.13, 0.14], ["pointues", 0.13, 0.09], ["fine", 0.26, 0.022],
                  dict(corps="4a3a2e", ventre="5d4b3b", tete="43352a", museau="5a4739", pattes="33281f", sabots="201813", raie="2c221b", truffe="7a5c50"), groin=True, defenses=True, bosse=0.55, poitrail=1.12, croupe=0.82, patte=0.07, port=16, descend=0.35, broute=True),
    "ours": q(1.65, 1.08, 0.46, 0.74, [0.34, 8, 0.6, 0.42], [0.34, 0.36, 0.34], [0.2, 0.16, 0.16], ["rondes", 0.15, 0.13], ["courte", 0.1, 0.07],
              dict(corps="5a3c26", ventre="4e3422", tete="5f4029", museau="8a6a4a", pattes="482f1e", sabots="2a1e16"), griffu=True, bosse=0.4, poitrail=1.05, patte=0.14, jarret=0.2, oeil=0.12, port=8),
    "belette": q(0.3, 0.1, 0.045, 0.065, [0.09, 30, 0.055, 0.045], [0.055, 0.045, 0.04], [0.025, 0.025, 0.02], ["rondes", 0.024, 0.02], ["nue", 0.1, 0.014],
                 dict(corps="9a6236", ventre="f1e6d2", tete="94592f", menton="f1e6d2", pattes="9a6236"), griffu=True, patte=0.014, oeil=0.3),
    "blaireau": q(0.72, 0.34, 0.13, 0.32, [0.12, 5, 0.24, 0.17], [0.16, 0.15, 0.13], [0.12, 0.065, 0.06], ["rondes", 0.05, 0.05], ["courte", 0.16, 0.05],
                  dict(corps="8b8880", ventre="2a2623", tete="efeae0", museau="efeae0", pattes="24201d", sabots="1c1917", queue="c4c0b6", oreilles="24201d", raie="75726b"), raies="1e1a18", griffu=True, patte=0.055, port=20),
    "rat": q(0.2, 0.085, 0.03, 0.075, [0.03, 10, 0.055, 0.045], [0.055, 0.045, 0.045], [0.035, 0.022, 0.02], ["rondes", 0.035, 0.03], ["nue", 0.22, 0.008],
             dict(corps="5e544a", ventre="8d8377", tete="5a5046", pattes="a0857a", queue="a88a80", truffe="b88a80"), griffu=True, patte=0.012, oeil=0.28, croupe=1.15, poitrail=0.85),
    "raton": q(0.55, 0.33, 0.15, 0.27, [0.08, 20, 0.19, 0.15], [0.14, 0.16, 0.13], [0.08, 0.05, 0.045], ["rondes", 0.07, 0.06], ["annelee", 0.32, 0.055],
               dict(corps="7c766d", ventre="a39c90", tete="a8a196", museau="d9d3c7", pattes="4a443e", sabots="332e2a", queue="8d867b", bout="332d28", oreilles="8a847a"), masque="26211e", griffu=True, patte=0.045, croupe=1.12, bosse=0.3),
    "herisson": q(0.24, 0.14, 0.03, 0.15, [0.025, 6, 0.09, 0.07], [0.07, 0.06, 0.05], [0.055, 0.024, 0.022], ["rondes", 0.024, 0.024], ["courte", 0.02, 0.01],
                  dict(corps="5a4636", ventre="c9b08e", tete="b99b74", museau="c4a881", pattes="8a6f52", truffe="1d1714"), piquants=["6b5540", "e2d3b4"], griffu=True, patte=0.014, oeil=0.32, croupe=1.05, poitrail=1.0, port=4, descend=0.3),
    # ------------------------------------------------------------ créatures
    "tourbard": q(2.0, 1.4, 0.55, 1.05, [0.4, 4, 0.9, 0.6], [0.5, 0.5, 0.46], [0.3, 0.34, 0.24], ["rondes", 0.12, 0.12], ["courte", 0.5, 0.16],
                  dict(corps="3e5234", ventre="56483a", tete="35472d", museau="4a4032", pattes="33402a", sabots="241f18", raie="5c7a3e"), griffu=True, bosse=0.5, patte=0.2, pics="6f8a4a", yeux="ffb040", jarret=0.15, port=14, oeil=0.16),
    "cendrecorne": q(2.0, 1.4, 0.72, 0.62, [0.62, 36, 0.52, 0.32], [0.36, 0.3, 0.3], [0.28, 0.17, 0.16], ["pointues", 0.2, 0.12], ["touffue", 0.8, 0.13],
                     dict(corps="6b6763", ventre="4d4946", tete="5d5955", museau="48443f", pattes="3f3b38", sabots="1e1b1a", criniere="2d2a29", queue="3a3735", bout="ff7a3a"), griffu=True, patte=0.13, corne="1e1b1a", yeux="ff5a2a", poitrail=1.1),
    "brumeloup": q(1.35, 0.98, 0.58, 0.38, [0.38, 32, 0.34, 0.25], [0.27, 0.23, 0.21], [0.24, 0.1, 0.1], ["pointues", 0.18, 0.11], ["touffue", 0.65, 0.1],
                   dict(corps="cfd8de", ventre="e8eef2", tete="c4ced5", museau="dfe7ec", pattes="b8c4cc", sabots="8fa0ab", raie="aebcc6"), griffu=True, patte=0.07, yeux="8fe8ff", poitrail=1.08, croupe=0.86),
    # ------------------------------------------------------------ ferme (lot 7)
    "cheval": q(1.75, 1.52, 0.86, 0.56, [0.78, 52, 0.46, 0.26], [0.36, 0.23, 0.29], [0.3, 0.16, 0.17], ["pointues", 0.16, 0.07], ["crins", 0.75, 0.09],
                dict(corps="7a4a2a", ventre="70442a", tete="744627", museau="4e3222", pattes="4a2f20", sabots="221a15", criniere="2a1c14", queue="2a1c14", toupet="2a1c14"), broute=True, patte=0.1, croupe=1.04, descend=0.95, port=38, oeil=0.16),
    "ane": q(1.25, 1.12, 0.64, 0.44, [0.52, 44, 0.32, 0.22], [0.31, 0.22, 0.25], [0.21, 0.15, 0.15], ["longues", 0.3, 0.085], ["fine", 0.5, 0.03],
             dict(corps="857c72", ventre="d5ccbe", tete="80776d", museau="e0d8ca", pattes="9a9186", sabots="2a231e", criniere="3a332d", queue="7a7167", bout="332c27", raie="4a433c"), broute=True, patte=0.075, descend=0.9, port=30, oeil=0.18),
    "boeuf": q(2.0, 1.48, 0.7, 0.82, [0.52, 14, 0.66, 0.42], [0.4, 0.34, 0.36], [0.26, 0.24, 0.21], ["feuille", 0.24, 0.13], ["fine", 0.85, 0.045],
               dict(corps="9a5f38", ventre="b98a5e", tete="935a34", museau="d9b9a0", pattes="8a5430", sabots="2a211b", bout="3a261a", truffe="6a4a40"), cornes="vache", broute=True, patte=0.14, bosse=0.22, descend=0.7, port=24, jarret=0.22, oeil=0.13),
    "vache": q(1.85, 1.36, 0.64, 0.76, [0.48, 16, 0.52, 0.34], [0.38, 0.3, 0.32], [0.25, 0.22, 0.2], ["feuille", 0.24, 0.13], ["fine", 0.8, 0.04],
               dict(corps="e9e0d0", ventre="e4c9b6", tete="ddd2bf", museau="d8b0a0", pattes="dcd0bc", sabots="3a2f26", bout="4a382a", truffe="b08878"), cornes="vache", taches="6e4428", broute=True, patte=0.12, ventre=1.08, descend=0.7, port=24, jarret=0.22, oeil=0.14),
    "cochon": q(1.05, 0.72, 0.24, 0.46, [0.16, 6, 0.42, 0.34], [0.28, 0.27, 0.28], [0.15, 0.13, 0.13], ["tombantes", 0.17, 0.13], ["tirebouchon", 0.1, 0.018],
                dict(corps="d9a596", ventre="e3b8aa", tete="d59e8f", museau="dba898", pattes="c98f80", sabots="6a4a40", truffe="c08078"), groin=True, broute=True, patte=0.075, ventre=1.08, descend=0.4, port=14, oeil=0.13),
    "mouton": q(0.95, 0.72, 0.33, 0.42, [0.24, 34, 0.26, 0.17], [0.19, 0.14, 0.16], [0.13, 0.09, 0.09], ["tombantes", 0.13, 0.07], ["courte", 0.16, 0.06],
                dict(corps="e6dfcd", ventre="d8cfbb", tete="4a4038", museau="463c34", pattes="4a4038", sabots="241d18", cou="ddd5c2", oreilles="463c34", queue="e0d8c5"), laine=True, broute=True, patte=0.05, descend=0.7, port=28, oeil=0.2),
    "chevre": q(0.95, 0.76, 0.42, 0.32, [0.32, 50, 0.22, 0.14], [0.2, 0.14, 0.16], [0.14, 0.085, 0.085], ["feuille", 0.17, 0.07], ["courte", 0.12, 0.04],
                dict(corps="b9a184", ventre="e6dac4", tete="a98f70", museau="8d7557", pattes="6e5840", sabots="241d18", raie="5a4632"), cornes="chevre", barbiche=True, broute=True, patte=0.05, ventre=1.06, descend=0.95, port=28, oeil=0.2),
    "chien": q(0.72, 0.55, 0.32, 0.24, [0.22, 40, 0.19, 0.15], [0.17, 0.15, 0.15], [0.13, 0.08, 0.075], ["tombantes", 0.12, 0.08], ["relevee", 0.32, 0.03],
               dict(corps="8a6238", ventre="e4d3b4", tete="8a6238", museau="d6c09a", pattes="c9ae84", sabots="6e5232", oreilles="5f4226", bout="e4d3b4"), griffu=True, patte=0.048, remue=True, poitrail=1.05, croupe=0.86, oeil=0.2),
    "chat": q(0.4, 0.27, 0.15, 0.13, [0.08, 45, 0.095, 0.08], [0.09, 0.095, 0.085], [0.025, 0.045, 0.035], ["pointues", 0.055, 0.05], ["relevee", 0.27, 0.018],
              dict(corps="8d8276", ventre="c9beae", tete="8d8276", museau="ddd3c4", pattes="a0968a", raie="5a5148", bout="4a423b", truffe="c08a80"), griffu=True, patte=0.026, oeil=0.26),
    # ------------------------------------------------------------ oiseaux
    "poule": dict(type="oiseau", L=0.36, P=0.1, larg=0.2, D=0.105, cou=[0.12, 62, 0.11, 0.07], tete=0.038, bec=["pointu", 0.035], queue=["plumes", 0.16, 0.5], broute=True, descend=0.6,
                  coul=dict(corps="b0622f", ventre="c98048", ailes="8f4c24", cou="c47a3c", tete="c47a3c", queue="4a2c1c", pattes="d8a840", bec="d8a840", crete="c8302a")),
    "dindon": dict(type="oiseau", L=0.62, P=0.19, larg=0.36, D=0.19, cou=[0.24, 66, 0.15, 0.07], tete=0.05, bec=["pointu", 0.05], queue=["roue", 0.42, 0.3], broute=True, descend=0.7, patte=0.02,
                   coul=dict(corps="3a2c24", ventre="4a382c", ailes="5a4636", cou="7a8fa0", tete="8aa0b2", queue="5a3c26", bout="d8c4a0", pattes="b87868", bec="cfc0a0", caroncule="b8342e")),
    "canard": dict(type="oiseau", L=0.42, P=0.07, larg=0.2, D=0.095, cou=[0.12, 58, 0.09, 0.07], tete=0.042, bec=["plat", 0.055], queue=["plumes", 0.1, 0.9], broute=True, descend=0.6, palme=True,
                   coul=dict(corps="9a9288", ventre="c4bcb0", ailes="7a6e62", cou="2f5a3c", tete="2f6242", queue="3a342e", pattes="d88a30", bec="d8b040", collier="f0ece2")),
    "oie": dict(type="oiseau", L=0.6, P=0.13, larg=0.3, D=0.15, cou=[0.34, 72, 0.12, 0.075], tete=0.05, bec=["plat", 0.06], queue=["plumes", 0.13, 1.0], broute=True, descend=0.9, palme=True, patte=0.018,
                coul=dict(corps="eeeae0", ventre="f6f3ec", ailes="e2ddd0", cou="f2efe6", tete="f2efe6", queue="e6e1d4", pattes="e08a34", bec="e08a34")),
    # ------------------------------------------------------------ poissons
    "truite": dict(type="poisson", L=0.42, larg=0.075, D=0.07, coul=dict(corps="7a7a4e", ventre="e0d6b8", nageoires="b08a5a")),
    "carpe": dict(type="poisson", L=0.55, larg=0.13, D=0.12, coul=dict(corps="7d6a34", ventre="cdb878", nageoires="8f6a3a")),
    "brochet": dict(type="poisson", L=0.8, larg=0.1, D=0.08, coul=dict(corps="5a6a3a", ventre="d2d0a8", nageoires="9a6a3c")),
}
FORMES["lapin_ferme"] = dict(FORMES["lapin"], L=0.38, coul=dict(FORMES["lapin"]["coul"], corps="d9d0c2", ventre="f0eade", tete="d4cabb", pattes="e2dace"))
