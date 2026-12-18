@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "PYTHONUTF8=1"
set "exe=%LocalAppData%\Programs\Python\Python312\python.exe"
if exist "%exe%" (
    "%exe%" scripts\package_ios_release.py
) else (
    where py.exe >nul 2>&1
    if errorlevel 1 (
        python.exe scripts\package_ios_release.py
    ) else (
        py.exe -3 scripts\package_ios_release.py
    )
)
set "result=%errorlevel%"
popd
if not "%result%"=="0" echo Packaging failed. Check the error above and ensure Python 3.9+ is installed.
if /i not "%~1"=="--no-pause" pause
exit /b %result%
