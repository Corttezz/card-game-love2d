@echo off
rem Cena nova (padrao do jogo desde 25/12/2026) no modo cheat, save isolado card-game-cheat.
cd /d "%~dp0"
set CENA_V2=1
set CORPO_LUZ=1
start "" "C:\Program Files\LOVE\love.exe" . cheat
