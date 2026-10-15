@echo off
chcp 65001 >nul
cd /d "%~dp0"
set GODOT="E:\2D RPG\Godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist %GODOT% ( echo 找不到 Godot：%GODOT% & pause & exit /b 1 )
if not "%~1"=="" (
  copy /y "%~1" "PHOrpg\tools\ref\engine_edit_in.json" >nul
  echo 已接收拖入的 JSON：%~nx1
)
echo [1/2] 把工程层数据写回 15 张场景...
%GODOT% --headless --path "PHOrpg" --script res://tools/apply_engine.gd
if errorlevel 1 ( echo 应用失败，看上面的报错 & pause & exit /b 1 )
echo.
echo [2/2] 启动游戏...
%GODOT% --path "PHOrpg"
