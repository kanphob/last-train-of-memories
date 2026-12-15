"""Fetch verified official Godot web templates into ignored .tools (stdlib only)."""
import hashlib
import argparse
import json
from pathlib import Path
import urllib.request
import zipfile

VERSION = "4.8-stable"
ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / ".tools/godot/web"


def sha(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def download(release, name, directory):
    asset = next(a for a in release["assets"] if a["name"] == name)
    expected = asset.get("digest", "").removeprefix("sha256:")
    if len(expected) != 64:
        raise RuntimeError("Official release has no SHA256 digest")
    directory.mkdir(parents=True, exist_ok=True)
    archive = directory / name
    if not archive.exists() or sha(archive) != expected:
        print(f"Downloading {name}: {asset['size'] / 1024**2:.1f} MiB", flush=True)
        request = urllib.request.Request(asset["browser_download_url"], headers={"User-Agent": "LastTrainWebExport"})
        partial = archive.with_suffix(".partial")
        with urllib.request.urlopen(request, timeout=120) as response, partial.open("wb") as output:
            while chunk := response.read(1024 * 1024):
                output.write(chunk)
        if sha(partial) != expected:
            raise RuntimeError("Official asset SHA256 mismatch")
        partial.replace(archive)
    return archive, expected


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", action="store_true", help="Also install the official Linux x86_64 editor for CI")
    args = parser.parse_args()
    TARGET.mkdir(parents=True, exist_ok=True)
    url = f"https://api.github.com/repos/godotengine/godot/releases/tags/{VERSION}"
    request = urllib.request.Request(url, headers={"User-Agent": "LastTrainWebExport"})
    with urllib.request.urlopen(request, timeout=60) as response:
        release = json.load(response)
    receipt_path = TARGET / "verified.json"
    receipt = json.loads(receipt_path.read_text()) if receipt_path.exists() else {}
    files = ("web_nothreads_release.zip", "web_nothreads_debug.zip")
    cached = receipt.get("version") == VERSION and all(
        (TARGET / f).exists() and sha(TARGET/f) == receipt.get("files", {}).get(f) for f in files)
    if not cached:
        archive, digest = download(release, f"Godot_v{VERSION}_export_templates.tpz", TARGET)
        with zipfile.ZipFile(archive) as bundle:
            for filename in files:
                (TARGET / filename).write_bytes(bundle.read("templates/" + filename))
        receipt = {"version": VERSION, "archive_sha256": digest, "files": {f: sha(TARGET/f) for f in files}}
        receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
    print(f"Verified {VERSION} web templates", flush=True)
    if args.engine:
        directory = ROOT / ".tools/godot/linux"
        archive, digest = download(release, f"Godot_v{VERSION}_linux.x86_64.zip", directory)
        filename = f"Godot_v{VERSION}_linux.x86_64"
        with zipfile.ZipFile(archive) as bundle:
            executable = directory / "godot"
            executable.write_bytes(bundle.read(filename))
            executable.chmod(0o755)
        print(f"Verified Linux editor: {digest}", flush=True)


if __name__ == "__main__":
    main()
