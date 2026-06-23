<# :
@echo off
setlocal

REM Check mandatory arguments
if "%~2"=="" (
    echo Usage: %~nx0 [input_video] [csv_file] [columns] [max_rows] [compress] [keep]
    echo   Example: %~nx0 SH079.mp4 SH079-Scenes.csv 4 3 comp
    echo   Use 'keep' as 6th argument to preserve individual shot PNGs.
    pause
    exit /b 1
)

REM Pass arguments via environment variables (no quoting nightmares)
set "BM_VIDEO=%~1"
set "BM_CSV=%~2"
set "BM_COLS=%~3"
set "BM_ROWS=%~4"
set "BM_COMPRESS=%~5"
set "BM_KEEP=%~6"

powershell -NoProfile -ExecutionPolicy Bypass -Command ". ([ScriptBlock]::Create((Get-Content -LiteralPath '%~f0' -Raw)))"

pause
exit /b %errorlevel%
#>

# Read arguments safely from environment variables
$VideoFile = $env:BM_VIDEO
$CsvFile   = $env:BM_CSV
$Cols      = $env:BM_COLS
$Rows      = $env:BM_ROWS
$Compress  = $env:BM_COMPRESS
$KeepShots = -not [string]::IsNullOrWhiteSpace($env:BM_KEEP)

# ====================================================================
# POWERSHELL LOGIC STARTS HERE
# ====================================================================

$ColumnsReq = if ([string]::IsNullOrWhiteSpace($Cols)) { 3 } else { [int]$Cols }
$MaxRows = if ([string]::IsNullOrWhiteSpace($Rows)) { 0 } else { [int]$Rows }
$DoCompress = -not [string]::IsNullOrWhiteSpace($Compress)
$FontPath = "C:/Windows/Fonts/arial.ttf"

# Video base name (without extension) used for grid filenames
$baseName = [System.IO.Path]::GetFileNameWithoutExtension($VideoFile)

# Safe temp prefix – replaces spaces/special chars so FFmpeg's sendcmd file doesn't break
$safeTempName = $baseName -replace ' ', '_' -replace '[^a-zA-Z0-9_\-]', '_'
$tempPrefix = $safeTempName + "_"

Write-Host "`n==============================================="
Write-Host "  PowerShell-Driven Scene Grid Builder"
Write-Host "==============================================="
Write-Host "`nVideo File : $VideoFile"
Write-Host "CSV File   : $CsvFile"
Write-Host "Columns    : $ColumnsReq"

if ($MaxRows -gt 0) {
    Write-Host "Max Rows   : $MaxRows (Split after $($ColumnsReq * $MaxRows) shots)"
} else {
    Write-Host "Max Rows   : Unlimited (Single sheet)"
}

if ($DoCompress) {
    Write-Host "Compression: Enabled (Only compressed 2K preview grid will be generated; master skipped)"
} else {
    Write-Host "Compression: Disabled (High-res master grid only)"
}

if ($KeepShots) {
    Write-Host "Keep Shots : Yes (individual shot PNGs will be preserved)"
} else {
    Write-Host "Keep Shots : No (individual shot PNGs will be deleted after grid generation)"
}
Write-Host ""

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

# Cleanup previous interrupted runs (prefixed patterns)
Get-ChildItem -Filter "${tempPrefix}raw_*.png"         | Remove-Item -ErrorAction SilentlyContinue
Get-ChildItem -Filter "${tempPrefix}sendcmd_temp.txt"  | Remove-Item -ErrorAction SilentlyContinue
if (-not $KeepShots) {
    Get-ChildItem -Filter "${tempPrefix}shot_*.png"    | Remove-Item -ErrorAction SilentlyContinue
}

Write-Host "`n[1/3] Parsing CSV and preparing single-pass extraction..."

# ----- Read CSV and find actual header row (bypass PySceneDetect's top row) -----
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

# Convert to objects (remove empty lines)
$csvData = $lines[$headerIdx..($lines.Count-1)] | Where-Object { $_.Trim() -ne "" } | ConvertFrom-Csv

# ----- Build list of (midFrame, scenePad) pairs and sort by midFrame -----
$sceneFrames = [System.Collections.Generic.List[pscustomobject]]::new()

foreach ($row in $csvData) {
    $sceneNumStr = $row.'Scene Number'
    if ([string]::IsNullOrWhiteSpace($sceneNumStr)) { continue }

    $sceneNum = [int]$sceneNumStr
    $startFrm = [int]$row.'Start Frame'
    $endFrm   = [int]$row.'End Frame'

    $midFrame = [math]::Floor(($startFrm + $endFrm) / 2) - 1
    $scenePad = "{0:D3}" -f $sceneNum

    $sceneFrames.Add([pscustomobject]@{
        MidFrame = $midFrame
        ScenePad = $scenePad
    })
}

# Sort by midFrame (ascending) – required for correct filter order & renaming
$sceneFrames = $sceneFrames | Sort-Object MidFrame

# Separate arrays for easier access later
$targetFrames = $sceneFrames.MidFrame
$sceneNums    = $sceneFrames.ScenePad

if ($targetFrames.Count -eq 0) {
    Write-Host "ERROR: No valid frames found in CSV." -ForegroundColor Red
    exit 1
}

# ----- Build the combined select expression -----
$selectExpr = ($targetFrames | ForEach-Object { "eq(n,$_)" }) -join '+'

# ----- Get video frame rate (once, for sendcmd timing) -----
$fpsLine = & ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of csv=p=0 $VideoFile
$fpsNum, $fpsDen = $fpsLine -split '/'
if ($fpsDen -ne '' -and [int]$fpsDen -ne 0) {
    $fpsDecimal = [double]$fpsNum / [double]$fpsDen
} else {
    $fpsDecimal = [double]$fpsLine
}

