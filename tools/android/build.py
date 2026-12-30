"""Export a landscape ARM64 APK using an isolated copy of the Godot project."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1] / "godot"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New .apk file outside godot/")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--release", action="store_true", help="Use a local release keystore")
    args = parser.parse_args()
    apk = args.output.expanduser().resolve()
    if apk.exists() or apk.suffix.lower() != ".apk" or PROJECT in apk.parents:
        parser.error("Choose a new .apk path outside the project directory")
    if args.release:
        keys = ("PATH", "USER", "PASSWORD")
        if not all(os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_" + k) for k in keys):
            parser.error("Configure the three release signing variables in tools/android/README.md")
    apk.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="dawn-export-") as tmp:
        src = Path(tmp) / "game"
        shutil.copytree(PROJECT, src, ignore=shutil.ignore_patterns(
            ".godot", ".DS_Store", "export_presets.cfg", "export_credentials.cfg",
            "*.keystore", "*.jks", "*.p12", "*.key", "*.pem", ".env*", "*.apk", "*.aab"))
        shutil.copyfile(HERE / "preview.cfg", src / "export_presets.cfg")
        cmd = [args.godot, "--headless", "--path", str(src)]
        subprocess.run(cmd + ["--import"], check=True)
        mode = "--export-release" if args.release else "--export-debug"
        built = Path(tmp) / "preview.apk"
        subprocess.run(cmd + [mode, "Android Preview", str(built)], check=True)
        with built.open("rb") as data, apk.open("xb") as output:
            shutil.copyfileobj(data, output)
    print(apk)


if __name__ == "__main__":
    main()
