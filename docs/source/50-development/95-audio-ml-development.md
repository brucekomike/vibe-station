# Audio ML, stem separation, and MIDI transcription workflow

This is the workstation workflow for training and running PyTorch audio ML models (stem separation and high-resolution MIDI transcription) on Apple Silicon MPS, using `YANG-Transcribe` (Morin Khuur stem splitter + ByteDance-style high-resolution transcriber) as the concrete reference.

| tool or component | version | source | use |
| --- | --- | --- | --- |
| Python 3.11 | 3.11.18 | Homebrew (`python@3.11`) | audio ML virtualenv (`.venv11`) where PyTorch / `basic-pitch` wheels are supported |
| PyTorch (`torch`) | 2.16.0 | PyPI (`pip`) | MPS-accelerated training and inference on Apple Silicon |
| TorchAudio | 2.11.1 | PyPI (`pip`) | audio tensor I/O and DSP utilities |
| `librosa` / `soundfile` / `scipy` | 0.11.0 / 0.14.0 / 1.17.1 | PyPI (`pip`) | mel filterbanks, WAV I/O, fast `resample_poly` decimation |
| `mido` | 1.3.3 | PyPI (`pip`) | Standard MIDI (`.mid`) and YANG-JUCE keyswitched MIDI (`.yang.mid`) export |
| `ffmpeg` | 9.1_1 | Homebrew (`ffmpeg`) | audio decoding and YouTube ingestion (`yt-dlp`) |
| `yang-transcribe` | 0.1.0 | Editable (`YANG-Transcribe`) | Morin Khuur 2-stem U-Net splitter and high-resolution CRNN/TCN transcriber |

## Virtual environment setup (`.venv11`)

Keep audio ML dependencies isolated in a Python 3.11 virtual environment (`/Users/brucekomike/Workspace/.venv11`) rather than the workspace's default Python 3.15 `.venv`:

```bash
/opt/homebrew/bin/python3.11 -m venv /Users/brucekomike/Workspace/.venv11
source /Users/brucekomike/Workspace/.venv11/bin/activate
pip install --upgrade pip setuptools
pip install torch torchaudio librosa soundfile scipy mido
pip install --no-build-isolation --no-deps -e /Users/brucekomike/Workspace/com/YANG/YANG-Transcribe
```

## Training and MPS performance notes

- **Use Apple Silicon MPS outside restrictive sandboxes:** PyTorch automatically selects `mps` via `torch.backends.mps.is_available()`. On 16 GB Apple Silicon Macs, keep batch sizes modest (`--batch-size 8`).
- **Prefer parallel Temporal Conv1D (TCN) over deep sequential BiGRUs on MPS:** Multi-layer bidirectional GRUs over long 100 fps sequences (`T = 601`) incur thousands of sequential MPS kernel launches per batch. Replacing stacked BiGRUs with residual dilated Conv1D blocks (`dilations=(1, 2, 4, 8, 16)`) preserves >1.2 s receptive fields while running ~3–20x faster on MPS.
- **Fast integer resampling:** When training from 48 kHz studio sample libraries (`YANG-assets/Samples`) down to 16 kHz, use `scipy.signal.resample_poly(wav, 1, 3)` instead of general-purpose `librosa.resample` and cache decoded mono arrays in RAM.
- **Verify sample library octave conventions against audio F0:** Kontakt/Yamaha sample banks frequently label `C3 = MIDI 60` (`midi = (octave + 2) * 12 + semitone`) rather than scientific pitch `C4 = MIDI 60`. Always verify against actual WAV fundamental frequency before training.

## Running the splitter and transcriber pipeline

```bash
source /Users/brucekomike/Workspace/.venv11/bin/activate
cd /Users/brucekomike/Workspace/com/YANG/YANG-Transcribe

# 1. Inspect indexed YANG-assets samples
yang-transcribe inspect-samples

# 2. Train the 2-stem Morin Khuur U-Net splitter and high-res MIDI transcriber
yang-transcribe train-splitter -o checkpoints/morin_khuur_splitter.pt --epochs 8 --steps-per-epoch 24 --batch-size 8
yang-transcribe train-transcriber -o checkpoints/morin_khuur_transcriber.pt --epochs 20 --steps-per-epoch 40 --batch-size 8 --lr 1.5e-3

# 3. Run end-to-end stem splitting + transcription on a file or folder of WAVs
yang-transcribe pipeline ../YANG-MIDI/data/raw_audio -o output/raw_audio_transcribed

# Or skip stem splitting on clean solo recordings:
yang-transcribe pipeline "../YANG-MIDI/data/raw_audio/solo.wav" -o output/solo --no-split
```

## inspect versions and paths

```bash
/Users/brucekomike/Workspace/.venv11/bin/python -c "import sys, torch, torchaudio, librosa, soundfile, mido; print(sys.version.split()[0], 'torch', torch.__version__, 'mps', torch.backends.mps.is_available(), 'librosa', librosa.__version__)"
/Users/brucekomike/Workspace/.venv11/bin/yang-transcribe inspect-samples
command -v ffmpeg && ffmpeg -version | head -1
```
