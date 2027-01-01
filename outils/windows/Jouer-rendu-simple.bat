@echo off
rem Aleas - secours : si le jeu ne s'ouvre pas, ou montre un ecran noir, ce lanceur utilise l'ancien rendu (celui du navigateur).
rem Pas d'ombres douces, de brume lumineuse ni de reflets, mais il marche sur de vieilles cartes graphiques.
cd /d "%~dp0"
start "" Aleas.exe --rendering-method gl_compatibility
