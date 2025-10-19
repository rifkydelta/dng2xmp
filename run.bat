@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul
title Convert DNG to XMP (Rifky)
cd /d "%~dp0"

echo =========================================
echo   Convert all .DNG files to .XMP Presets
echo =========================================
echo.

if not exist ".\dng" (
  echo [!] Folder ".\dng" not found. Create it and put your .dng files inside.
  echo     Location: %CD%\dng
  echo.
  pause
  exit /b 1
)
if not exist ".\xmp" mkdir ".\xmp"

set "groupname="
set /p groupname=Enter preset group name (e.g., Rifky Presets): 
if "%groupname%"=="" set "groupname=Rifky Presets"

set "recurse_choice="
set /p recurse_choice=Process subfolders (Y/N)? [N]: 
set "PS_RECURSE="
if /I "%recurse_choice%"=="Y" set "PS_RECURSE=-Recurse"

echo.
echo [i] Group Name : "%groupname%"
echo [i] Input DNG  : "%CD%\dng"
echo [i] Output XMP : "%CD%\xmp"
if defined PS_RECURSE echo [i] Mode       : Recurse subfolders
echo.

set "PS_BIN=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
"%PS_BIN%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Convert-DNGtoXMP.ps1" -GroupName "%groupname%" %PS_RECURSE%
set "RC=%ERRORLEVEL%"

echo.
if "%RC%"=="0" (
  echo Done. Output written to ".\xmp"
) else (
  echo [!] Finished with errorlevel %RC%.
)
echo.
pause
endlocal
