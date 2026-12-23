@echo off
setlocal
set "GODOT=E:\2D RPG\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJ=E:\2D RPG\PHOrpg"
set "REF=%PROJ%\tools\ref\near_import.json"
if not "%~1"=="" (
  copy /Y "%~1" "%REF%" >nul
  echo [1/3] got %~nx1
) else (
  echo [1/3] no file dropped, reuse near_import.json
)
echo [2/3] importing into PHOrpg\data\near ...
"%GODOT%" --headless --path "%PROJ%" --script res://tools/import_near.gd -- "%~n1"
echo [3/3] launching game ...
start "" "%GODOT%" --path "%PROJ%"
endlocal
