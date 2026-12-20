#Requires -Version 7.4
<#
.SYNOPSIS
  Creates the Android upload keystore and android/key.properties, once. Same
  behaviour as new-android-keystore.sh; keep them in step. -SetSecrets then
  sets the repo secrets the release pipeline reads.

.DESCRIPTION
  PKCS12, RSA 2048, 10000 days, with a generated 32-character password that is
  written to key.properties and never printed. Both files are gitignored.

  One keystore for the life of the app: Android ties updates to the signing
  key. Save both files in the password manager before running -SetSecrets.

.EXAMPLE
  scripts/release/new-android-keystore.ps1
  scripts/release/new-android-keystore.ps1 -SetSecrets
#>
[CmdletBinding(DefaultParameterSetName = 'Create')]
param(
    [Parameter(ParameterSetName = 'Create', Position = 0)]
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Alias = 'upload',
    [Parameter(ParameterSetName = 'Secrets', Mandatory)][switch]$SetSecrets
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$keystore = Join-Path $root 'android\upload-keystore.jks'
$props = Join-Path $root 'android\key.properties'

if ($SetSecrets) {
    foreach ($f in $keystore, $props) {
        if (-not (Test-Path $f)) { throw "$f is missing. Create the keystore first, or restore both files from the password manager." }
    }
    $values = Get-Content $props -Raw | ConvertFrom-StringData
    $secrets = [ordered]@{
        ANDROID_KEYSTORE_BASE64   = [Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore))
        ANDROID_KEYSTORE_PASSWORD = $values.storePassword
        ANDROID_KEY_ALIAS         = $values.keyAlias
    }
    foreach ($name in $secrets.Keys) {
        if (-not $secrets[$name]) { throw "No value for $name; check $props." }
    }
    Push-Location $root
    try {
        foreach ($name in $secrets.Keys) {
            # Over stdin so the value never shows in a process listing; gh
            # strips the newline PowerShell adds.
            $secrets[$name] | gh secret set $name
            if ($LASTEXITCODE -ne 0) { throw "gh secret set $name failed (exit $LASTEXITCODE)" }
        }
    } finally {
        Pop-Location
    }
    Write-Host 'Set ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD and ANDROID_KEY_ALIAS.'
    return
}

foreach ($f in $keystore, $props) {
    if (Test-Path $f) { throw "$f already exists. Not overwriting signing material." }
}
if (-not (Get-Command keytool -ErrorAction SilentlyContinue)) { throw 'keytool not on PATH (install a JDK).' }

$password = [Security.Cryptography.RandomNumberGenerator]::GetString(
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789', 32)

# Passed through the environment so it never shows in a process listing.
$env:KEYSTORE_PASSWORD = $password
try {
    keytool -genkeypair -keystore $keystore -storetype PKCS12 `
        -keyalg RSA -keysize 2048 -validity 10000 -alias $Alias `
        -dname 'CN=Reelsmith, O=TK ForgeWorks' `
        -storepass:env KEYSTORE_PASSWORD -keypass:env KEYSTORE_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw "keytool failed (exit $LASTEXITCODE)" }
} finally {
    Remove-Item Env:KEYSTORE_PASSWORD
}

# LF and no BOM: Gradle reads this as a Java properties file.
[IO.File]::WriteAllText($props,
    "storePassword=$password`nkeyPassword=$password`nkeyAlias=$Alias`nstoreFile=../upload-keystore.jks`n")

Write-Host @"

Keystore:   $keystore
Properties: $props  (holds the password, alias '$Alias')
Save both files in the password manager now; neither is in git.

Then set the secrets the release pipeline reads:
  scripts/release/new-android-keystore.ps1 -SetSecrets
"@
