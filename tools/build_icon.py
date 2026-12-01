#!/usr/bin/env python3
"""tools/curseforge/icon.svg -> Textures/Icon.tga (64x64, 32-bit, what the game loads).

Needs rsvg-convert (brew install librsvg) and Pillow. Run from the repo root.
"""
import io
import subprocess

from PIL import Image

png = subprocess.run(
    ["rsvg-convert", "-w", "64", "-h", "64", "tools/curseforge/icon.svg"],
    check=True, capture_output=True).stdout
Image.open(io.BytesIO(png)).convert("RGBA").save("Textures/Icon.tga")
