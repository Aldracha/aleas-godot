@echo off
rem Aleas - lance les tests automatiques depuis le dossier du projet (aleas-godot).
rem Il faut Godot 4.8 : indiquer son chemin ci-dessous si "godot" n'est pas reconnu.
set GODOT=godot
cd /d "%~dp0..\.."
%GODOT% --headless --import >nul 2>&1
for %%T in (test_relief test_fonctionnalites test_palier1 test_client) do (
  echo.
  echo ===== %%T =====
  %GODOT% --headless res://tests/%%T.tscn 2>nul | findstr /R /C:"OK " /C:"ECHEC" /C:"ÉCHEC" /C:"RELIEF" /C:"FONCTIONNALITES" /C:"PALIER1" /C:"CLIENT"
)
pause
