#!/usr/bin/env python3
"""
Creates the Android and iOS project folders and adds what the app needs:
Google Maps API key, location and photo permissions, and opening links.

Usage (from the mahfil_app folder):
    python3 tool/setup_platforms.py YOUR_GOOGLE_MAPS_API_KEY

Safe to run more than once.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def flutter_create():
    if os.path.isdir(os.path.join(ROOT, "android")) and os.path.isdir(
        os.path.join(ROOT, "ios")
    ):
        print("android/ and ios/ already exist - skipping flutter create")
        return
    print("Running flutter create ...")
    subprocess.run(
        [
            "flutter", "create",
            "--org", "com.mahfil",
            "--project-name", "mahfil_app",
            "--platforms", "android,ios",
            ".",
        ],
        cwd=ROOT,
        check=True,
        shell=(os.name == "nt"),
    )


def patch_android(key):
    path = os.path.join(ROOT, "android", "app", "src", "main", "AndroidManifest.xml")
    s = read(path)

    perms = [
        "android.permission.INTERNET",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.ACCESS_COARSE_LOCATION",
    ]
    missing = [p for p in perms if p not in s]
    if missing:
        lines = "".join(
            f'\n    <uses-permission android:name="{p}"/>' for p in missing
        )
        s = re.sub(r"(<manifest[^>]*>)", r"\1" + lines, s, count=1)

    meta_name = "com.google.android.geo.API_KEY"
    if meta_name in s:
        s = re.sub(
            r'(android:name="com\.google\.android\.geo\.API_KEY"\s*android:value=")[^"]*(")',
            lambda m: m.group(1) + key + m.group(2),
            s,
        )
    else:
        meta = (
            "        <meta-data\n"
            f'            android:name="{meta_name}"\n'
            f'            android:value="{key}"/>\n'
        )
        s = s.replace("    </application>", meta + "    </application>", 1)

    # Let url_launcher open Google Maps / web links (Android 11+).
    if 'android:scheme="https"' not in s:
        intent = (
            "        <intent>\n"
            '            <action android:name="android.intent.action.VIEW"/>\n'
            '            <data android:scheme="https"/>\n'
            "        </intent>\n"
        )
        if "<queries>" in s:
            s = s.replace("<queries>\n", "<queries>\n" + intent, 1)
        else:
            s = s.replace(
                "</manifest>", "    <queries>\n" + intent + "    </queries>\n</manifest>", 1
            )

    write(path, s)
    print("Patched", os.path.relpath(path, ROOT))


def patch_ios(key):
    # AppDelegate: give Google Maps the API key.
    path = os.path.join(ROOT, "ios", "Runner", "AppDelegate.swift")
    s = read(path)
    if "import GoogleMaps" not in s:
        s = s.replace("import UIKit", "import UIKit\nimport GoogleMaps", 1)
    if "GMSServices.provideAPIKey" in s:
        s = re.sub(r'GMSServices\.provideAPIKey\("[^"]*"\)',
                   f'GMSServices.provideAPIKey("{key}")', s)
    else:
        s, n = re.subn(
            r"(\n(\s*)return super\.application\()",
            lambda m: f'\n{m.group(2)}GMSServices.provideAPIKey("{key}")' + m.group(1),
            s,
            count=1,
        )
        if n == 0:
            print("!! Could not find where to add the Maps key in AppDelegate.swift."
                  " Add this line inside didFinishLaunchingWithOptions:\n"
                  f'   GMSServices.provideAPIKey("{key}")')
    write(path, s)
    print("Patched", os.path.relpath(path, ROOT))

    # Info.plist: permission texts.
    path = os.path.join(ROOT, "ios", "Runner", "Info.plist")
    s = read(path)
    entries = {
        "NSLocationWhenInUseUsageDescription":
            "মাহফিলের জায়গার পিন দিতে আপনার লোকেশন লাগবে।",
        "NSPhotoLibraryUsageDescription":
            "মাহফিলের ব্যানার ছবি বাছাই করতে গ্যালারি লাগবে।",
    }
    add = ""
    for k, v in entries.items():
        if k not in s:
            add += f"\t<key>{k}</key>\n\t<string>{v}</string>\n"
    if add:
        idx = s.rfind("</dict>")
        s = s[:idx] + add + s[idx:]
    write(path, s)
    print("Patched", os.path.relpath(path, ROOT))


def main():
    if len(sys.argv) != 2 or not sys.argv[1].strip():
        print(__doc__)
        sys.exit(1)
    key = sys.argv[1].strip()
    flutter_create()
    patch_android(key)
    patch_ios(key)
    print("\nDone. Next: flutter pub get, then flutter run with your Supabase settings.")


if __name__ == "__main__":
    main()
