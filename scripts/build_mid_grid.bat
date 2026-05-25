<# :
@echo off
setlocal

REM Check arguments
if "%~2"=="" (
    echo Usage: %~nx0 [input_video] [csv_file] [columns]
    echo   Example: %~nx0 SH079.mp4 SH079-Scenes.csv 4
    pause
    exit /b 1
)

REM Pass control to PowerShell securely using the exact same file
powershell -NoProfile -ExecutionPolicy Bypass -Command ". ([ScriptBlock]::Create((Get-Content -LiteralPath '%~f0' -Raw)))" -VideoFile "%~1" -CsvFile "%~2" -Cols "%~3"

pause
exit /b %errorlevel%
#>

param(
    [string]$VideoFile,
    [string]$CsvFile,
    [string]$Cols
)

# ====================================================================
# POWERSHELL LOGIC STARTS HERE
# ====================================================================

$ColumnsReq = if ([string]::IsNullOrWhiteSpace($Cols)) { 3 } else { [int]$Cols }
$FontPath = "C:/Windows/Fonts/arial.ttf"

Write-Host "`n==============================================="
Write-Host "  PowerShell-Driven Scene Grid Builder"
Write-Host "==============================================="
Write-Host "`nVideo File : $VideoFile"
Write-Host "CSV File   : $CsvFile"
Write-Host "Columns    : $ColumnsReq`n"

# Verify Files
if (-not (Test-Path $VideoFile)) { Write-Host "ERROR: Video not found!" -ForegroundColor Red; exit 1 }
if (-not (Test-Path $CsvFile)) { Write-Host "ERROR: CSV not found!" -ForegroundColor Red; exit 1 }

# Font handling (Escape colons for FFmpeg)
$FontEsc = ""
if (Test-Path $FontPath) {
    $FontEsc = $FontPath -replace ':', '\:'
    Write-Host "[OK] Font located. Text overlays will be applied."
} else {
    Write-Host "[WARNING] Font not found. Text overlays disabled." -ForegroundColor Yellow
}

# Cleanup previous interrupted runs
Get-ChildItem -Filter "shot_*.png" | Remove-Item -ErrorAction SilentlyContinue

Write-Host "`n[1/3] Parsing CSV and extracting exact middle frames..."

# Read CSV, find the actual header row (bypassing PySceneDetect's top row)
$lines = Get-Content $CsvFile
$headerIdx = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match "^Scene Number") {
        $headerIdx = $i
        break
    }
}

if ($headerIdx -eq -1) {
    Write-Host "ERROR: Could not find 'Scene Number' headers in the CSV." -ForegroundColor Red
    exit 1
}

# Convert table to native PowerShell objects (ignoring empty lines that broke the Batch script)
$csvData = $lines[$headerIdx..($lines.Count-1)] | Where-Object { $_.Trim() -ne "" } | ConvertFrom-Csv

$shotCount = 0

foreach ($row in $csvData) {
    $sceneNumStr = $row.'Scene Number'
    if ([string]::IsNullOrWhiteSpace($sceneNumStr)) { continue }

    # Parse data safely
    $sceneNum = [int]$sceneNumStr
    $startFrm = [int]$row.'Start Frame'
    $endFrm   = [int]$row.'End Frame'

    $scenePad = "{0:D3}" -f $sceneNum
    
    # Calculate exact middle frame. (FFmpeg frame count starts at 0, so we minus 1)
    $midFrame = [math]::Floor(($startFrm + $endFrm) / 2) - 1

    # Build the complex FFmpeg filter dynamically
    if ($FontEsc -ne "") {
        $filter = "select='eq(n\,{0})',drawtext=fontfile='{1}':text='{2}':x=10:y=10:fontsize=0.1*h:fontcolor=white:box=1:boxcolor=black@0.5,drawtext=fontfile='{1}':text='%{{pts\:hms}}':x=W-tw-10:y=H-th-10:fontsize=0.08*h:fontcolor=white:box=1:boxcolor=black@0.5" -f $midFrame, $FontEsc, $sceneNum
    } else {
        $filter = "select='eq(n\,{0})'" -f $midFrame
    }

    Write-Host "  Extracting Scene $sceneNum (Target Frame: $midFrame)"

    $outName = "shot_${scenePad}.png"

    # Execute FFmpeg safely using an argument array
    $ffmpegArgs = @("-loglevel", "error", "-i", $VideoFile, "-vf", $filter, "-vframes", "1", "-y", $outName)
    & ffmpeg @ffmpegArgs

    if (Test-Path $outName) {
        $shotCount++
    }
}

if ($shotCount -eq 0) {
    Write-Host "ERROR: No frames extracted." -ForegroundColor Red
    exit 1
}

Write-Host "  Successfully extracted $shotCount frames."

# Calculate Grid Columns
$ColumnsFinal = if ($shotCount -lt $ColumnsReq) { $shotCount } else { $ColumnsReq }

$baseName = [System.IO.Path]::GetFileNameWithoutExtension($VideoFile)
$outputGrid = "${baseName}_MidFrameGrid_${ColumnsFinal}cols.png"

Write-Host "`n[2/3] Stitching frames into a contact sheet..."
Write-Host "  Output file: $outputGrid"

# Check for ImageMagick (magick vs montage command)
$magickCmd = "magick"
if (-not (Get-Command "magick" -ErrorAction SilentlyContinue)) {
    if (Get-Command "montage" -ErrorAction SilentlyContinue) {
        $magickCmd = "montage"
    } else {
        Write-Host "ERROR: ImageMagick not found in PATH." -ForegroundColor Red
        exit 1
    }
}

# Execute ImageMagick
if ($magickCmd -eq "magick") {
    & magick montage shot_*.png -background black -geometry +4+4 -tile "${ColumnsFinal}x" $outputGrid
} else {
    & montage shot_*.png -background black -geometry +4+4 -tile "${ColumnsFinal}x" $outputGrid
}

if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Grid stitching failed." -ForegroundColor Red
    exit 1
}
Write-Host "  Grid successfully saved."

Write-Host "`n[3/3] Cleaning up temporary assets..."
Get-ChildItem -Filter "shot_*.png" | Remove-Item -ErrorAction SilentlyContinue

Write-Host "  Done!"
