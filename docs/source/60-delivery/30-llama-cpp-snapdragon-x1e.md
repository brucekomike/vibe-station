# llama.cpp on Snapdragon X Elite (`BK-A14`)

Deploying **`ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S.gguf`** on **`BK-A14`** (`DESKTOP-E7EQL41`, Windows 11 Pro ARM64, Snapdragon X Elite `X1E78100`, 31.32 GiB RAM) using upstream `ggml-org/llama.cpp` compiled natively with `ggml-hexagon` (NPU), `ggml-opencl` (Adreno GPU), and `ggml-cpu` (Oryon CPU).

Upstream `ggml-org/llama.cpp` is required because `qwen4exp.cpp` (`qwen4_moe` hybrid attention + `--ple` n-gram tables + GSQ-RCO mixed-precision tensors) landed on **2026-12-16 – 2026-12-18**, newer than Qualcomm `GenieX v0.13.0` (`llama.cpp` `56354d96`, 2026-12-06).

## summary

| tool / component | version | source / path | use |
| --- | --- | --- | --- |
| `llama.cpp` | `1.2.0-dev` | `C:\llama-cpp-src` -> `C:\llama-cpp-wos` | Inference server (`llama-server.exe`) & backends |
| Clang / LLVM | `23.1.7` | winget `LLVM.LLVM` (`C:\Program Files\LLVM\bin`) | ARM64 C/C++ compiler (`clang` / `clang++`) |
| Visual Studio | 2026 Community (`18`) | `C:\Program Files\Microsoft Visual Studio\18\Community` | `VsDevCmd.bat -arch=arm64` MSVC/UCRT libs |
| Windows Driver Kit | `10.1.26100.6584` | winget `Microsoft.WindowsWDK.10.0.26100` | `Inf2Cat.exe` for `libggml-htp.cat` |
| Hexagon SDK | `6.7.0.0` | `C:\Qualcomm\Hexagon_SDK\6.7.0.0` (`setup-sdk.py`) | Hexagon NPU HTP v73–v85 skeletons |
| OpenCL SDK | `2.3.2` | `C:\Qualcomm\OpenCL_SDK\2.3.2` (`setup-sdk.py`) | Adreno GPU OpenCL backend |
| CMake / Ninja | `4.4` / winget | winget `Kitware.CMake`, `Ninja-build.Ninja` | `arm64-windows-snapdragon-release` build |
| Model weights | `IQ2_S` + `Q8_0` PLE | `C:\models\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S` | 12.47 GiB weights + 20.27 GiB mmap PLE table |

## where everything lives

- **Build & runtime:** `C:\llama-cpp-wos\bin\` (`llama-server.exe`, `llama-completion.exe`, `ggml-hexagon.dll`, `ggml-opencl.dll`, `ggml-cpu.dll`) and `C:\llama-cpp-wos\lib\` (`libggml-htp-v73.so`–`v85.so`, `libggml-htp.cat`).
- **Signing cert:** `%USERPROFILE%\Certs\ggml-htp-v1.pfx` (`CN=GGML.HTP.v1`), imported into `Cert:\LocalMachine\Root` and `Cert:\LocalMachine\TrustedPublisher`.
- **Qualcomm SDKs:** `C:\Qualcomm\Hexagon_SDK\6.7.0.0` and `C:\Qualcomm\OpenCL_SDK\2.3.2`.
- **Model files:** `C:\models\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S\`.

## setup and build

All executable scripts live in `src/windows-arm64/` and inherit the system proxy configuration.

1. **Free the NPU from Windows AI background workloads** (`WSAIFabricSvc` / `WorkloadsSessionHost.exe`):

````{literalinclude} ../../../src/windows-arm64/00-disable-npu-service.ps1
:language: powershell
````

2. **Install toolchain, clone `llama.cpp`, and fetch Qualcomm SDKs** (`src/windows-arm64/01-setup-toolchain.ps1`).
3. **Create self-signed HTP cert and enable `TESTSIGNING`** (`src/windows-arm64/02-setup-npu-cert.ps1`).
4. **Build `llama.cpp` for Windows ARM64** (`src/windows-arm64/03-build-llama-cpp.ps1`): loads `VsDevCmd.bat -arch=arm64 -host_arch=arm64`, prepends `C:\Program Files\LLVM\bin`, configures `arm64-windows-snapdragon-release` with `-DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_TESTS=OFF`, and verifies `libggml-htp.cat`.

````{literalinclude} ../../../src/windows-arm64/03-build-llama-cpp.ps1
:language: powershell
````

5. **Download model shard 1 + `Q8_0` PLE n-gram table** (`src/windows-arm64/04-download-model.ps1`).
6. **Run `llama-server.exe`** (`src/windows-arm64/05-run-server.ps1`).

````{note}
**Hexagon NPU (`HTP0`) and Secure Boot:** If Secure Boot is enabled (`Confirm-SecureBootUEFI` = `True`), Windows blocks `TESTSIGNING` and `HTP0` fails with `error 0x80000406`. Use `-CpuOnly` (which passes `--device none -ngl 0` so `llama.cpp` does not probe `HTP0`), or disable Secure Boot in UEFI/BIOS, run `02-setup-npu-cert.ps1`, and reboot.
````

## max context (`ctx`) on 32 GB RAM

`ukisai/Swift-Qwen4-35B-A3B` has 40 layers: **30 `linear_attention`** (constant state) and **10 `full_attention`** (`num_key_value_heads = 2`, `head_dim = 256` -> 20 KiB/token in FP16). With ~23.9 GiB free RAM and ~12.0 GiB resident weights, `05-run-server.ps1` defaults to the safe maximum for the selected `-KvType` and sets `-n -1` to avoid reasoning-token truncation:

| `-KvType` | default max `-CtxSize` | approx. KV RAM |
| --- | --- | --- |
| `f16` (default) | `262144` (256K) | ~5.0 GiB |
| `q8_0` | `524288` (512K) | ~5.3 GiB |
| `q4_0` | `1048576` (1M) | ~5.6 GiB |

## inspect versions and paths

Run these single-line checks in PowerShell on `BK-A14`:

```powershell
Get-Service WSAIFabricSvc | Select-Object Name, Status, StartType
```

```powershell
& "C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\arm64\signtool.exe" verify /v /pa C:\llama-cpp-wos\lib\libggml-htp.cat
```

```powershell
C:\llama-cpp-wos\bin\llama-completion.exe -m C:\models\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S-00001-of-00002.gguf --ple C:\models\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S\Qwen4-35B-A3B-ngram-Q8_0.gguf_file -c 2048 -n 4 -p "Hello" --device none -ngl 0 --single-turn
```
