# WattBar

A lightweight macOS menu bar utility to monitor battery wattage in real-time.

<img src="wattbar_ss.png" alt="WattBar Screenshot" width="300">
<img src="wattbar_ss2.png" alt="WattBar Screenshot" width="300">

## Features

- Displays current power usage in watts
- Shows battery charge level and health
- Calculates remaining battery time when discharging
- Displays battery temperature

## Installation

1. Download the latest release from the [GitHub Releases](https://github.com/yourusername/yourrepo/releases) page.
2. Unzip the `.zip` file.
3. Move `WattBar.app` to your Applications folder.
4. Open the app (macOS may warn about an “unidentified developer” — right-click → Open).

## Usage

- The app lives in your menu bar.
- Click the icon for details or to open a settings window (if implemented).
- To quit, use the menu bar dropdown → Quit.

## Development

WattBar is written in Swift using SwiftUI and IOKit. The core monitoring logic is in `WattMonitor.swift`.
