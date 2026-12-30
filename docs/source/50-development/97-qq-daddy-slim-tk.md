# QQ Daddy Slim Tk UI workflow

This is the workstation workflow and architecture reference for the pure-stdlib Tkinter desktop GUI used by `qq-daddy-slim` (`QQ Daddy Slim Manager`). Unlike Qt/PySide6 apps (see [PySide6 development](80-pyside-development.md)), the Tk UI ships with **0 B** extra installer weight on top of Python 3.15 and its bundled Tcl/Tk 9.0 — no PyQt, PySide, or third-party GUI wheels required.

| tool or component | version | source | use |
| --- | --- | --- | --- |
| Python | 3.15.3 | python.org / Homebrew / apt | desktop manager runtime and unit test runner |
| Tcl / Tk (`tkinter`, `ttk`) | 9.0 | bundled with Python 3.15 (`0 B` extra) | pure-stdlib native desktop GUI (`clam` theme) |
| `ctypes` / `dwmapi` | OS stdlib | Windows 10/11 system DLLs | 64-bit `DwmSetWindowAttribute` dark titlebar and border |
| `unittest` | stdlib | Python 3.15 | headless/widget unit tests and regression checks |
| `tkinterdnd2` | optional | PyPI (`pip`, guarded `try`/`except`) | optional OS file drag-and-drop in Session Workbench |

## where the modules live

All Tk UI and supporting Lib Viewer modules live under `qing-audio/qq-daddy-slim/src/` (no separate virtual environment packages are required to launch the GUI):

| module | path | role |
| --- | --- | --- |
| Main Manager & Lib Viewer | `src/qq_daddy_manager_tk.py` | main window, compact header, Environment Manager, Unified Live Log, 4-tab Lib Viewer, theme & i18n engine |
| Session Workbench (UI-only) | `src/qq_daddy_workbench_tk.py` | drop/input bar, `Audio Workbench` and `Cross-DAW Conversion` preview tabs (zero ML, zero disk writes) |
| Plugin & tree backend | `src/qq_daddy_plugins.py` | VST/AU deduplication (`VST3 > AU > VST2`), `read_lib_viewer(..., vst_au_only=...)`, `build_instrument_tree` |
| Parse pipeline backend | `src/qq_daddy_lib_pipeline.py` | pure-stdlib `run_one_click_lib_parse` and `run_kontakt_battery_harvest` (`CREATE_NO_WINDOW` on Windows) |

Unit tests live beside them in `qing-audio/qq-daddy-slim/tests/`:

- `tests/test_v07_tk_and_no_window.py` — dark-theme bevel/DWM checks, no-console-window guards, compact header, Unified Live Log refresh
- `tests/test_qq_daddy_manager.py` — manager lifecycle, locale toggle, Lib Viewer tabs, Environment Manager controls, Session Workbench wiring
- `tests/test_qq_daddy_plugins.py` — VST/AU deduplication priority, `build_instrument_tree`, `run_one_click_lib_parse` stage order
- `tests/test_qq_daddy_workbench_tk.py` — input classification, auto-tab switching, UI-only preview logging, dark theme & EN/`简体中文` parity

## how it gets installed

Install standard Python 3.15 (with Tcl/Tk enabled — enabled by default in the python.org Windows installer and Homebrew/system builds). No `pip install` step is needed for the core UI or tests.

- **Windows:** `%LOCALAPPDATA%\Programs\Python\Python315\python.exe` (bundles Tcl/Tk 9.0)
- **macOS / Linux:** Python 3.15 with `_tkinter` built against Tcl/Tk 9.0

Optional OS drag-and-drop in the Session Workbench is guarded by `try`/`except`: if `tkinterdnd2` is absent, the drop zone degrades cleanly to the **Browse...** file picker and path entry box.

## UI architecture and workflows

### compact main header and Environment Manager

- The main page header keeps **only** the compact language toggle (`btn_toggle_locale`), displaying `简体中文` when in English and `English` when in Simplified Chinese (no `Language:` prefix).
- The **System Theme** selector (`theme_combo_env`: `system` / `light` / `dark`) and the **Setup Wizard** button (`env_setup`) live inside the **Environment Manager** popup rather than cluttering the main header.

### dark theme and native window chrome

To keep Tk 9.0 visually cohesive in dark mode without bright light-mode seams:

