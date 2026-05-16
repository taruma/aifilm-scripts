@echo off
setlocal enabledelayedexpansion

echo ===============================================
echo   Scene detect grid builder CSV
echo ===============================================

set "COLUMNS_REQ=3"

if "%~1"=="" (
    echo Usage: %~nx0 video.mp4 scenes.csv [columns]
    echo   Example: %~nx0 myclip.mp4 myclip-Scenes.csv 8
    pause
    exit /b 1
)
if "%~2"=="" (
    echo ERROR: Missing CSV file (second argument).
    echo   Usage: %~nx0 video.mp4 scenes.csv [columns]
    pause
    exit /b 1
)

set "INPUT=%~1"
set "CSV=%~2"
if not exist "%INPUT%" (
    echo ERROR: Video file "%INPUT%" not found.
    pause
    exit /b 1
)
if not exist "%CSV%" (
    echo ERROR: CSV file "%CSV%" not found.
    pause
    exit /b 1
)

if not "%~3"=="" set "COLUMNS_REQ=%~3"

echo Input        : %INPUT%
echo CSV          : %CSV%
echo Max columns : %COLUMNS_REQ%

REM Tool checks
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

REM Cleanup old frames
if exist shot_*.png del /q shot_*.png 2>nul

echo.
echo [1/3] Extracting scene start frames from CSV...

set "shotnum=0"

for /f "usebackq skip=2 tokens=1,3 delims=," %%a in ("%CSV%") do (
    set "scn=%%a"
    set "tcode=%%b"
    set "tcode=!tcode:"=!"
    set "firstchar=!scn:~0,1!"
    for /f "delims=0123456789" %%z in ("!firstchar!") do set "notdigit=%%z"
    if "!notdigit!"=="" (
        set /a shotnum+=1
        set /a idx=10000+!shotnum!
        set "idx=!idx:~-4!"
        echo   Scene !shotnum! : timecode !tcode!

        REM Extract one frame at the given timecode, no overlays
        ffmpeg -loglevel warning -ss "!tcode!" -i "%INPUT%" -frames:v 1 "shot_!idx!.png" >nul 2>&1
    )
)

if %shotnum% equ 0 (
    echo No valid scenes found in CSV.
    pause
    exit /b 1
)
echo   Extracted %shotnum% frames.

REM Count frames
set "frameCnt=0"
for %%f in (shot_*.png) do set /a frameCnt+=1
echo   Verified %frameCnt% frame files.

REM Adjust columns
if %frameCnt% lss %COLUMNS_REQ% (
    set "COLUMNS_FINAL=!frameCnt!"
    echo   (Not enough frames - reducing columns to !frameCnt!)
) else (
    set "COLUMNS_FINAL=!COLUMNS_REQ!"
)

REM Output filename
for %%F in ("%INPUT%") do set "BASENAME=%%~nF"
set "OUTPUT_GRID=!BASENAME!_scenedetect_grid_!COLUMNS_FINAL!.png"

echo.
echo [2/3] Creating grid (!COLUMNS_FINAL! columns, 4px spacing)...
echo   Output file: !OUTPUT_GRID!

%MAGICK_CMD% shot_*.png -background black -geometry +4+4 -tile !COLUMNS_FINAL!x "!OUTPUT_GRID!"

if %errorlevel% neq 0 (
    echo ERROR: Montage failed.
    pause
    exit /b 1
)
echo   Grid successfully saved.

REM Cleanup
del /q shot_*.png 2>nul
echo   Temporary frames deleted.

echo.
echo [3/3] Done.
pause
endlocal
exit /b 0
