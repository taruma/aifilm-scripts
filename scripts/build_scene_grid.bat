@echo off
setlocal enabledelayedexpansion

echo.
echo ===============================================
echo   Build Scene Grid ^(auto-detect^)
echo ===============================================

REM --- Default settings ---
set "THRESHOLD=0.4"
set "COLUMNS_REQ=3"

REM --- Font for overlays ---
set "FONT=C:/Windows/Fonts/arial.ttf"

REM --- Check arguments ---
if "%~1"=="" (
    echo Usage: %~nx0 input_video [threshold] [columns]
    echo   Example 1: %~nx0 myclip.mp4 0.3      ^(3 columns^)
    echo   Example 2: %~nx0 myclip.mp4 0.4 10   ^(0.4 threshold, 10 columns^)
    pause
    exit /b 1
)

set "INPUT=%~1"
if not exist "%INPUT%" (
    echo ERROR: File "%INPUT%" not found!
    pause
    exit /b 1
)

if not "%~2"=="" set "THRESHOLD=%~2"
if not "%~3"=="" set "COLUMNS_REQ=%~3"

echo.
echo Input        : %INPUT%
echo Threshold   : %THRESHOLD%
echo Max columns : %COLUMNS_REQ%
echo.

REM --- Tool checks ---
where ffmpeg >nul 2>&1
if %errorlevel% neq 0 (
    echo ERROR: ffmpeg not found in PATH.
    pause
    exit /b 1
)
set "MAGICK_CMD=montage"
where magick >nul 2>&1
if %errorlevel% equ 0 (
    set "MAGICK_CMD=magick montage"
) else (
    where montage >nul 2>&1
    if %errorlevel% neq 0 (
        echo ERROR: ImageMagick not found.
        pause
        exit /b 1
    )
)

REM --- Build filter string (with possible overlays) ---
set "FILTER=select=gte(scene\,%THRESHOLD%)"
set "OVERLAY="

if exist "%FONT%" (
    REM Escape colons in the font path for FFmpeg
    set "FONT_ESC=!FONT::=\:!"
    echo   Font found – adding frame number and timestamp.

    REM fontsize = 0.05*h  (5% of frame height)
    REM eif\:n+1\:d  gives integer frame number (1,2,3...)
    set "OVERLAY=,drawtext=fontfile='!FONT_ESC!':text='%%{eif\:n+1\:d}':x=10:y=10:fontsize=0.1*h:fontcolor=white:box=1:boxcolor=black@0.5,drawtext=fontfile='!FONT_ESC!':text='%%{pts\:hms}':x=W-tw-10:y=H-th-10:fontsize=0.08*h:fontcolor=white:box=1:boxcolor=black@0.5"
) else (
    echo   Font not found at !FONT! – no text overlays.
)
set "FILTER=!FILTER!!OVERLAY!"

REM --- Cleanup previous run ---
if exist shot_*.png del /q shot_*.png 2>nul

echo [1/3] Detecting shot changes and extracting keyframes...

ffmpeg -loglevel warning -i "%INPUT%" ^
  -vf "!FILTER!" ^
  -fps_mode vfr ^
  "shot_%%03d.png"

if %errorlevel% neq 0 (
    echo ERROR: FFmpeg failed.
    pause
    exit /b 1
)

REM --- Count frames ---
set "shotCount=0"
for %%f in (shot_*.png) do set /a shotCount+=1

if !shotCount! equ 0 (
    echo No shot changes detected – nothing to montage.
    pause
    exit /b 1
)
echo   Found !shotCount! frames.

REM --- Adjust columns ---
if !shotCount! lss !COLUMNS_REQ! (
    set "COLUMNS_FINAL=!shotCount!"
    echo   (Requested !COLUMNS_REQ! columns, but only !shotCount! frames – reduced to !shotCount!)
) else (
    set "COLUMNS_FINAL=!COLUMNS_REQ!"
)

REM --- Output filename ---
for %%F in ("%INPUT%") do set "BASENAME=%%~nF"
set "OUTPUT_GRID=!BASENAME!_grid_%THRESHOLD%_!COLUMNS_FINAL!.png"

echo.
echo [2/3] Creating grid (!COLUMNS_FINAL! columns, 4px spacing)...
echo   Output file: !OUTPUT_GRID!

%MAGICK_CMD% shot_*.png ^
  -background black ^
  -geometry +4+4 ^
  -tile !COLUMNS_FINAL!x ^
  "!OUTPUT_GRID!"

if %errorlevel% neq 0 (
    echo ERROR: Montage failed.
    pause
    exit /b 1
)
echo   Grid successfully saved.

REM --- Cleanup ---
del /q shot_*.png 2>nul
echo   Temporary frames deleted.

echo.
echo [3/3] Done.
pause
endlocal
exit /b 0
