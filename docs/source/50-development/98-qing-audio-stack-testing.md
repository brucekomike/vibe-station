# Qing Audio multi-repo stack testing (macOS)

Workflow reference for testing the modular **Qing Audio** stack under
`/Users/brucekomike/Workspace/qing-audio/` on this Apple Silicon macOS workstation. The product family
is split across `qq-daddy-slim` (pure-stdlib Python 3.15 + Tk UI) and sibling `qd-*` / `exp-*` repos
(`qd-hub`, `qd-plugin-index`, `qd-komplete`, `qd-sv2`, `qd-ardour`, `qd-cubase-offline`,
`qd-logic-offline`, `qd-reaper-offline`, `qd-ptx-offline`, `qd-sonic`, `qd-music-rag`, `qd-ace-offline`,
`qd-fl-offline`, `exp-kk-lab`, `exp-sv2-lab`, plus Swift `qq-daddy-slim-macos`).

| tool | version | source | use |
| --- | --- | --- | --- |
| Python | 3.15.3 | Homebrew | runtime for `qq-daddy-slim` and pure-stdlib `qd-*` packages |
| `pytest` | 9.x (temp venv) | PyPI into `/tmp/pvenv` | pytest-style sibling repos; system Python 3.15 has no pytest installed |
| `ruff` | latest (temp venv) | PyPI into `/tmp/pvenv` | lint where configured (CI selects `E4,E7,E9,F` for slim/hub) |
| Swift | 6.4.4 (Xcode CLT) | Apple | `qq-daddy-slim-macos` build/tests (`swift test`, `scripts/build-app.sh`) |
| `unittest` | stdlib | Python 3.15 | primary runner for `qq-daddy-slim` and several offline repos |
| SQLite FTS5 | stdlib | Python 3.15 SQLite | `index.db` / `catalog.db` search, `user_library`, `fx_chains` |

## Repo test commands observed

A reusable temp test venv exists at `/tmp/pvenv` on this workstation (`/tmp/pvenv/bin/python`,
`/tmp/pvenv/bin/ruff`). If missing, create one with `python3 -m venv /tmp/pvenv && /tmp/pvenv/bin/pip install pytest ruff`.
System `python3` is 3.15.3 and is enough for `unittest`-only repos.

| repo | command | notes |
| --- | --- | --- |
| `qq-daddy-slim` | `python3 -m unittest discover -s tests` and `/tmp/pvenv/bin/ruff check .` | pure stdlib; 390+ tests in v0.9; `--smoke-test [--headless]` for Tk check |
| `qd-plugin-index` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | schema/FTS5/scan/FX semantics/user-library tests |
| `qd-hub` | `PYTHONPATH="$PWD/src:$(for d in ../qd-*/src ../qq-daddy-slim/src; do [ -d "$d" ] && printf '%s:' "$d"; done)" /tmp/pvenv/bin/python -m pytest -q` | full suite needs sibling `src` dirs on `PYTHONPATH`; bare pytest has ~15 pre-existing sibling-missing failures. `ruff check .` clean |
| `qd-komplete` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | NI paths, formats, Battery/Guitar Rig metadata |
| `qd-sv2` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | `.svp` v203, voicebank map-sync, mailbox/inject |
| `qd-ardour` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | `.ardour`, Lua/OSC bridge, export fallback |
| `qd-cubase-offline` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | `.cpr`/`.npr`, native fixtures, vstpreset emit |
| `qd-logic-offline` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | read-only `.logicx`, handoff package |
| `qd-reaper-offline` | `PYTHONPATH=src python3 -m unittest discover -s tests` | `.rpp`, offline FX, SV2 RPP verification |
| `qd-ptx-offline` | `PYTHONPATH=src python3 -m unittest discover -s tests` | standalone CLI/capabilities; optional `pyaaf2`/audio deps guarded |
| `qd-sonic` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | analyzer, PNGs, FX audio-delta helpers |
| `qd-music-rag` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | local FTS5 store + index summary sync |
| `exp-kk-lab` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | autocapture host client, resumable batch, ingest |
| `exp-sv2-lab` | `PYTHONPATH=src /tmp/pvenv/bin/python -m pytest -q` | harness/mailbox/SVP fixtures |
| `qq-daddy-slim-macos` | `swift test` and `./scripts/build-app.sh /tmp/qq-daddy-build-out` | SwiftUI wrapper; build script warns if sibling slim repo absent |

