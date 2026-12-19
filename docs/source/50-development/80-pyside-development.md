# PySide6 cross-platform application workflow

This is the project-level setup, testing, and standalone packaging workflow for Python + Qt 6 (`PySide6`) desktop applications across macOS, Windows, and Linux. It uses `aca-manager` as a concrete example.

| tool or component | requirement / example | source | role |
| --- | --- | --- | --- |
| Python | 3.12+ (tested on 3.15.2) | Homebrew / python.org / apt | runtime and virtual environment |
| PySide6 | 6.12.1 (`cp310-abi3` wheels) | PyPI (`pip`) | Qt 6 Widgets / GUI bindings |
| PyInstaller | 6.x | PyPI (`pip`) | standalone `.app` / `.exe` / Linux bundle |
| pytest | 9.x | PyPI (`pip`) | unit and offscreen GUI tests |
| Playwright | 1.65+ (optional) | PyPI (`pip`) + `chromium` | headed browser automation |

## Virtual environment setup

Create a project or workspace virtual environment using the platform's modern Python (not macOS's `/usr/bin/python3` 3.9):

```bash
# macOS (Homebrew Python) / Linux
/opt/homebrew/bin/python3 -m venv .venv   # or python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip setuptools
pip install PySide6 pytest
pip install -e .
```

```powershell
# Windows (PowerShell)
py -3 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip setuptools
pip install PySide6 pytest
pip install -e .
```

> **Slimming down `PySide6`:** `pip install PySide6` pulls `PySide6_WebEngine` (~250 MB) and `PySide6_Pdf`. For Widgets-only apps, depend on `PySide6-Essentials` and `PySide6-Addons` instead to cut install and bundle sizes by more than half.

## Testing (unit and offscreen Qt)

Run unit tests normally, and set `QT_QPA_PLATFORM=offscreen` when instantiating `QApplication` / `QMainWindow` in headless CI environments:

```bash
pytest -v tests/
QT_QPA_PLATFORM=offscreen python -c "import sys; from PySide6.QtWidgets import QApplication; app = QApplication(sys.argv); print('Qt OK')"
```

On Ubuntu CI runners without a desktop session, install `libegl1`, `libxkbcommon0`, and `libxcb-cursor0` so Qt's offscreen and xcb platform plugins load cleanly.

## Packaging standalone binaries

Build on the target OS — PyInstaller and Nuitka do not cross-compile between macOS, Windows, and Linux. Prefer `--onedir` (directory bundle) over `--onefile` for Qt6 apps to avoid slow temp-directory extraction on every launch.

### macOS (`.app` and `.dmg`)

```bash
pip install pyinstaller
pyinstaller --noconfirm --windowed --onedir \
  --name aca-manager \
  --paths src \
  src/aca_manager/main.py

# Ad-hoc sign for local execution (or use Developer ID for distribution)
codesign --deep --force --sign - dist/aca-manager.app

# Optional: wrap into a compressed .dmg
hdiutil create -volname "aca-manager" -srcfolder dist/aca-manager.app -ov -format UDZO dist/aca-manager-macos.dmg
```

### Windows (`.exe`)

Run from the project `.venv` in PowerShell on Windows 11:

```powershell
pip install pyinstaller
pyinstaller --noconfirm --windowed --onedir `
  --name aca-manager `
  --paths src `
  src\aca_manager\main.py
```

The output folder `dist\aca-manager\` contains `aca-manager.exe` and the bundled Qt6 DLLs; zip it directly or wrap it with Inno Setup.

### Linux (Ubuntu / Debian)

Ensure system Qt6 runtime libraries are present on target machines (`libxcb-cursor0`, `libxkbcommon0`, `libegl1`, `libopengl0`), then bundle with PyInstaller:

```bash
pip install pyinstaller
pyinstaller --noconfirm --windowed --onedir \
  --name aca-manager \
  --paths src \
  src/aca_manager/main.py
tar -C dist -czf dist/aca-manager-linux-x86_64.tar.gz aca-manager
```

### Playwright browser note

Do **not** bundle Playwright's `ms-playwright` Chromium (~300+ MB) inside the PyInstaller archive. Keep Chromium in the user's cache (`playwright install chromium`) or reuse an existing system/cache installation at runtime.

## Inspect versions and paths

```bash
python -c "import sys, PySide6; print(sys.version.split()[0], PySide6.__version__, PySide6.__file__)"
which pyinstaller && pyinstaller --version
```
