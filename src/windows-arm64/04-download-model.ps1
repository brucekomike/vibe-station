<#
.SYNOPSIS
    Download ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S.gguf using system proxy settings.
#>
[CmdletBinding()]
param(
    [string]$ModelDir = "C:\models\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S",
    [ValidateSet("Q8_0", "BF16")]
    [string]$PleMode = "Q8_0",
    [switch]$WithMmproj
)

$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Force -Path $ModelDir | Out-Null

$baseUrl = "https://huggingface.co/ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main"

$files = @(
    @{ Remote = "Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S-00001-of-00002.gguf"; Local = "Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S-00001-of-00002.gguf" }
)

if ($PleMode -eq "BF16") {
    $files += @{ Remote = "Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S-00002-of-00002.gguf"; Local = "Swift-Qwen4-35B-A3B-GSQ-RCO-IQ2_S-00002-of-00002.gguf" }
} else {
    $files += @{ Remote = "ngram/Qwen4-35B-A3B-ngram-Q8_0.gguf_file"; Local = "Qwen4-35B-A3B-ngram-Q8_0.gguf_file" }
}

if ($WithMmproj) {
    $files += @{ Remote = "mmproj-Qwen4-35B-A3B-BF16.gguf"; Local = "mmproj-Qwen4-35B-A3B-BF16.gguf" }
}

foreach ($f in $files) {
    $url = "$baseUrl/$($f.Remote)"
    $out = Join-Path $ModelDir $f.Local
    Write-Host "Downloading $($f.Remote) -> $out..."
    curl.exe -L -C - --fail -o $out $url
}

Write-Host "`nAll requested model files downloaded to $ModelDir"