# ----- Create the sendcmd file (local, prefixed, safe name) -----
$sendCmdFile = "${tempPrefix}sendcmd_temp.txt"
$sendCmdLines = for ($i=0; $i -lt $targetFrames.Count; $i++) {
    $ts = $targetFrames[$i] / $fpsDecimal
    $txt = $sceneNums[$i]
    "$ts drawtext@scene reinit text='$txt';"
}
$sendCmdLines | Set-Content $sendCmdFile -Encoding ASCII

# ----- Build the filter chain (sendcmd BEFORE drawtext so each frame gets its own text) -----
if ($FontEsc -ne "") {
    $vfFilter = "select='$selectExpr'," +
                "sendcmd=filename=$sendCmdFile," +
                "drawtext@scene=fontfile='$FontEsc':text='':x=10:y=10:fontsize=0.1*h:fontcolor=white:box=1:boxcolor=black@0.5," +
                "drawtext@time=fontfile='$FontEsc':text='%{pts\:hms}':x=W-tw-10:y=H-th-10:fontsize=0.08*h:fontcolor=white:box=1:boxcolor=black@0.5"
} else {
    $vfFilter = "select='$selectExpr'"
}

# ----- Single FFmpeg pass to extract all frames (prefixed raw files) -----
Write-Host "  Extracting all $($targetFrames.Count) middle frames in one pass..."
$ffmpegArgs = @(
    "-loglevel", "error",
    "-i", $VideoFile,
    "-vf", $vfFilter,
    "-vsync", "0",
    "-start_number", "0",
    "${tempPrefix}raw_%03d.png"
)
& ffmpeg @ffmpegArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Single-pass extraction failed." -ForegroundColor Red
    Remove-Item $sendCmdFile -ErrorAction SilentlyContinue
    exit 1
}
Remove-Item $sendCmdFile -ErrorAction SilentlyContinue

# ----- Rename output files to reflect scene numbers -----
# FFmpeg creates raw_001.png, raw_002.png... we rename to shot_<scene>.png
$shotCount = 0
$shotFiles = [System.Collections.Generic.List[string]]::new()

$extractedFiles = Get-ChildItem -Filter "${tempPrefix}raw_???.png" | Sort-Object Name
for ($i = 0; $i -lt $extractedFiles.Count; $i++) {
    $src = $extractedFiles[$i].Name
    $dst = "${tempPrefix}shot_{0}.png" -f $sceneNums[$i]
    Rename-Item $src $dst -ErrorAction Stop
    $shotCount++
    $shotFiles.Add($dst)
}

Write-Host "  Successfully extracted and renamed $shotCount frames."

# ----- Grid generation -----

$ColumnsFinal = if ($shotCount -lt $ColumnsReq) { $shotCount } else { $ColumnsReq }
$GridCapacity = if ($MaxRows -gt 0) { $ColumnsFinal * $MaxRows } else { $shotCount }

Write-Host "`n[2/3] Stitching frames into contact sheet(s)..."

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

# Generate grids in chunks (parts)
$part = 1
for ($i = 0; $i -lt $shotFiles.Count; $i += $GridCapacity) {
    $rangeSize = [math]::Min($GridCapacity, $shotFiles.Count - $i)
    $chunk = $shotFiles.GetRange($i, $rangeSize)

    # Compute actual rows for this part (always at least 1)
    $actualRows = [math]::Ceiling($rangeSize / $ColumnsFinal)
    # Zero-padded part label (p01, p02, …) so parts sort correctly
    $partLabel = "_p{0:D2}" -f $part

    if (-not $DoCompress) {
        # High-Resolution Master Grid
        $outputGrid = "contact_${baseName}_${shotCount}${partLabel}_${ColumnsFinal}x${actualRows}.png"
        Write-Host "  Generating Master Grid: $outputGrid (Shots $($i+1) to $($i + $rangeSize))"

        $montageArgs = @()
        if ($magickCmd -eq "magick") { $montageArgs += "montage" }
        $montageArgs += $chunk
        $montageArgs += @("-background", "black", "-geometry", "+4+4", "-tile", "${ColumnsFinal}x", $outputGrid)
        & $magickCmd @montageArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "ERROR: Grid stitching failed at part $part." -ForegroundColor Red
            exit 1
        }
    }
    else {
        # Compressed Preview Grid (2K)
        $compGrid = "contact_${baseName}_${shotCount}${partLabel}_${ColumnsFinal}x${actualRows}_preview.png"
        $thumbWidth = [math]::Floor(2048 / $ColumnsFinal)
        $compGeometry = "${thumbWidth}x+4+4"

        Write-Host "  Generating Compressed Preview: $compGrid (Shots $($i+1) to $($i + $rangeSize))"

        $compArgs = @()
        if ($magickCmd -eq "magick") { $compArgs += "montage" }
        $compArgs += $chunk
        $compArgs += @("-background", "black", "-geometry", $compGeometry, "-tile", "${ColumnsFinal}x", $compGrid)
        & $magickCmd @compArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "WARNING: Failed to generate compressed preview for part $part." -ForegroundColor Yellow
        }
    }

    $part++
}

Write-Host "  Grid generation successfully completed."

Write-Host "`n[3/3] Cleaning up temporary assets..."
Get-ChildItem -Filter "${tempPrefix}raw_*.png"         | Remove-Item -ErrorAction SilentlyContinue
Get-ChildItem -Filter "${tempPrefix}sendcmd_temp.txt"  | Remove-Item -ErrorAction SilentlyContinue
if (-not $KeepShots) {
    Get-ChildItem -Filter "${tempPrefix}shot_*.png"    | Remove-Item -ErrorAction SilentlyContinue
}

Write-Host "  Done!"
