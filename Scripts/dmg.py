"""Finder settings for dmgbuild. Positions are in points from the top left."""
from pathlib import Path

root = Path(".build/dmg").resolve()
app = root / "Comilla.app"
files = [str(app)]
symlinks = {"Applications": "/Applications"}
format = "UDZO"
icon = str(app / "Contents/Resources/Comilla.icns")
background = str(root / "install.png")
window_rect = ((160, 160), (660, 394))
icon_size = 124
text_size = 15
icon_locations = {"Comilla.app": (157, 210), "Applications": (503, 210)}
