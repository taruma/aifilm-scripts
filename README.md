# AI Film Scripts

A collection of Windows-based batch scripts developed to streamline technical evaluation within AI filmmaking workflows. These utilities focus on scene analysis and visual verification, helping filmmakers evaluate prompt adherence and understand how effectively AI models follow input instructions.

This repository is a personal space for sharing scripts used in experimental workflows. They are designed as "drop-in" utilities for auditing model outputs and refining prompting techniques, rather than for direct production use.

---

## 📋 Table of Contents
- [Prerequisites](#-prerequisites)
- [Scripts Overview](#-scripts-overview)
  - [1. build_scene_grid.bat](#1-build_scene_gridbat)
  - [2. build_grid_from_csv.bat](#2-build_grid_from_csvbat)
  - [3. label_scenes_video.bat](#3-label_scenes_videobat)
- [Evaluation Workflow](#-evaluation-workflow)

---

## 🚀 Prerequisites

The following tools must be installed and accessible via your system `PATH`:

*   **[FFmpeg](https://ffmpeg.org/)**: Used for video processing, filtering, and frame extraction.
*   **[ImageMagick](https://imagemagick.org/)**: Specifically the `montage` tool for generating contact sheets.
*   **[PySceneDetect](https://www.scenedetect.com/)**: Required for generating accurate scene boundary data (CSV).

---

## 🛠️ Scripts Overview

### 1. `build_scene_grid.bat`
Generates a visual contact sheet of keyframes using FFmpeg's internal scene detection filters. This provides a quick visual summary of a video's progression to help identify where a model might have drifted from the input instructions.

*   **Usage**: `build_scene_grid.bat <input_video> [threshold] [columns]`
*   **Example**: `build_scene_grid.bat trailer.mp4 0.3 5`
*   **Note**: The `threshold` (typically 0.1 to 0.5) controls detection sensitivity. For more precise control or complex edits, use the `PySceneDetect` workflow below.

### 2. `build_grid_from_csv.bat`
Extracts specific frames based on timecode data from a `PySceneDetect` CSV and compiles them into a grid. This is the recommended approach for detailed evaluation of scene-by-scene prompt adherence.

*   **Usage**: `build_grid_from_csv.bat <input_video> <csv_file> [columns]`
*   **Workflow**:
    1. Run SceneDetect: `scenedetect -i input.mp4 detect-adaptive -t 1.1 list-scenes`
    2. Run Script: `build_grid_from_csv.bat input.mp4 input-Scenes.csv 4`

### 3. `label_scenes_video.bat`
Renders a verification video with scene numbers and timecodes burned directly onto the frames. This is used to evaluate prompt adherence by auditing how well the AI-generated scenes align with the intended narrative or prompting structure.

*   **Usage**: `label_scenes_video.bat <input_video> <csv_file> [suffix]`
*   **Example**: `label_scenes_video.bat SH054.mp4 SH054-Scenes.csv review`
*   **Note**: This script specifically requires the `list-scenes` CSV output from `PySceneDetect`.

---

## 💡 Evaluation Workflow

For evaluating prompt adherence and understanding model behavior:

1.  **Scene Analysis**: Use `PySceneDetect` with adaptive detection to generate a scene list:
    `scenedetect -i video.mp4 detect-adaptive -t 1.1 list-scenes`
2.  **Calibration**: Experiment with the threshold (`-t`) to align the total scene count with your input prompts or storyboard requirements.
3.  **Visualization**: Use the scripts to generate visual grids or labeled videos to audit the output and analyze how well the model followed the intended structure.

> [!NOTE]
> These scripts are optimized for **Windows** (.bat). For use on other platforms, the logic should be ported to Bash or Python.
