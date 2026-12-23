@echo off
setlocal
set "ENGINE=%~dp0..\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%ENGINE%" (
  echo Cannot find Godot 4.8. Import project.godot in the Godot project manager.
  pause
  exit /b 1
)
start "" "%ENGINE%" --path "%~dp0."
