@echo off
rem Opens the highway chase proof of concept. The first start takes a little longer.
cd /d "%~dp0"
set "GODOT=..\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot at %GODOT%
  pause
  exit /b 1
)
if not exist ".godot\imported" (
  echo Getting the game ready, please wait...
  "%GODOT%" --headless --path . --import
)
start "" "%GODOT%" --path . %*
