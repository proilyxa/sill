#!/bin/bash
# What a device's dropped files land on (Sources/SillHost/FileDrop.swift, `target`), over the windows a macOS 26 lists.
# The drag itself needs a screen and Accessibility: docs/steps/2026-12-25-file-paste.md says how it was tried.
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../common.sh"
python3 "$here/../module.py" "$name" "$root" "$out/check"
