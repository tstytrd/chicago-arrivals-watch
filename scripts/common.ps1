# Shared setup for the PowerShell scripts: finds the Connect IQ SDK, a Java 11+
# runtime, and the developer key. Dot-source it: . "$PSScriptRoot\common.ps1"
#
# Overrides (environment variables):
#   CIQ_SDK      path to a Connect IQ SDK folder (default: the SDK Manager's current SDK)
#   JAVA_HOME    Java 11+ (default: Android Studio's bundled jbr if needed)
#   CIQ_DEV_KEY  developer key path (default: ~\.connectiq\developer_key.der)
#   CIQ_DEVICE   device id (default: fr970)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$Device   = if ($env:CIQ_DEVICE) { $env:CIQ_DEVICE } else { 'fr970' }
$DevKey   = if ($env:CIQ_DEV_KEY) { $env:CIQ_DEV_KEY } else { Join-Path $HOME '.connectiq\developer_key.der' }
$OutPrg   = Join-Path $RepoRoot 'bin\CtaArrivals.prg'

# --- Connect IQ SDK ---
if ($env:CIQ_SDK) {
    $Sdk = $env:CIQ_SDK
} else {
    $cfg = Join-Path $env:APPDATA 'Garmin\ConnectIQ\current-sdk.cfg'
    if (-not (Test-Path $cfg)) { throw "No Connect IQ SDK found. Install one with the SDK Manager or set CIQ_SDK." }
    $Sdk = (Get-Content $cfg -Raw).Trim()
}
$SdkBin = Join-Path $Sdk 'bin'
if (-not (Test-Path (Join-Path $SdkBin 'monkeyc.bat'))) { throw "monkeyc.bat not found in $SdkBin" }

# --- Java 11+ ---
function Get-JavaMajor([string]$javaExe) {
    # java -version prints to stderr; read it through cmd so Windows PowerShell
    # doesn't treat that as an error under ErrorActionPreference=Stop.
    $v = (cmd /c "`"$javaExe`" -version 2>&1" | Select-Object -First 1 | Out-String)
    if ($v -match '"1\.(\d+)') { return [int]$Matches[1] }
    if ($v -match '"(\d+)')    { return [int]$Matches[1] }
    return 0
}

$javaOk = $false
if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    $javaOk = (Get-JavaMajor (Join-Path $env:JAVA_HOME 'bin\java.exe')) -ge 11
}
if (-not $javaOk) {
    $candidates = @(
        "$env:ProgramFiles\Android\Android Studio\jbr",
        "$env:ProgramFiles\Android\Android Studio1\jbr",
        "$env:LOCALAPPDATA\Programs\Android Studio\jbr"
    )
    foreach ($c in $candidates) {
        $exe = Join-Path $c 'bin\java.exe'
        if ((Test-Path $exe) -and ((Get-JavaMajor $exe) -ge 11)) { $env:JAVA_HOME = $c; $javaOk = $true; break }
    }
}
if (-not $javaOk) { throw "Java 11+ not found. Install Android Studio or set JAVA_HOME." }
$env:Path = (Join-Path $env:JAVA_HOME 'bin') + ';' + $SdkBin + ';' + $env:Path
$Java = Join-Path $env:JAVA_HOME 'bin\java.exe'
