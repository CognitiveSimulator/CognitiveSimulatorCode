# Installs "Desktop development with C++" for Flutter Windows builds.
# Run PowerShell as Administrator if the installer prompts for elevation.

$setup = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\setup.exe"
$installPath = "C:\Program Files\Microsoft Visual Studio\18\Community"

if (-not (Test-Path $setup)) {
  Write-Error "Visual Studio Installer not found at $setup"
  exit 1
}

Write-Host "Modifying Visual Studio at:`n  $installPath`n"
Write-Host "Adding workload: Desktop development with C++ (this may take 10–30 minutes)..."

$p = Start-Process -FilePath $setup -ArgumentList @(
  "modify",
  "--installPath", $installPath,
  "--add", "Microsoft.VisualStudio.Workload.NativeDesktop",
  "--includeRecommended",
  "--passive",
  "--wait"
) -Wait -PassThru

Write-Host "Installer exit code: $($p.ExitCode)"
if ($p.ExitCode -eq 0) {
  Write-Host "Run: flutter doctor -v"
  Write-Host "Then: flutter run -d windows"
}
exit $p.ExitCode