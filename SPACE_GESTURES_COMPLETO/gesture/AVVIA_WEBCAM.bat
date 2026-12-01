@echo off
cd /d "%~dp0"
if not exist ".venv\Scripts\python.exe" (
  echo Ambiente Python non installato. Leggi le istruzioni nel file LEGGIMI_PRIMA.txt.
  pause
  exit /b 1
)
".venv\Scripts\python.exe" gesture_bridge.py
pause
