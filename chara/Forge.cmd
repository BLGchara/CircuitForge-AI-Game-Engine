@echo off
setlocal
set "TOOLS=%~dp0..\CircuitForge"
python "%TOOLS%\forge.py"
if errorlevel 1 pause
