@echo off
setlocal
set "GAME_DIR=%~dp0"
set "GODOT=%GAME_DIR%engine\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
    echo [PVE] Godot 4.8 engine was not found.
    echo Put Godot_v4.8-stable_win64.exe in:
    echo   %GAME_DIR%engine\
    echo or keep the original download folder at:
    echo   %USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\
    pause
    exit /b 1
)
start "" "%GODOT%" --path "%GAME_DIR%."