For the sibling path list in `qd-hub`, relative paths work from the `qd-hub` repo root; in an isolated
Orca worktree there are no `../qd-*` siblings, so point `PYTHONPATH` at the workspace source checkouts
instead.

## Full plugin & instrument scan commands

```bash
cd /Users/brucekomike/Workspace/qing-audio/qq-daddy-slim
python3 src/qq_daddy_lib_pipeline.py --scan-all --dry-run --json
python3 src/qq_daddy_lib_pipeline.py --plugins-only --dry-run --json

cd /Users/brucekomike/Workspace/qing-audio/qd-plugin-index
PYTHONPATH=src python3 -m qd_plugin_index.cli scan --formats VST3,AU
PYTHONPATH=src python3 -m qd_plugin_index.cli search --kind plugins --role fx --limit 10
PYTHONPATH=src python3 -m qd_plugin_index.cli library-overview --json
```

- `--dry-run` scans and reports without writing `index.db`; omit it to persist idempotently.
- Full scan combines Tier 0–1 plugin/library discovery (VST3/AU/VST2/CLAP/AAX + NI/Steinberg formats)
  and optional Tier 3 live capture. Live capture / real DAW hosts are **out of scope for unattended tests**.
- `qd-hub` MCP/CLI tool surface: `qd-hub serve --profile compose|full`, `qd-hub --direct call <tool>`.

## Test-data and live-host policy

- **Do not test against real DAWs or live plugin hosts** (REAPER, Logic, Cubase, Ardour, Pro Tools,
  Native Instruments hosts) unless the user explicitly approves it for that task. Automated tests use
  deterministic synthetic fixtures/mocks and unit assertions; live-host/audio-device gaps are recorded
  as documented blockers/WIP.
- **WIP time-box:** if a feature/test is still not implemented after more than 5 fix attempts, stop,
  document exact failing command/error/attempts/next step as WIP, and move to the next task.
- Plugin/DAW paths and versions used by discovery/tests are catalogued in
  [the macOS audio/DAW toolchain page](../20-macos/50-audio-daw-toolchain.md).

## Docs of record and provenance

- Spec index: `/Users/brucekomike/Workspace/qing-audio/vibe-docs/specs/README.md`
- Current routes: `specs/v0.8-route.md`, `specs/v0.9-route.md`, `specs/lib-viewer.md`
- Upstream-derived ports are recorded in `qq-daddy-slim/docs/provenance.md` with pinned upstream
  commit/tag and license (`LicenseRef-Qing-Audio-NC-Source-Share-1.0`).

## Inspect versions and paths

```bash
python3 --version; /tmp/pvenv/bin/python -m pytest --version; /tmp/pvenv/bin/ruff --version
swift --version | head -2
ls -d /Users/brucekomike/Workspace/qing-audio/qd-* /Users/brucekomike/Workspace/qing-audio/exp-*
cd /Users/brucekomike/Workspace/qing-audio/qq-daddy-slim && python3 -m unittest discover -s tests 2>&1 | tail -3
cd /Users/brucekomike/Workspace/qing-audio/qd-hub && PYTHONPATH="$PWD/src:$(for d in ../qd-*/src ../qq-daddy-slim/src; do [ -d "$d" ] && printf '%s:' "$d"; done)" /tmp/pvenv/bin/python -m pytest -q | tail -3
```
