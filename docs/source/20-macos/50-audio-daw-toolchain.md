# macOS audio, DAW and plugin toolchain

Inventory of the audio DAW applications, plugin formats, content libraries, and discovery roots
observed on this Apple Silicon workstation on **2027-01-01**. It documents what exists for read-only
inspection and fixture/mock testing of the Qing Audio adapters — not a licence to run live hosts in
automated tests.

| tool or component | version / count (observed) | source | use |
| --- | --- | --- | --- |
| Cubase | 16.0.10.208 (also `Cubase 11.app`) | Steinberg installer | `.cpr`/`.npr` target DAW, VST3 host |
| Logic Pro Creator Studio | 13.0.1 | Mac App Store | `.logicx` target DAW (macOS only) |
| REAPER | 7.86.0 (`7.86.0_f6d0464u`) | cockos installer | `.rpp` reference DAW, headless render target |
| Synthesizer V Studio 2 Pro | 2.3.1 | Dreamtonics | `.svp` editor + VST3/AU vocal plugin |
| Sonic Visualiser | 5.2.3 | sonicvisualiser.org | `.sv`/Vamp analysis companion |
| HALion Sonic | 3.10.10.1206 | Steinberg | Steinberg `.vstpreset`/`.vstsound` content host |
| Native Instruments suite | Native Access + Kontakt/Battery/Guitar Rig/Komplete Kontrol/FM8/Massive X/Reaktor/NI FX | Native Instruments | `.nki`/`.nksn`/`.nksf`/`.nbkt`/`.ngrr` instruments & FX |
| System VST3 plugins | **47** `.vst3` bundles under `/Library/Audio/Plug-Ins/VST3` | installers | static plugin scan (VST3) |
| System AU plugins | **49** `.component` bundles under `/Library/Audio/Plug-Ins/Components` | installers | static plugin scan (AU) |

Counts and versions move with installers; use the inspect commands below to re-read them.

## Where applications live

- `/Applications/Cubase 16.app` (and legacy `Cubase 11.app`), `/Applications/HALion Sonic.app`
- `/Applications/Logic Pro Creator Studio.app`
- `/Applications/REAPER.app`
- `/Applications/Synthesizer V Studio 2 Pro.app`
- `/Applications/Sonic Visualiser.app`
- `/Applications/Native Access.app`, `/Applications/Native Instruments/`

## Plugin and content roots

| purpose | path |
| --- | --- |
| system VST3 | `/Library/Audio/Plug-Ins/VST3` |
| system Audio Components (AU) | `/Library/Audio/Plug-Ins/Components` |
| system VST2 / ARA / HAL / MAS | `/Library/Audio/Plug-Ins/{VST,ARA,HAL,MAS}` |
| user plugins | `~/Library/Audio/Plug-Ins/{VST3,Components,VST}` |
| Native Instruments app support | `/Library/Application Support/Native Instruments`, `~/Library/Application Support/Native Instruments` |
| Native Instruments content | `/Users/Shared` (and library-specific folders under NI app support/Documents) |
| Steinberg content | `/Library/Application Support/Steinberg/Content` |
| Steinberg/user presets | `/Library/Audio/Presets`, `~/Library/Audio/Presets`, `~/Documents/VST3 Presets` |
| Synthesizer V 2 data / voicebanks | `~/Library/Application Support/Dreamtonics/Synthesizer V Studio 2` (`databases/`, `databases/meta/*.json`) |
| system AAX | `/Library/Application Support/Avid/Audio/Plug-Ins` |

The Qing Audio scanners (`qq-daddy-slim/src/qq_daddy_lib_pipeline.py`, `qd-plugin-index`,
`qd-komplete`, `qd-sv2`, `qd-cubase-offline`, `qd-ardour`) discover these roots read-only; prefer
their `--dry-run`/capability output over hand-running host binaries.

## Testing policy for this stack

- **Do not launch or interact with these DAWs / live plugin hosts** in automated verification unless
  the user explicitly approves it for the task. Use synthetic fixtures/mocks; record live-host or GUI
  validation as a documented blocker/WIP.
- Static inspection of installed paths, bundles, `moduleinfo.json`, `Info.plist`, and index databases is
  safe and read-only.
- For stack-level test commands and full plugin/instrument scans, see
  [Qing Audio multi-repo stack testing](../50-development/98-qing-audio-stack-testing.md) and
  [QQ Daddy Slim Tk UI workflow](../50-development/97-qq-daddy-slim-tk.md).

## inspect versions and paths

```bash
for a in "/Applications/Cubase 16.app" "/Applications/Logic Pro Creator Studio.app" "/Applications/REAPER.app" \
         "/Applications/Synthesizer V Studio 2 Pro.app" "/Applications/Sonic Visualiser.app" "/Applications/HALion Sonic.app"; do
  printf '%s: ' "$(basename "$a")"; /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$a/Contents/Info.plist" 2>/dev/null || echo unknown
done
ls -d /Applications/*.app | grep -Ei 'Cubase|Logic|REAPER|Synthesizer|Sonic|HALion|Native'
find /Library/Audio/Plug-Ins/VST3 -maxdepth 1 -name '*.vst3' | wc -l
find /Library/Audio/Plug-Ins/Components -maxdepth 1 -name '*.component' | wc -l
ls -d /Library/Application\ Support/Native\ Instruments "/Library/Application Support/Steinberg/Content" \
      "$HOME/Library/Application Support/Dreamtonics/Synthesizer V Studio 2" 2>/dev/null
```
