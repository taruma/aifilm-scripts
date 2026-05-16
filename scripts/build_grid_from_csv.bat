@echo off
setlocal enabledelayedexpansion

echo.
echo ===============================================
echo   Build Scene Grid from CSV
echo ===============================================

REM --- Default settings ---
set "COLUMNS_REQ=3"
set "FONT=C:/Windows/Fonts/arial.ttf"

REM --- Check arguments ---
if "%~2"=="" (
    echo Usage: %~nx0 [input_video] [csv_file] [columns]
    echo   Example: %~nx0 SH054.mp4 SH054-Scenes.csv 4
    pause
    exit /b 1
)

set "INPUT=%~1"
set "CSV_FILE=%~2"

if not exist "%INPUT%" (
    echo ERROR: Video file "%INPUT%" not found!
    pause
    exit /b 1
)
if not exist "%CSV_FILE%" (
    echo ERROR: CSV file "%CSV_FILE%" not found!
    pause
    exit /b 1
)

if not "%~3"=="" set "COLUMNS_REQ=%~3"

echo.
echo Video File : %INPUT%
echo CSV File   : %CSV_FILE%
echo Columns    : %COLUMNS_REQ%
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

REM --- Setup Font Escaping ---
if exist "%FONT%" (
    set "FONT_ESC=!FONT::=\:!"
    echo [OK] Font located. Text overlays will be applied.
) else (
    set "FONT_ESC="
    echo [WARNING] Font not found at %FONT%. Text overlays disabled.
)

REM --- Cleanup previous run ---
if exist shot_*.png del /q shot_*.png 2>nul

echo.
echo [1/3] Parsing CSV and extracting scene frames...

set "shotCount=0"

REM Parse the CSV. Skip first 2 lines (headers). Delimiter is comma.
REM Token 1 = Scene Number, Token 3 = Start Timecode
for /F "usebackq skip=2 tokens=1,3 delims=," %%A in ("%CSV_FILE%") do (
    set "SCENE_NUM=%%A"
    set "TIMECODE=%%B"
    
    REM Pad scene number with leading zeros for proper alphabetical sorting (e.g., 001, 002)
    set "SCENE_PAD=000!SCENE_NUM!"
    set "SCENE_PAD=!SCENE_PAD:~-3!"
    
    REM Escape colons in the timecode for FFmpeg's drawtext filter (00:00:00 -> 00\:00\:00)
    set "TC_ESC=!TIMECODE::=\:!"
    
    REM Build overlay string dynamically
    if not "!FONT_ESC!"=="" (
        set "OVERLAY=drawtext=fontfile='!FONT_ESC!':text='!SCENE_NUM!':x=10:y=10:fontsize=0.1*h:fontcolor=white:box=1:boxcolor=black@0.5,drawtext=fontfile='!FONT_ESC!':text='!TC_ESC!':x=W-tw-10:y=H-th-10:fontsize=0.08*h:fontcolor=white:box=1:boxcolor=black@0.5"
    ) else (
        set "OVERLAY=null"
    )

    echo   Extracting Scene !SCENE_NUM! at !TIMECODE!...
    
    REM Fast seek to the exact timecode and extract a single frame
    ffmpeg -loglevel error -ss !TIMECODE! -i "%INPUT%" -vframes 1 -vf "!OVERLAY!" -y "shot_!SCENE_PAD!.png"
    
    if exist "shot_!SCENE_PAD!.png" (
        set /a shotCount+=1
    )
)

if !shotCount! equ 0 (
    echo ERROR: No valid frames were extracted. Check your CSV format.
    pause
    exit /b 1
)

echo   Successfully extracted !shotCount! frames.

REM --- Adjust columns ---
if !shotCount! lss !COLUMNS_REQ! (
    set "COLUMNS_FINAL=!shotCount!"
    echo   Requested !COLUMNS_REQ! columns, but only !shotCount! frames exist. Auto-adjusting to !shotCount! columns.
) else (
    set "COLUMNS_FINAL=!COLUMNS_REQ!"
)

REM --- Output filename ---
for %%F in ("%INPUT%") do set "BASENAME=%%~nF"
set "OUTPUT_GRID=!BASENAME!_Scenegrid_!COLUMNS_FINAL!cols.png"

echo.
echo [2/3] Stitching frames into a contact sheet...
echo   Output file: !OUTPUT_GRID!

%MAGICK_CMD% shot_*.png ^
  -background black ^
  -geometry +4+4 ^
  -tile !COLUMNS_FINAL!x ^
  "!OUTPUT_GRID!"

if %errorlevel% neq 0 (
    echo ERROR: ImageMagick montage failed.
    pause
    exit /b 1
)
echo   Grid successfully saved.

REM --- Cleanup ---
echo.
echo [3/3] Cleaning up temporary assets...
del /q shot_*.png 2>nul

echo   Done!
pause
endlocal
exit /b 0
