$ErrorActionPreference = "Stop"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$LogDir = Join-Path $RepoRoot "vivado_reports\logs"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$LogPath = Join-Path $LogDir "vivado_full_flow_$Timestamp.log"
$LatestLogPath = Join-Path $LogDir "vivado_full_flow_latest.log"
$LatestJouPath = Join-Path $LogDir "vivado_full_flow_latest.jou"
$TranscriptPath = Join-Path $LogDir "vivado_full_flow_terminal_$Timestamp.txt"

Push-Location $RepoRoot
try {
    "Vivado terminal capture started at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" |
        Set-Content -Path $TranscriptPath -Encoding UTF8
    "Primary log: $LogPath" | Add-Content -Path $TranscriptPath -Encoding UTF8
    "" | Add-Content -Path $TranscriptPath -Encoding UTF8

    vivado -mode batch -source scripts\run_vivado_full_flow.tcl 2>&1 |
        Tee-Object -FilePath $LogPath |
        Tee-Object -FilePath $TranscriptPath -Append

    if ($LASTEXITCODE -ne 0) {
        throw "Vivado exited with code $LASTEXITCODE. Log: $LogPath"
    }

    Copy-Item -LiteralPath $LogPath -Destination $LatestLogPath -Force
    if (Test-Path -LiteralPath (Join-Path $RepoRoot "vivado.jou")) {
        Copy-Item -LiteralPath (Join-Path $RepoRoot "vivado.jou") -Destination $LatestJouPath -Force
    }

    Write-Host ""
    Write-Host "Vivado full flow completed. Log: $LogPath"
    Write-Host "Terminal capture: $TranscriptPath"
    Write-Host "Latest log copy: $LatestLogPath"
}
finally {
    Pop-Location
}
