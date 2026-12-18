"""Assemble a Godot addon from tested native artifacts. No runtime installation."""
import hashlib
import json
import plistlib
from pathlib import Path
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / "addons/anchor/bin"
NOTICE = BIN / "THIRD_PARTY.txt"


def notices():
    packages = {}
    for manifest in ("native/Cargo.toml", "native/web/Cargo.toml"):
        metadata = json.loads(subprocess.check_output([
            "cargo", "metadata", "--manifest-path", manifest,
            "--format-version", "1", "--locked"
        ], cwd=ROOT))
        packages.update((pkg["id"], pkg) for pkg in metadata["packages"])
    crates = packages.values()
    BIN.mkdir(parents=True, exist_ok=True)
    with NOTICE.open("w", encoding="utf8") as out:
        for crate in crates:
            name, version = crate["name"], crate["version"]
            if not crate["source"]:
                continue
            print(name, version, crate["license"], file=out)
            print(f"Source: https://crates.io/api/v1/crates/{name}/{version}/download", file=out)
            folder = Path(crate["manifest_path"]).parent
            files = sorted(folder.glob("LICENSE*"))
            if name == "nanoserde-derive" and not files:
                parent = next(c for c in crates if c["name"] == "nanoserde")
                files = [Path(parent["manifest_path"]).parent / "LICENSE-MIT"]
            if crate["license"] == "MPL-2.0":
                print("Copyright (c) godot-rust; Bromeon and contributors.\n"
                      "Mozilla Public License 2.0 https://mozilla.org/MPL/2.0/", file=out)
            elif not files:
                raise ValueError(f"Missing notice for {name}")
            for path in files:
                print(path.read_text(encoding="utf8"), file=out)


def package():
    libraries = {"anchor_godot.dll": b"MZ", "libanchor_godot.so": b"\x7fELF",
                 "libanchor_godot.dylib": b"\xca\xfe\xba\xbe"}
    for abi, machine in (("arm64-v8a", 183), ("x86_64", 62)):
        name = f"android/{abi}/libanchor_godot.so"
        libraries[name] = b"\x7fELF"
        if int.from_bytes((BIN / name).read_bytes()[18:20], "little") != machine:
            raise ValueError(f"Wrong ABI for {abi}")
    for suffix in ("", ".threads"):
        libraries[f"anchor_godot{suffix}.wasm"] = b"\0asm"
    config = (BIN.parent / "anchor.gdextension").read_text()
    for name, header in libraries.items():
        if name not in config or not (BIN / name).read_bytes().startswith(header):
            raise ValueError(f"Missing or invalid library {name}")
    archive = ROOT / "dist/Anchor-Godot.zip"
    archive.parent.mkdir(exist_ok=True)
    paths = subprocess.check_output(["git", "ls-files", "addons"], cwd=ROOT, text=True)
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as out:
        for path in paths.splitlines():
            out.write(ROOT / path, path)
        for name in libraries:
            out.write(BIN / name, "addons/anchor/bin/" + name)
        framework = BIN / "AnchorCore.xcframework"
        info = framework / "Info.plist"
        variants = plistlib.loads(info.read_bytes())["AvailableLibraries"]
        platforms = {v.get("SupportedPlatformVariant", "device"): set(v["SupportedArchitectures"])
                     for v in variants if v["SupportedPlatform"] == "ios"}
        if framework.name not in config or platforms != {"device": {"arm64"}, "simulator": {"arm64", "x86_64"}}:
            raise ValueError("Incomplete iOS framework")
        for v in variants:
            archive_file = framework / v["LibraryIdentifier"] / v["LibraryPath"]
            if not archive_file.stat().st_size:
                raise ValueError("Empty iOS archive")
            out.write(archive_file, archive_file.relative_to(ROOT))
        out.write(info, info.relative_to(ROOT))
        out.write(NOTICE, "addons/anchor/THIRD_PARTY.txt")
        out.write(ROOT / "README.md", "addons/anchor/README.md")
        out.write(ROOT / "LICENSE", "addons/anchor/LICENSE")
        out.write(ROOT / "native/runtime-rev", "addons/anchor/RUNTIME_COMMIT.txt")
    with zipfile.ZipFile(archive) as z:
        if z.testzip() or "addons/anchor_import/plugin.cfg" not in z.namelist():
            raise ValueError("Invalid plugin archive")
    checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
    archive.with_suffix(".zip.sha256").write_text(f"{checksum}  {archive.name}\n")


if __name__ == "__main__":
    {"notices": notices, "package": package}[sys.argv[1]]()
