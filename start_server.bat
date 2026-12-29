@echo off
cd /d "C:\Users\H131\OneDrive\Desktop\GameFiles\ragdoll-ricochet-migration"
python -m http.server 8000
title Ragdoll Ricochet Local Host
echo.
echo ==========================================
echo Ragdoll Ricochet is now hosting!
echo Open your browser to: http://localhost:8000
echo.
echo Controls:
echo   Space - Start/Launch
echo   Drag (mouse/touch) - Drag back to launch
echo   1-4 - Pick cards after room clear
echo   R - Restart run
echo   P / Esc - Pause/Resume
echo   M - Mute/Unmute
echo ==========================================
echo.
:wait
timeout /t 1 /nobreak >nul
goto wait