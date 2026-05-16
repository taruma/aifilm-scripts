# AI Film Scripts

A collection of Windows-based batch scripts designed to automate technical tasks within AI filmmaking workflows. These utilities focus on scene analysis, keyframe extraction, and visual verification, facilitating the management of video assets during AI-assisted production.

This repository serves as a personal, experimental toolkit. The scripts are intended to be used as standalone utilities that can be dropped into a project directory and modified to suit specific requirements.

---

## 📋 Table of Contents
- [Prerequisites](#-prerequisites)
- [Scripts Overview](#-scripts-overview)
  - [1. build_scene_grid.bat](#1-build_scene_gridbat)
  - [2. build_grid_from_csv.bat](#2-build_grid_from_csvbat)
  - [3. label_scenes_video.bat](#3-label_scenes_videobat)
- [Workflow Integration](#-workflow-integration)

---

## 🚀 Prerequisites

The following tools must be installed and accessible via your system `PATH`:

*   **[FFmpeg](https://ffmpeg.org/)**: Used for video processing, filtering, and frame extraction.
*   **[ImageMagick](https://imagemagick.org/)**: Specifically the `montage` tool for generating contact sheets.
*   **[PySceneDetect](https://www.scenedetect.com/)**: Required for generating accurate scene boundary data (CSV).

---

## 🛠️ Scripts Overview

### 1. `build_scene_grid.bat`
Generates a visual contact sheet of keyframes using FFmpeg's internal scene detection filters. This provides a quick overview of a video's progression without requiring external analysis.

*   **Usage**: `build_scene_grid.bat <input_video> [threshold] [columns]`
*   **Example**: `build_scene_grid.bat trailer.mp4 0.3 5`
*   **Note**: The `threshold` (typically 0.1 to 0.5) controls detection sensitivity. For more precise control or complex edits, use the `PySceneDetect` workflow below.

### 2. `build_grid_from_csv.bat`
Extracts specific frames based on timecode data from a `PySceneDetect` CSV and compiles them into a grid. This is the recommended approach for precise, scene-by-scene documentation.

*   **Usage**: `build_grid_from_csv.bat <input_video> <csv_file> [columns]`
*   **Workflow**:
    1. Run SceneDetect: `scenedetect -i input.mp4 detect-adaptive -t 1.1 list-scenes`
    2. Run Script: `build_grid_from_csv.bat input.mp4 input-Scenes.csv 4`

### 3. `label_scenes_video.bat`
Renders a verification video with scene numbers and timecodes burned directly onto the frames. This is used to audit scene detection results and align them with AI generation prompts.

*   **Usage**: `label_scenes_video.bat <input_video> <csv_file> [suffix]`
*   **Example**: `label_scenes_video.bat SH054.mp4 SH054-Scenes.csv review`
*   **Note**: This script specifically requires the `list-scenes` CSV output from `PySceneDetect`.

---

## 💡 Workflow Integration

For consistent results in AI filmmaking production:

1.  **Scene Analysis**: Use `PySceneDetect` with adaptive detection to generate a scene list:
    `scenedetect -i video.mp4 detect-adaptive -t 1.1 list-scenes`
2.  **Calibration**: Experiment with the threshold (`-t`) to align the total scene count with your input prompts or storyboard requirements.
3.  **Visualization**: Use the scripts to generate visual grids or labeled videos to verify segments before proceeding with AI processing.

> [!NOTE]
> These scripts are optimized for **Windows** (.bat). For use on other platforms, the logic should be ported to Bash or Python.
