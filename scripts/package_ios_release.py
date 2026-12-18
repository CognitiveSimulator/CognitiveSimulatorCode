"""Create a portable Flutter/Xcode source archive on Windows (Python 3.9+)."""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
NAME = "CognitiveSimulator-iOS-Release"
OUTPUT = ROOT / "build" / "ios-release" / (NAME + ".zip")
TOP = ("pubspec.yaml", "pubspec.lock", ".metadata", ".gitignore",
       "analysis_options.yaml", "OpenXcode.command")
REQUIRED = TOP + (
    "lib/main.dart", "ios/Runner/Info.plist", "ios/Runner/AppDelegate.swift",
    "ios/Flutter/Release.xcconfig", "ios/Flutter/Debug.xcconfig",
    "ios/Runner.xcodeproj/project.pbxproj",
    "ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme",
    "ios/Runner.xcworkspace/contents.xcworkspacedata",
)
SKIP_DIRS = {"Pods", ".symlinks", "DerivedData", "xcuserdata", ".generated",
             "ephemeral", "flutter_assets", "Flutter.framework", "App.framework",
             "build", ".dart_tool", ".git", "node_modules", "__MACOSX"}
SKIP_FILES = {"Generated.xcconfig", "AdMob.generated.xcconfig",
              "flutter_export_environment.sh", "Flutter.podspec", "app.flx",
              "app.zip", "GeneratedPluginRegistrant.h", "GeneratedPluginRegistrant.m",
              ".DS_Store", "Thumbs.db"}


def collect(folder):
    for path in sorted(folder.iterdir()):
        if path.name in SKIP_DIRS or path.name in SKIP_FILES or path.name.startswith("._"):
            continue
        if path.is_symlink():
            raise ValueError(f"Unexpected symlink: {path}")
        if path.is_dir():
            yield from collect(path)
        elif path.suffix.lower() not in {".p12", ".p8", ".mobileprovision", ".xcuserstate"}:
            yield path.relative_to(ROOT).as_posix()


def main():
    for rel in REQUIRED:
        if not (ROOT / rel).is_file() or not (ROOT / rel).stat().st_size:
            raise ValueError(f"Missing or empty: {rel}")
    files = list(TOP)
    for folder in ("lib", "assets", "ios", "test"):
        files.extend(collect(ROOT / folder))
    for folder in ("assets/audio/", "assets/ui/"):
        if not any(rel.startswith(folder) for rel in files):
            raise ValueError(f"Missing assets: {folder}")

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=OUTPUT.parent) as tmp:
        target = Path(tmp) / OUTPUT.name
        with ZipFile(target, "w") as archive:
            for rel in files:
                path = ROOT / rel
                entry = ZipInfo.from_file(path, NAME + "/" + rel)
                entry.create_system = 3  # Unix permissions for Finder and unzip
                data = path.read_bytes()
                executable = rel.endswith((".command", ".sh"))
                if executable:
                    data = data.removeprefix(b"\xef\xbb\xbf").replace(b"\r\n", b"\n")
                entry.external_attr = (0o100755 if executable else 0o100644) << 16
                archive.writestr(entry, data, compress_type=ZIP_DEFLATED)
        with ZipFile(target) as archive:
            if archive.namelist() != [NAME + "/" + rel for rel in files]:
                raise ValueError("Archive file list mismatch")
            bad = archive.testzip()
            if bad:
                raise ValueError(f"CRC verification failed: {bad}")
        target.replace(OUTPUT)
    print(f"OK - {len(files)} files verified\n{OUTPUT}")


if __name__ == "__main__":
    main()
