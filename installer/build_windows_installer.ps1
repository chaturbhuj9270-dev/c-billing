# Builds the Windows release and packages it as C-Billing-Setup.exe.
# Run this on Windows from any directory:
#   powershell -ExecutionPolicy Bypass -File installer\build_windows_installer.ps1

$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
  Write-Error 'C-Billing-Setup.exe can only be built on Windows. Flutter does not cross-compile Windows apps.'
}

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Check every tool first, so a missing one is reported now and not after a
# long build.
$missing = @()
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  $missing += 'Flutter (stable): https://docs.flutter.dev/get-started/install/windows'
}
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = $null
if (Test-Path $vswhere) {
  # ATL is needed by flutter_secure_storage.
  $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 Microsoft.VisualStudio.Component.VC.ATL -property installationPath
}
if (-not $vs) {
  $missing += 'Visual Studio 2022 with "Desktop development with C++" and "C++ ATL for latest v143 build tools": https://visualstudio.microsoft.com/downloads/'
}
$iscc = @(
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
  "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
  $missing += 'Inno Setup 6: https://jrsoftware.org/isdl.php'
}
if ($missing.Count -gt 0) {
  Write-Host 'Install these first, then run this again:' -ForegroundColor Yellow
  $missing | ForEach-Object { Write-Host "  - $_" }
  exit 1
}

$version = '1.0.0'
$versionLine = Select-String -Path (Join-Path $root 'pubspec.yaml') -Pattern '^version:\s*([0-9.]+)' | Select-Object -First 1
if ($versionLine) { $version = $versionLine.Matches[0].Groups[1].Value }

flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

flutter build windows --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$release = Join-Path $root 'build\windows\x64\runner\Release'
$exe = Join-Path $release 'c_billing.exe'
if (-not (Test-Path $exe)) {
  Write-Error "Release build did not produce $exe"
}

# Ship the Visual C++ runtime beside the app so login and startup do not
# depend on a machine-wide redistributable install.
$crtDll = $null
if (Test-Path $vswhere) {
  $crtDll = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find 'VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT\vcruntime140.dll' |
    Select-Object -First 1
  if ($crtDll) {
    $crtDll = Get-Item $crtDll
  }
}

if ($null -ne $crtDll) {
  foreach ($name in @('vcruntime140.dll', 'vcruntime140_1.dll', 'msvcp140.dll')) {
    $source = Join-Path $crtDll.DirectoryName $name
    if (Test-Path $source) {
      Copy-Item $source -Destination $release -Force
    }
  }
}

$redistDir = Join-Path $root 'build\windows\installer\redist'
New-Item -ItemType Directory -Force -Path $redistDir | Out-Null
$redist = Join-Path $redistDir 'vc_redist.x64.exe'
if (-not (Test-Path $redist)) {
  Invoke-WebRequest -Uri 'https://aka.ms/vs/17/release/vc_redist.x64.exe' -OutFile $redist
}

& $iscc "/DMyAppVersion=$version" (Join-Path $PSScriptRoot 'c_billing_setup.iss')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$setup = Join-Path $root 'build\windows\installer\C-Billing-Setup.exe'
if (-not (Test-Path $setup)) {
  Write-Error "Installer was not created at $setup"
}

Write-Host "Installer ready: $setup"
