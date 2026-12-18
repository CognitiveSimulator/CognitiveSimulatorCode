# Clears a stuck Flutter CLI lock (symptom: `flutter` prints nothing for minutes).
# Safe to run when no intentional `flutter run` / `flutter build` is in progress.

$ErrorActionPreference = "SilentlyContinue"

$flutterRoot = if ($env:FLUTTER_ROOT) { $env:FLUTTER_ROOT } else { "D:\src\flutter" }
$lockPath = Join-Path $flutterRoot "bin\cache\flutter.bat.lock"

# Dart processes stuck on flutter.bat.lock often use ~0 CPU for many minutes.
$dartPids = Get-Process dart -ErrorAction SilentlyContinue |
  Where-Object {
    ((Get-Date) - $_.StartTime).TotalMinutes -gt 3 -and $_.CPU -lt 2
  }

if ($dartPids) {
  Write-Host "Stopping $($dartPids.Count) stuck dart.exe process(es) (idle Flutter CLI)..."
  $dartPids | Stop-Process -Force
  Start-Sleep -Seconds 1
}

if (Test-Path $lockPath) {
  Remove-Item $lockPath -Force
  Write-Host "Removed $lockPath"
}

Write-Host "Done. Try: flutter --version"