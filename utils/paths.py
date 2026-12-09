"""Paths independent of the working directory, including bundled releases."""
import os
import sys
from pathlib import Path

ROOT = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parents[1]))
USER_DATA = Path(os.environ.get("ALCHEMY_USER_DATA", Path(os.environ.get("LOCALAPPDATA", Path.home())) / "Alchemy" / "2.0"))

def resource_path(relative):
    return ROOT / relative
