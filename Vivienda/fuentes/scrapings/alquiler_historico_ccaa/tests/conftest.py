import sys
from pathlib import Path

# El scraper importa sus módulos como paquetes de primer nivel
# (config, transform, utils), igual que hace main.py.
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