- **`clam` bevel suppression:** `_apply_theme()` selects `ttk.Style().theme_use("clam")` and sets `lightcolor=pal["border"]` and `darkcolor=pal["border"]` across base style `.` and widget styles (`Sash`, `TLabelframe`, `TButton`, etc.), eliminating default `#eeebe7` / `#cfcdc8` light bevels.
- **Windows 10/11 64-bit DWM chrome:** `set_win_titlebar_dark()` declares explicit `wintypes.HWND` `argtypes`/`restype` on `user32.GetAncestor`, `user32.GetParent`, `user32.SetWindowPos`, and `dwmapi.DwmSetWindowAttribute` so 64-bit window handles are never truncated to `c_int`. It toggles dark mode via attribute `20` (fallback `19`) and applies border (`34`), caption (`35`), and title text (`36`) `COLORREF`s in dark mode (or `DWMWA_COLOR_DEFAULT` `0xFFFFFFFF` in light mode).
- **Unified Live Log refresh:** the singleton Live Log window stores `_apply_palette`, tracks `_applied_dark`, re-applies the current palette immediately after `deiconify()`, and schedules a follow-up `after(40, ...)` `set_win_titlebar_dark` call so Windows updates the frame after un-withdrawing.
- **Embedded `tk.Text` hygiene:** text/log panes explicitly set `highlightthickness=0` and `borderwidth=0` to avoid white focus rings in dark mode.
- **No hardcoded muted gray:** status and muted labels read `pal["muted"]` from `THEME_PALETTES`; both `qq_daddy_manager_tk.py` and `qq_daddy_workbench_tk.py` maintain zero hardcoded `#444444` values.

### 4-tab Lib Viewer

`open_lib_viewer_tk()` renders four localized tabs (`en` / `zh-CN`), all respecting live dark-theme updates via `lv_dark_state`:

1. **Plugins:** calls `read_lib_viewer(..., vst_au_only=True)` backed by `deduplicate_vst_au_plugins()`. Excludes `AAX`/`CLAP` duplicates and collapses multi-format installs by canonical plugin identity, preferring `VST3 > AU > VST2` while preserving `formats` / `format_summary`.
2. **Instruments:** merges the previous Library Items and Presets tabs into one `ttk.Treeview(..., show="tree headings")` built by `build_instrument_tree()`. Snapshot presets (`.nksn`, `.nksf`, `.vstpreset`, harvested presets) collapse as child rows under their parent instrument node (`open=False` by default), with the parameter inspector remaining active on selection.
3. **Stats** (`Stats` / `统计`): renamed from `Usage` (`lv_tab_stats` / `lv_stats_status`).
4. **Tools:** provides the one-click parse pipeline (`run_one_click_lib_parse`) streaming progress via a thread-safe `queue.Queue` to both the tool log and the Unified Live Log window, plus a standalone **Kontakt & Battery Harvest** button (`run_kontakt_battery_harvest`) and a shared **Dry Run** toggle. Pipeline stage order is strictly:
   - **Stage 1 (`local_libraries_and_nksf`):** Komplete Kontrol / local libraries + `.nksf` PCHK batch extraction with no artificial limit (`limit=None`).
   - **Stage 2 (`kontakt_battery_harvest`):** discovers `exp-kk-lab` and runs Kontakt batch + NI VST3 probe with `CREATE_NO_WINDOW` on Windows (or records `skipped` cleanly if unavailable).

### UI-only Session Workbench

Clicking **Session Workbench** (`Session Workbench` / `工程工作台`, `main_nav_workbench`) on the main toolbar opens a reusable `tk.Toplevel` from `open_session_workbench_tk()` (with `_apply_palette(pal, is_dark)` and `_apply_locale(locale=None)` wired to the parent manager):

- **Input / Drop bar:** path entry, **Browse...** button, and a styled `Canvas` drop zone (optional `tkinterdnd2` binding). `classify_workbench_input()` auto-detects session (`.rpp`, `.ardour`, `.cpr`, `.als`, `.logicx`, `.svp`, `.song`) vs audio (`.wav`, `.flac`, `.mp3`, `.m4a`, `.aiff`, `.ogg`) inputs and switches to the matching tab.
- **Audio Workbench** (`Audio Workbench` / `音频工作台`): stem checkboxes (`Vocals`, `Drums`, `Bass`, `Other`), output directory (default `<name>.converted`), pitch backend selector (`Auto`, `pYIN (DSP)`, `CREPE`, `FCPE`), and UI-only **Split Stems**, **Audio → MIDI**, and **Stems → MIDI Combo** preview actions.
- **Cross-DAW Conversion** (`Cross-DAW Conversion` / `跨宿主工程转换`): read-only source format label, target DAW combobox, output directory, non-destructive copy toggle (default `True`), and UI-only **Preview** / **Convert Session** actions.

All Session Workbench actions are strictly **UI-only**: they validate input paths, display localized preview plans in the `tk.Text` pane, and emit `[workbench] [preview]` lines via `log_cb` without running ML or writing/mutating files on disk.

## inspect versions and paths

Run these single-line, non-interactive checks from the repository root (`qing-audio/qq-daddy-slim`):

```bash
python -c "import sys, tkinter as tk; print(sys.version.split()[0], 'Tcl', tk.TclVersion, 'Tk', tk.TkVersion, sys.executable)"
python src/qq_daddy_manager_tk.py --smoke-test
python -m unittest tests/test_v07_tk_and_no_window.py tests/test_qq_daddy_manager.py tests/test_qq_daddy_plugins.py tests/test_qq_daddy_workbench_tk.py
```

On headless CI hosts without a display server, pass `--headless` alongside `--smoke-test` (`python src/qq_daddy_manager_tk.py --smoke-test --headless`).
