# local LLM toolchain (llama.cpp)

llama.cpp is built **from source** on this station, not from prebuilt releases: the release builds
lack the FlashAttention vector kernels for quantized K/V caches (`GGML_CUDA_FA_QUANTS`), so
`-ctk q5_1 -ctv q4_0 --flash-attn on` silently falls back to slow f16. a build recipe should merge
`q5_1-q4_0` and `q4_0-q5_1` into the default list scraped from `ggml/CMakeLists.txt` and **fail
loudly** if that variable is gone, so an upstream restructure becomes an error rather than a quiet
slowdown. build from the fetched tip (`git pull --ff-only`), not the checkout you last saw.

## environment

- `nvcc` lives under `/usr/local/cuda/bin`, not on `PATH` by default.
- `cmake`/`ninja` can be bootstrapped into a dedicated venv — a non-interactive shell then reports
  `cmake: command not found` while the build works fine through the recipe script.
- stable config: `Release`, `BUILD_SHARED_LIBS=ON`, `GGML_CUDA=ON`, `GGML_OPENMP=ON`,
  `GGML_VULKAN=OFF`, install prefix `~/.local`, CUDA arch auto-detected from
  `nvidia-smi --query-gpu=compute_cap`.

## proving an install took effect: ldd, not file dates

a major version bump moves the ABI soname (e.g. `libllama.so.0` → `.so.1`), leaving orphan
`*.so.0.*` files with **old mtimes** in `~/.local/lib` — it looks like a failed install, but nothing
loads them. prove with:

```bash
ldd ~/.local/bin/llama-server        # which sonames actually resolve
llama-server --version               # prints the build commit
```

capture the running build commit **before** a rebuild to know whether a binary is older than its
source tree. when a model architecture aborts, find its introducing commit
(`git log -S LLM_ARCH_<X> -- src/llama-arch.cpp`) and compare against the installed build before
blaming hardware or VRAM — day-one architecture code gets fixes for months.

## KV cache sizing from per-layer metadata

never multiply `head_count` by layer count. `attention.sliding_window_pattern` and
`attention.head_count_kv` are **per layer** in the GGUF metadata. example: a 30-layer MoE model
where only every 6th layer is full attention (2 KV heads at dim 512) and the other 25 are
sliding-window (window 1024, 8 heads at dim 256) needs ≈2 GB of KV at `-c 262144 -ctk q5_1` —
assuming all layers are full-context gives ~21 GB and a false "impossible" verdict.

## load-time signals that are not faults

- while the model streams in, `GET /health` answers **503** — readiness pending, server alive.
- `load: control-looking token '</s>' was not control-type` lines are GGUF tokenizer metadata
  complaints from the quant, not build problems.
- the dispatcher process is named **`llama`**, not `llama-server` — `pgrep -x llama-server`
  reports nothing while a server is live.

## vision: the `-ub` constraint

vision encoding uses **non-causal** attention, which requires `n_ubatch` ≥ the whole batch.
default `-ub` is 512, so one image works and several images in one request abort with
`GGML_ASSERT((cparams.causal_attn || cparams.n_ubatch >= n_tokens_all) …)` — a parameter
constraint, not a defect, and unfixed by newer builds. the server warns at load time:
`increase n_ubatch (-ub) to increase vision token budget` — read load warnings before debugging
the crash. fix: `-ub 2048` (≥ the largest vision chunk), paired with a smaller `-c` when VRAM is
the limit (weights + mmproj + KV must fit; raising both `-ub` and `-c` does not).

## inspect versions and paths

```bash
llama-server --version
ldd ~/.local/bin/llama-server | grep -E 'llama|ggml|mtmd'
nvidia-smi --query-gpu=compute_cap,memory.total --format=csv
```
