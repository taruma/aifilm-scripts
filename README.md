# AI Film Scripts

A collection of Windows-based batch scripts developed to streamline technical evaluation within AI filmmaking workflows. These utilities focus on scene analysis and visual verification, helping filmmakers evaluate prompt adherence and understand how effectively AI models follow input instructions.

This repository is a personal space for sharing scripts used in experimental workflows. They are designed as "drop-in" utilities for auditing model outputs and refining prompting techniques, rather than for direct production use.

---

## 📋 Table of Contents
- [Prerequisites](#-prerequisites)
- [Scripts Overview](#-scripts-overview)
  - [1. build_contact.bat](#1-build_contactbat)
  - [2. label_scenes_video.bat](#2-label_scenes_videobat)
  - [3. convert_cfr24.bat](#3-convert_cfr24bat)
- [Evaluation Workflow](#-evaluation-workflow)

---

## 🚀 Prerequisites

The following tools must be installed and accessible via your system `PATH`:

*   **[FFmpeg](https://ffmpeg.org/)**: Used for video processing, filtering, and frame extraction.
*   **[ImageMagick](https://imagemagick.org/)**: Specifically the `montage` tool for generating contact sheets.
*   **[PySceneDetect](https://www.scenedetect.com/)**: Required for generating accurate scene boundary data (CSV).

---

## 🛠️ Scripts Overview

### 1. `build_contact.bat`
Generates a visual contact sheet by extracting the **middle frame** of each scene (from a `PySceneDetect` CSV) and stitching them into a grid. This is the all-in-one replacement for the older `build_mid_grid.bat`, `build_scene_grid.bat`, and `build_grid_from_csv.bat` (now archived).

*   **Usage**: `build_contact.bat <input_video> <csv_file> [columns] [max_rows] [compress] [keep]`
*   **Arguments**:
    *   `input_video` — video file to extract frames from
    *   `csv_file` — `PySceneDetect` CSV with scene boundary data
    *   `columns` — number of columns in the grid *(default: 3)*
    *   `max_rows` — maximum rows per grid sheet; splits into multiple parts if exceeded *(default: unlimited)*
    *   `compress` — any value enables a 2K compressed preview and skips the high-res master grid
    *   `keep` — any value preserves individual shot PNGs after grid generation
*   **Example**: `build_contact.bat SH079.mp4 SH079-Scenes.csv 4 3 comp keep`
*   **Behind the scenes**: Uses an embedded **PowerShell** script for single-pass FFmpeg extraction with precise mid-frame calculation. Scene numbers and timestamps are burned onto each frame via `drawtext`. Grids are assembled with **ImageMagick**.
*   **Workflow**:
    1.  Run SceneDetect: `scenedetect -i input.mp4 detect-adaptive -t 1.1 list-scenes`
    2.  Run Script: `build_contact.bat input.mp4 input-Scenes.csv 4`

> ℹ️ This script supersedes `build_mid_grid.bat`, `build_scene_grid.bat`, and `build_grid_from_csv.bat`, which are now archived in this repository.

### 2. `label_scenes_video.bat`
Renders a verification video with scene numbers and timecodes burned directly onto the frames. This is used to evaluate prompt adherence by auditing how well the AI-generated scenes align with the intended narrative or prompting structure.

*   **Usage**: `label_scenes_video.bat <input_video> <csv_file> [suffix]`
*   **Example**: `label_scenes_video.bat SH054.mp4 SH054-Scenes.csv review`
*   **Note**: This script specifically requires the `list-scenes` CSV output from `PySceneDetect`.

### 3. `convert_cfr24.bat`
Conforms video files to Constant Frame Rate (CFR) at 24.000 fps using near-lossless H.264 encoding (`CRF 1`). AI video generators (Runway, Kling, Luma, Pika, Sora, etc.) frequently produce Variable Frame Rate (VFR) outputs or odd frame rates, which can cause audio desync, timeline stuttering in NLEs (Premiere, DaVinci Resolve), and inaccurate frame extraction in scene detection tools.

*   **Usage**: `convert_cfr24.bat <input_video_1> [input_video_2 ...]` (or drag and drop files onto the script)
*   **Features**:
    *   Forces Constant Frame Rate (CFR) at 24 fps (`-vf "fps=24" -fps_mode cfr`)
    *   Preserves mastering visual quality (`-c:v libx264 -crf 1 -preset slow -pix_fmt yuv420p`)
    *   Lossless audio pass-through with automatic high-fidelity AAC fallback
    *   Supports single or multiple video drag-and-drop directly in Windows Explorer
*   **Example**: `convert_cfr24.bat clip_01.mp4 clip_02.mp4`

---

## 💡 Evaluation Workflow

For evaluating prompt adherence and understanding model behavior:

1.  **Scene Analysis**: Use `PySceneDetect` with adaptive detection to generate a scene list:
    `scenedetect -i video.mp4 detect-adaptive -t 1.1 list-scenes`
2.  **Calibration**: Experiment with the threshold (`-t`) to align the total scene count with your input prompts or storyboard requirements.
3.  **Visualization**: Use the scripts to generate visual grids (`build_contact.bat`) or labeled videos (`label_scenes_video.bat`) to audit the output and analyze how well the model followed the intended structure.

> [!NOTE]
> These scripts are optimized for **Windows** (.bat). For use on other platforms, the logic should be ported to Bash or Python.
