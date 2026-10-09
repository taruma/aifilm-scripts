@echo off
setlocal DisableDelayedExpansion

:: ============================================================
::   AI Film Tools: Convert to CFR 24fps (Conform Video)
:: ============================================================
:: Conforms variable frame rate (VFR) or non-standard frame rate
:: video to Constant Frame Rate (CFR) at 24.000 fps.
:: Uses near-lossless x264 (CRF 1) to preserve visual quality
:: for scene analysis, frame extraction, and NLE timeline editing.
:: ============================================================

:: --- Configuration Defaults ---
set "TARGET_FPS=24"
set "CRF_VAL=1"
set "PRESET_VAL=slow"
set "PIX_FMT_VAL=yuv420p"

echo.
echo ============================================================
echo   AI Film Tools: Video Conform to CFR 24fps
echo ============================================================

:: --- Check Help Flags ---
if "%~1"=="/?" goto show_usage
if "%~1"=="-h" goto show_usage
if "%~1"=="--help" goto show_usage

:: --- Check Prerequisites ---
where ffmpeg >nul 2>&1
if %errorlevel% neq 0 (
    echo.
    echo [ERROR] FFmpeg was not found in your system PATH.
    echo Please install FFmpeg and ensure it is accessible from the command line.
    echo Download: https://ffmpeg.org/download.html
    echo.
    pause
    exit /b 1
)

:: --- Check Arguments ---
if "%~1"=="" goto show_usage

:: --- Initialize Counters ---
set /a TOTAL_COUNT=0
set /a SUCCESS_COUNT=0
set /a FAILED_COUNT=0
set /a SKIPPED_COUNT=0

:: --- Process All Passed Files (CLI or Drag-and-Drop) ---
:process_loop
if "%~1"=="" goto finish

call :process_single_file "%~1"
shift
goto process_loop

:: ============================================================
:: Subroutine: Process a Single Video File
:: ============================================================
:process_single_file
set /a TOTAL_COUNT+=1
set "INPUT_FILE=%~f1"

echo.
echo ------------------------------------------------------------
echo [%TOTAL_COUNT%] Processing: "%~nx1"
echo ------------------------------------------------------------

:: Verify input file exists
if not exist "%INPUT_FILE%" (
    echo [ERROR] File does not exist: "%INPUT_FILE%"
    set /a SKIPPED_COUNT+=1
    exit /b 1
)

:: Skip if the argument is a directory
for %%I in ("%INPUT_FILE%") do set "ITEM_ATTR=%%~aI"
if defined ITEM_ATTR if "%ITEM_ATTR:~0,1%"=="d" (
    echo [WARN] Skipping directory: "%INPUT_FILE%"
    set /a SKIPPED_COUNT+=1
    exit /b 1
)

:: Determine safe output extension (WebM containers do not support H.264)
set "TARGET_EXT=%~x1"
if /i "%~x1"==".webm" set "TARGET_EXT=.mp4"

:: Construct output filename: <same_directory>\<filename>_24fps<extension>
set "OUTPUT_FILE=%~dp1%~n1_24fps%TARGET_EXT%"

:: Prevent overwriting the exact same file
if /i "%INPUT_FILE%"=="%OUTPUT_FILE%" (
    echo [ERROR] Input and output file paths are identical!
    echo         Cannot overwrite the source file with itself.
    set /a SKIPPED_COUNT+=1
    exit /b 1
)

echo   Source : "%INPUT_FILE%"
echo   Output : "%OUTPUT_FILE%"
echo   Target : %TARGET_FPS% fps (CFR), CRF %CRF_VAL%, %PRESET_VAL% preset
echo.

if exist "%OUTPUT_FILE%" (
    echo   [INFO] Destination file exists and will be overwritten.
)

:: Primary attempt: Fast direct audio stream copy (-c:a copy)
ffmpeg -hide_banner -v warning -stats -i "%INPUT_FILE%" -map 0:v:0 -map 0:a? -vf "fps=%TARGET_FPS%" -fps_mode cfr -c:v libx264 -crf %CRF_VAL% -preset %PRESET_VAL% -pix_fmt %PIX_FMT_VAL% -c:a copy -y "%OUTPUT_FILE%"
if %errorlevel% equ 0 goto encode_success

:: Fallback attempt: Re-encode audio to high-quality AAC if copy failed
echo.
echo   [WARN] Direct audio stream copy failed for this container.
echo   [INFO] Retrying with high-fidelity AAC audio encoding (320k)...
ffmpeg -hide_banner -v warning -stats -i "%INPUT_FILE%" -map 0:v:0 -map 0:a? -vf "fps=%TARGET_FPS%" -fps_mode cfr -c:v libx264 -crf %CRF_VAL% -preset %PRESET_VAL% -pix_fmt %PIX_FMT_VAL% -c:a aac -b:a 320k -y "%OUTPUT_FILE%"
if %errorlevel% equ 0 goto encode_success

:: Both attempts failed
echo.
echo   [ERROR] FFmpeg failed to convert "%~nx1".
set /a FAILED_COUNT+=1
exit /b 1

:encode_success
echo.
echo   [SUCCESS] Successfully converted: "%~nx1"
set /a SUCCESS_COUNT+=1
exit /b 0

:: ============================================================
:: Usage Guide
:: ============================================================
:show_usage
echo.
echo Usage:
echo   1. Drag and Drop:
echo      Select one or more video files in Windows Explorer
echo      and drop them directly onto this batch script.
echo.
echo   2. Command Line:
echo      %~nx0 "C:\path\to\clip1.mp4" ["C:\path\to\clip2.mp4" ...]
echo.
echo Output:
echo   Saves each file with '_24fps' suffix in the source directory.
echo.
pause
exit /b 1

:: ============================================================
:: Finish & Batch Summary
:: ============================================================
:finish
echo.
echo ============================================================
echo   Conversion Complete Summary
echo ============================================================
echo   Total Files Checked   : %TOTAL_COUNT%
echo   Successfully Converted: %SUCCESS_COUNT%
echo   Failed                : %FAILED_COUNT%
echo   Skipped               : %SKIPPED_COUNT%
echo ============================================================
echo.
pause
endlocal
exit /b 0
