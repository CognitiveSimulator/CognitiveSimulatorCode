# cognitive_simulator

Flutter cognitive assessment and skill game simulator. The only release target is the Apple App Store for upright portrait iPhone and iPad. Windows and web are for local development.

Flutter SDK on this machine is expected at `D:\src\flutter` (see `.vscode/settings.json`).

## iOS rewarded ads

Each skill game unlocks after Google AdMob reports an earned reward. Ads require iOS and an internet connection. Windows and web previews do not issue rewards.

Both cloud workflows use Google test IDs by default. Set `ADMOB_IOS_APP_ID` and `ADMOB_IOS_REWARDED_ID` together for production builds. See the [iOS release guide](docs/iOS_无Mac云端上架指南.md) for configuration and device checks.

## Test (CI)

```powershell
$env:Path = "D:\src\flutter\bin;" + $env:Path
cd D:\ab\CognitiveSimulator
flutter pub get
flutter analyze
flutter test
```

## Run on Windows

**Requirements:** Visual Studio 2022/2026 **Community** with workload **“使用 C++ 的桌面开发” (Desktop development with C++)**, including MSVC x64 build tools, **C++ CMake tools for Windows**, and **Windows 10/11 SDK**. Check with:

```powershell
flutter doctor -v
```

**If `flutter` or `flutter run -d windows` shows no output for minutes:**

1. Multiple stuck `dart.exe` processes can block on `flutter.bat.lock`. Run:

   ```powershell
   .\scripts\repair_flutter_lock.ps1
   ```

2. Ensure `D:\src\flutter\bin` is on your PATH, or use:

   ```powershell
   .\scripts\run_windows.ps1
   ```

**If build fails with “Unable to find suitable Visual Studio toolchain”:**

- Open **Visual Studio Installer** → **Modify** your installation → enable **Desktop development with C++**, then restart the terminal.
- Or run **as Administrator:** `.\scripts\install_vs_cpp_workload.ps1`

```powershell
flutter run -d windows
```

First native Windows build can take several minutes; you should see `Building Windows application...` in the log.

## Getting Started (Flutter)

- [Flutter documentation](https://docs.flutter.dev/)
