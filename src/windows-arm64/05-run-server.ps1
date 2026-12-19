<#
.SYNOPSIS
    Launch llama-server for Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S on BK-A14.

.DESCRIPTION
    Max context sizes on BK-A14 (31.32 GiB RAM, ~12.0 GiB weights, ~20 KiB/tok FP16 KV):
      - KvType f16  : 262144  (256K, ~5.0 GiB KV)
      - KvType q8_0 : 524288  (512K, ~5.3 GiB KV)  [default]
      - KvType q4_0 : 1048576 (1M,   ~5.6 GiB KV, model native max)
#>
[CmdletBinding()]
param(
    [string]$BinDir = "C:\llama-cpp-wos\bin",
    [string]$ModelDir = "C:\models\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S",
    [int]$CtxSize = 524288,
    [ValidateSet("f16", "q8_0", "q4_0")]
    [string]$KvType = "q8_0",
    [ValidateSet("off", "low", "high", "xhigh")]
    [string]$ReasoningEffort = "high",
    [int]$Threads = 10,
    [int]$Port = 8000,
    [string]$ListenHost = "0.0.0.0",
    [switch]$CpuOnly,
    [switch]$WithMmproj = $true,
    [switch]$EnableMtp
)

$ErrorActionPreference = "Stop"

$maxCtxByKv = @{
    "f16"  = 262144
    "q8_0" = 524288
    "q4_0" = 1048576
}

if ($CtxSize -le 0) {
    $CtxSize = $maxCtxByKv[$KvType]
}

Write-Host "Max safe ctx on BK-A14 (32 GB RAM): f16=262144 (256K), q8_0=524288 (512K), q4_0=1048576 (1M)"
Write-Host "Selected KvType=$KvType -> CtxSize=$CtxSize (max for $KvType is $($maxCtxByKv[$KvType]))"

$serverExe = Join-Path $BinDir "llama-server.exe"
if (-not (Test-Path $serverExe)) {
    throw "llama-server.exe not found at $serverExe. Run 03-build-llama-cpp.ps1 first."
}

$modelPath = Join-Path $ModelDir "Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S-00001-of-00002.gguf"
if (-not (Test-Path $modelPath)) {
    throw "Model shard 1 not found at $modelPath. Run 04-download-model.ps1 first."
}

$libDir = Join-Path (Split-Path $BinDir -Parent) "lib"
if (Test-Path $libDir) {
    $env:PATH = "$BinDir;$libDir;$env:PATH"
    $env:ADSP_LIBRARY_PATH = "$libDir;$env:ADSP_LIBRARY_PATH"
}

$argsList = @(
    "-m", $modelPath,
    "-c", $CtxSize,
    "-n", "-1",
    "-t", $Threads,
    "-fa", "on",
    "--jinja",
    "--reasoning-effort", $ReasoningEffort,
    "--host", $ListenHost,
    "--port", $Port
)

if ($KvType -ne "f16") {
    $argsList += @("-ctk", $KvType, "-ctv", $KvType)
}

$pleQ8 = Join-Path $ModelDir "Qwen4-35B-A3B-ngram-Q8_0.gguf_file"
if (Test-Path $pleQ8) {
    $argsList += @("--ple", $pleQ8)
}

if ($WithMmproj) {
    $mmproj = Join-Path $ModelDir "mmproj-Qwen4-35B-A3B-BF16.gguf"
    if (Test-Path $mmproj) { $argsList += @("--mmproj", $mmproj) }
}

if ($EnableMtp) {
    $argsList += @("--spec-type", "draft-mtp", "--spec-draft-n-max", "3")
}

if (-not $CpuOnly) {
    # Offload supported tensors/ops to Hexagon NPU (HTP0); unsupported quant tensors fall back to CPU automatically.
    $argsList += @("--device", "HTP0", "-ngl", "99")
} else {
    $argsList += @("--device", "none", "-ngl", "0")
}

Write-Host "Starting llama-server:"
Write-Host "  $serverExe $($argsList -join ' ')"
& $serverExe @argsList
