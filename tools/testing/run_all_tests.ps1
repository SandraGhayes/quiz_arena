[CmdletBinding()]
param(
    [string]$Avd,
    [string]$Device,
    [ValidateRange(1, 3600)][int]$BootTimeout = 300,
    [ValidateRange(1, 180)][int]$TestTimeout = 30
)

$ErrorActionPreference = 'Stop'
$flutter = Get-Command flutter.bat -CommandType Application -ErrorAction SilentlyContinue
if (-not $flutter) {
    Write-Error 'Add the Flutter SDK bin directory to PATH. See tools/testing/README.md.'
}

$runnerArgs = @('--boot-timeout', "$BootTimeout", '--test-timeout', "$TestTimeout")
if ($Avd) { $runnerArgs += @('--avd', $Avd) }
if ($Device) { $runnerArgs += @('--device', $Device) }

# Flutter's Dart launcher initializes the SDK cache on a new installation.
$dart = Join-Path (Split-Path -Parent $flutter.Source) 'dart.bat'
if (-not (Test-Path -LiteralPath $dart -PathType Leaf)) {
    Write-Error 'The Flutter SDK is incomplete. Reinstall Flutter and update PATH.'
}
& $dart (Join-Path $PSScriptRoot 'test_runner.dart') @runnerArgs
exit $LASTEXITCODE
