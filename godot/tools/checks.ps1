[CmdletBinding()]
param(
    [string]$Godot = 'godot',
    [string[]]$Suites = @('choice','flow','campaign','preview','rules','must_fix','plants','zombies',
                         'hd_zombie','coins','store','water','art','audio','regression','roster',
                         'interaction','battle_hud','navigation','loadout','profile','playability','campaign_probe')
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$failed = @()
foreach ($suite in $Suites) {
    $output = & $Godot --headless --path $project --fixed-fps 60 --quit-after 2400 -- "--test=$suite" 2>&1
    $exitCode = $LASTEXITCODE
    $lines = @($output | ForEach-Object { $_.ToString() })
    $messages = @($lines | Where-Object { $_.StartsWith("[$suite]") })
    $problems = @($lines | Where-Object { $_ -match 'ERROR:|WARNING:|FAIL |fail(s|ures)=[1-9]' })
    if ($exitCode -ne 0 -or $problems.Count -gt 0 -or $messages.Count -eq 0) {
        $failed += $suite
        Write-Output "FAIL $suite (exit $exitCode)"
        $lines | Select-Object -First 25
    } else {
        Write-Output "PASS $($messages[-1])"
    }
}
if ($failed.Count -gt 0) {
    throw "Failed suites - $($failed -join ', ')"
}
Write-Output "Passed $($Suites.Count) suites."
