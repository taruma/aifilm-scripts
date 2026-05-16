@echo off
setlocal enabledelayedexpansion

echo.
echo ===============================================
echo   Label Scenes Video ^(verification render^)
echo ===============================================

REM --- Default settings ---
REM We use forward slashes and escape the colon for FFmpeg filter files
set "FONT=C\:/Windows/Fonts/arial.ttf"
set "DEFAULT_SUFFIX=verified"

REM --- Check arguments ---
if "%~2"=="" (
    echo Usage: %~nx0 [input_video] [csv_file] [optional_suffix]
    echo   Example: %~nx0 SH054.mp4 SH054-Scenes.csv review
    pause
    exit /b 1
)

set "INPUT=%~1"
set "CSV_FILE=%~2"
set "SUFFIX=%~3"

if "%SUFFIX%"=="" set "SUFFIX=%DEFAULT_SUFFIX%"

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

echo Input Video : %INPUT%
echo CSV File    : %CSV_FILE%
echo Suffix      : %SUFFIX%
echo.

REM --- Tool check ---
where ffmpeg >nul 2>&1
if %errorlevel% neq 0 (
    echo ERROR: ffmpeg not found in PATH.
    pause
    exit /b 1
)

REM --- Build Output Filename ---
for %%F in ("%INPUT%") do set "BASENAME=%%~nF"
for %%F in ("%INPUT%") do set "EXTENSION=%%~xF"
set "OUTPUT_FILE=!BASENAME!_%SUFFIX%!EXTENSION!"

REM --- Initialize Filter Script ---
set "FILTER_FILE=temp_filter_script.txt"
if exist "%FILTER_FILE%" del /q "%FILTER_FILE%"

echo [1/3] Parsing CSV and generating timeline instructions...

set "sceneCount=0"

REM Loop through CSV. Skip 2 header lines.
REM Token 1 = Scene Number, Token 4 = Start Time, Token 7 = End Time
for /F "usebackq skip=2 tokens=1,4,7 delims=," %%A in ("%CSV_FILE%") do (
    set "SCENE_NUM=%%A"
    set "START_SEC=%%B"
    set "END_SEC=%%C"
    
    REM We assign the strings to variables first. The quotes protect the parentheses 
    REM from prematurely breaking the Batch FOR loop.
    set "FILTER_LINE1=drawtext=fontfile='%FONT%':text='Scene \: !SCENE_NUM!':x=20:y=20:fontsize=0.04*h:fontcolor=white:box=1:boxcolor=black@0.6:enable='between(t,!START_SEC!,!END_SEC!)',"
    set "FILTER_LINE2=drawtext=fontfile='%FONT%':text='!SCENE_NUM!':x=(w-tw)/2:y=h-th-40:fontsize=0.15*h:fontcolor=yellow:box=1:boxcolor=black@0.6:enable='between(t,!START_SEC!,!END_SEC!)',"
    
    REM Safely echo the variables directly into the text file
    echo !FILTER_LINE1!>>"%FILTER_FILE%"
    echo !FILTER_LINE2!>>"%FILTER_FILE%"
    
    set /a sceneCount+=1
)

if !sceneCount! equ 0 (
    echo ERROR: No scenes found. Check CSV format.
    if exist "%FILTER_FILE%" del /q "%FILTER_FILE%"
    pause
    exit /b 1
)

echo   Successfully mapped !sceneCount! scenes to timeline.

REM Close the filter chain safely with a null filter to absorb the last comma
echo null>>"%FILTER_FILE%"

echo.
echo [2/3] Rendering verification video...
echo   This requires re-encoding the video. Please wait...
echo.

REM Run FFmpeg using the text file as the filter complex script.
ffmpeg -y -i "%INPUT%" -filter_complex_script "%FILTER_FILE%" -c:v libx264 -preset fast -crf 23 -c:a copy "%OUTPUT_FILE%"

if %errorlevel% neq 0 (
    echo.
    echo ERROR: FFmpeg rendering failed.
    pause
    exit /b 1
)

echo.
echo [3/3] Cleaning up temporary files...
if exist "%FILTER_FILE%" del /q "%FILTER_FILE%"

echo.
echo SUCCESS: Saved as "%OUTPUT_FILE%"
pause
endlocal
exit /b 0
