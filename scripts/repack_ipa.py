#!/usr/bin/env python3
"""Repack the base modified YouTube IPA (ttet.ipa) into gtube.

Usage:
    python3 scripts/repack_ipa.py BASE_IPA SHIM_DYLIB TWEAK_DYLIB ICON_1024 OUT_IPA

What it does:
    * Payload/YouTube.app -> Payload/gtube.app, executable YouTube -> gtube
    * Info.plist: display name / name = gtube, bundle id = app.gtube.ios,
      CFBundleExecutable = gtube, adds gtube:// URL scheme, rewrites nested
      extension bundle ids, keeps the original YouTube version and capabilities
    * replaces all launcher icons (AppIconMain*, MODOriginal*, MODNeon*, icon1-3)
      with the gtube icon rendered by macOS `sips`
    * keeps the original mod: Frameworks/MOD.dylib -> MODCore.dylib (install_name
      patched to @rpath/MODCore.dylib)
    * places the pure-C eager shim at Frameworks/MOD.dylib (the path listed in
      LC_LOAD_DYLIB of the native YouTube binary) and the SwiftUI tweak at
      Frameworks/GTubeTweak.dylib
    * strips _CodeSignature / .DS_Store and zips an unsigned IPA
"""

import os
import pathlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile


def run(cmd, **kwargs):
    print("+", " ".join(str(c) for c in cmd))
    subprocess.run(cmd, check=True, **kwargs)


def icon_pixels(name):
    lower = name.lower()
    if "83.5" in lower:
        return 167
    if "76x76" in lower:
        return 152
    if "@3x" in lower:
        return 180
    if "@2x" in lower:
        return 120
    return 60


