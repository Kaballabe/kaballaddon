@echo off
rem Reinicia la configuracion de Questie (misiones atascadas) / Resets Questie settings (stuck quests)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Desinstalar-Kaballaddon.ps1" -ResetQuestieOnly %*
echo.
pause
