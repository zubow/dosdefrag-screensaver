# DOSDefrag

A retro screen saver for macOS that animates a disk defragmentation in the style of classic DOS text-mode tools. Written in Swift.

## Requirements
- macOS 12 or later (Apple Silicon or Intel)
- Xcode Command Line Tools: `xcode-select --install`

## Installation
    bash build_dosdefrag.sh

The script compiles the screen saver, signs it ad hoc and installs it to `~/Library/Screen Savers`.

## Activation
Open **System Settings > Wallpaper > Screen Saver**, select **Custom**, then choose **DOSDefrag** under **Other**.

## Uninstall
    rm -rf ~/Library/Screen\ Savers/DOSDefrag.saver
