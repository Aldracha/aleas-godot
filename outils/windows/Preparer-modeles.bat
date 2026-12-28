@echo off
rem Aleas - fabrique modeles.pck a partir des packs 3D achetes (personnages). Le jeu le charge tout seul s'il est a cote de lui.
rem Double-clic : lit le dossier ..\_fab. Ou glisser un autre dossier sur ce fichier.
rem Rien n'est envoye sur Internet. Ne pas mettre modeles.pck sur GitHub : la licence des packs l'interdit.
cd /d "%~dp0"
set DOSSIER=%~1
if "%DOSSIER%"=="" set DOSSIER=%~dp0..\_fab
Aleas.console.exe --headless -- --preparer-modeles "%DOSSIER%"
echo.
echo Compte rendu : modeles-rapport.txt
pause
