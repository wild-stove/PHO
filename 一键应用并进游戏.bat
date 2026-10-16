@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "GODOT=E:\2D RPG\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJ=%~dp0PHOrpg"
set "JSON=%~dp0PHOrpg\tools\ref\engine_edit_in.json"
if not exist "%GODOT%" (
  echo [ERR] Godot not found: %GODOT%
  pause
  exit /b 1
)
if not "%~1"=="" (
  copy /y "%~1" "%JSON%" >nul
  echo [ok] took dropped json: %~nx1
)
echo [1/2] applying engineering layer to 15 map scenes ...
"%GODOT%" --headless --path "%PROJ%" --script res://tools/apply_engine.gd
if errorlevel 1 (
  echo [ERR] apply failed - see messages above
  pause
  exit /b 1
)
echo.
echo [2/2] launching game ...
"%GODOT%" --path "%PROJ%"
