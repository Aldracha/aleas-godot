#!/usr/bin/env python3
"""Ouvre un paquet Unity (.unitypackage) sans Unity : en sort les modèles et les textures, dans leurs dossiers d'origine.

Usage : python ouvrir_unitypackage.py paquet.unitypackage dossier_de_sortie [--tout] [--liste]

Un .unitypackage est une archive tar.gz : un dossier par fichier (nommé par un code), qui contient « pathname » (le vrai
nom) et « asset » (le contenu). Par défaut on ne garde que les modèles et les images ; --tout sort le reste (matériaux et
scènes Unity, inutilisables dans Godot) ; --liste montre ce que contient le paquet sans rien écrire.
Le paquet est lu en deux passes, sans le charger en mémoire : plusieurs Go passent.
À lancer chez soi ; les fichiers sortis restent soumis à la licence du paquet, donc hors du dépôt Git public.
"""
import pathlib
import shutil
import sys
import tarfile

UTILES = {".fbx", ".obj", ".gltf", ".glb", ".blend", ".png", ".tga", ".jpg", ".jpeg", ".tif", ".tiff", ".psd", ".exr", ".wav", ".ogg", ".mp3"}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args or (len(args) < 2 and "--liste" not in sys.argv):
        sys.exit(__doc__)
    paquet = pathlib.Path(args[0])
    noms = {}
    with tarfile.open(paquet, "r|gz") as t:                 # 1re passe : les vrais noms
        for m in t:
            code, _, quoi = m.name.lstrip("./").partition("/")
            if quoi == "pathname":
                noms[code] = t.extractfile(m).read().decode("utf-8", "replace").splitlines()[0].strip()
    garder = {c: n for c, n in noms.items() if "--tout" in sys.argv or pathlib.PurePosixPath(n).suffix.lower() in UTILES}
    if "--liste" in sys.argv:
        print("\n".join(sorted(garder.values())))
        print(f"{len(garder)} fichiers utiles sur {len(noms)}")
        return
    sortie = pathlib.Path(args[1]).resolve()
    n = 0
    with tarfile.open(paquet, "r|gz") as t:                 # 2e passe : les contenus
        for m in t:
            code, _, quoi = m.name.lstrip("./").partition("/")
            if quoi != "asset" or code not in garder or not m.isfile():
                continue
            cible = (sortie / garder[code]).resolve()
            if not cible.is_relative_to(sortie):            # un nom comme ../../x ne sort pas du dossier
                print("ignoré (nom suspect) :", garder[code])
                continue
            cible.parent.mkdir(parents=True, exist_ok=True)
            with open(cible, "wb") as f:
                shutil.copyfileobj(t.extractfile(m), f, 1 << 20)
            n += 1
    print(f"{n} fichiers sortis dans {sortie}")


if __name__ == "__main__":
    main()
