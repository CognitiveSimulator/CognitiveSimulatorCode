# Run Cognitive Simulator on Windows desktop (requires VS C++ desktop workload).
$flutterBin = "D:\src\flutter\bin"
if (-not (Test-Path "$flutterBin\flutter.bat")) {
  Write-Error "Flutter not found at $flutterBin. Set dart.flutterSdkPath or edit this script."
  exit 1
}

$env:Path = "$flutterBin;" + $env:Path
$env:FLUTTER_SUPPRESS_ANALYTICS = "true"

Set-Location $PSScriptRoot\..

flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

flutter run -d windows @args