def main():
    if len(sys.argv) != 6:
        print(__doc__)
        sys.exit(1)

    base_ipa = pathlib.Path(sys.argv[1]).resolve()
    shim_dylib = pathlib.Path(sys.argv[2]).resolve()
    tweak_dylib = pathlib.Path(sys.argv[3]).resolve()
    icon_png = pathlib.Path(sys.argv[4]).resolve()
    out_ipa = pathlib.Path(sys.argv[5]).resolve()

    for p in (base_ipa, shim_dylib, tweak_dylib, icon_png):
        if not p.exists():
            raise SystemExit("ERROR: missing input: %s" % p)

    work = pathlib.Path(tempfile.mkdtemp(prefix="gtube-repack-"))
    print("Work dir:", work)

    with zipfile.ZipFile(base_ipa) as z:
        z.extractall(work)

    payload = work / "Payload"
    apps = sorted([p for p in payload.glob("*.app") if p.is_dir()])
    if not apps:
        raise SystemExit("ERROR: Payload/*.app not found in base IPA")
    old_app = apps[0]
    app = payload / "gtube.app"
    if old_app != app:
        if app.exists():
            shutil.rmtree(app)
        old_app.rename(app)

    info_path = app / "Info.plist"
    with open(info_path, "rb") as f:
        info = plistlib.load(f)

    old_exec = info.get("CFBundleExecutable", "YouTube")
    old_exec_path = app / old_exec
    new_exec_path = app / "gtube"
    if old_exec_path.exists() and old_exec_path != new_exec_path:
        if new_exec_path.exists():
            new_exec_path.unlink()
        old_exec_path.rename(new_exec_path)

    info["CFBundleDisplayName"] = "gtube"
    info["CFBundleName"] = "gtube"
    info["CFBundleExecutable"] = "gtube"
    info["CFBundleIdentifier"] = "app.gtube.ios"

    url_types = info.get("CFBundleURLTypes") or []
    has_gtube = any("gtube" in (t.get("CFBundleURLSchemes") or []) for t in url_types)
    if not has_gtube:
        url_types.append({
            "CFBundleTypeRole": "Editor",
            "CFBundleURLName": "app.gtube.ios",
            "CFBundleURLSchemes": ["gtube"],
        })
    info["CFBundleURLTypes"] = url_types

    with open(info_path, "wb") as f:
        plistlib.dump(info, f, fmt=plistlib.FMT_BINARY)
    print("Info.plist: %s / %s / %s" % (info.get("CFBundleIdentifier"), info.get("CFBundleDisplayName"), info.get("CFBundleExecutable")))

    # Rewrite nested extension bundle identifiers (com.google.ios.youtube* -> app.gtube.ios*)
    nested_rewritten = 0
    for nested_info in list(app.rglob("*/Info.plist")):
        try:
            with open(nested_info, "rb") as f:
                nested = plistlib.load(f)
        except Exception:
            continue
        bid = nested.get("CFBundleIdentifier")
        if isinstance(bid, str):
            new_bid = None
            for prefix in ("com.google.ios.youtube1.", "com.google.ios.youtube."):
                if bid.startswith(prefix):
                    new_bid = "app.gtube.ios." + bid[len(prefix):]
                    break
            if new_bid is None and bid == "com.google.ios.youtube1":
                new_bid = "app.gtube.ios"
            if new_bid is not None and new_bid != bid:
                nested["CFBundleIdentifier"] = new_bid
                with open(nested_info, "wb") as f:
                    plistlib.dump(nested, f, fmt=plistlib.FMT_BINARY)
                nested_rewritten += 1
                print("  nested id:", bid, "->", new_bid)
    print("Nested bundle ids rewritten:", nested_rewritten)

    # Replace launcher icons
    icon_prefixes = ("AppIconMain", "MODOriginal", "MODNeon", "icon1", "icon2", "icon3")
    replaced_icons = []
    for png in sorted(app.glob("*.png")):
        if not png.name.startswith(icon_prefixes):
            continue
        size = icon_pixels(png.name)
        run(["sips", "-z", str(size), str(size), str(icon_png), "--out", str(png)], stdout=subprocess.DEVNULL)
        replaced_icons.append("%s (%dpx)" % (png.name, size))
    print("Icons replaced:", len(replaced_icons))
    for item in replaced_icons:
        print("  -", item)

    # Frameworks: preserve original mod and install gtube dylibs
    frameworks = app / "Frameworks"
    frameworks.mkdir(exist_ok=True)
    orig_mod = frameworks / "MOD.dylib"
    core_mod = frameworks / "MODCore.dylib"
    if orig_mod.exists():
        if core_mod.exists():
            core_mod.unlink()
        orig_mod.rename(core_mod)
        subprocess.run(["install_name_tool", "-id", "@rpath/MODCore.dylib", str(core_mod)], check=False)
    shutil.copy2(shim_dylib, frameworks / "MOD.dylib")
    shutil.copy2(tweak_dylib, frameworks / "GTubeTweak.dylib")

    tweak = frameworks / "GTubeTweak.dylib"
    deps = subprocess.run(["otool", "-L", str(tweak)], capture_output=True, text=True, check=False).stdout
    for line in deps.splitlines()[1:]:
        dep = line.strip().split(" ")[0]
        if "libswiftCompatibilitySpan.dylib" in dep and dep != "@rpath/libswiftCompatibilitySpan.dylib":
            subprocess.run(["install_name_tool", "-change", dep, "@rpath/libswiftCompatibilitySpan.dylib", str(tweak)], check=False)

    # Strip signatures / metadata
    for p in list(app.rglob("_CodeSignature")):
        shutil.rmtree(p, ignore_errors=True)
    for p in list(app.rglob(".DS_Store")):
        p.unlink(missing_ok=True)
    for p in list(app.rglob("embedded.mobileprovision")):
        p.unlink(missing_ok=True)

    # Zip
    out_ipa.parent.mkdir(parents=True, exist_ok=True)
    if out_ipa.exists():
        out_ipa.unlink()
    run(["zip", "-qry", "-X", str(out_ipa), "Payload"], cwd=work)

    # Verify
    with zipfile.ZipFile(out_ipa) as z:
        names = z.namelist()
    required = [
        "Payload/gtube.app/gtube",
        "Payload/gtube.app/Info.plist",
        "Payload/gtube.app/Frameworks/MOD.dylib",
        "Payload/gtube.app/Frameworks/MODCore.dylib",
        "Payload/gtube.app/Frameworks/GTubeTweak.dylib",
    ]
    for item in required:
        ok = item in names
        print("CHECK", item, "OK" if ok else "MISSING")
        if not ok:
            raise SystemExit("ERROR: required entry missing: %s" % item)

    with zipfile.ZipFile(out_ipa) as z:
        final_info = plistlib.loads(z.read("Payload/gtube.app/Info.plist"))
        exe = z.read("Payload/gtube.app/gtube")
    print("FINAL Info:", final_info.get("CFBundleIdentifier"), "/", final_info.get("CFBundleDisplayName"),
          "/ exec:", final_info.get("CFBundleExecutable"), "/ version:", final_info.get("CFBundleShortVersionString"))
    print("Executable size:", len(exe), "bytes, magic:", exe[:4].hex())
    print("IPA:", out_ipa, "size:", out_ipa.stat().st_size, "bytes, entries:", len(names))


if __name__ == "__main__":
    main()
