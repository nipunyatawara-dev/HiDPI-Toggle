"""Finder layout for the HiDPI Toggle installer, in points."""

from pathlib import Path

app = Path(defines["app"])
files = [str(app)]
symlinks = {"Applications": "/Applications"}
format = "UDZO"
background = str(Path("Scripts/DMG/Installer.png").resolve())
window_rect = ((200, 140), (660, 396))
icon_size = 120
text_size = 13
icon_locations = {app.name: (156, 150), "Applications": (500, 150)}
