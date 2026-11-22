#!/usr/bin/env python3
"""Capture Just Kakuro's iPhone Duo screenshots, the App Store upload set.

    DUO_UDID=<your iPhone Duo simulator> python3 AppStore/capture_duo.py   # from the repo root

Writes AppStore/screenshots/duo-upload/, numbered in display order:
inner portrait (2007×2853) and inner landscape (2853×2007, the side column),
outer (1398×2034, closed), then inner and outer again in dark.

The DEBUG scene (a medium board half solved, a run selected, the combinations strip (portrait) or card (landscape column)) needs no taps. The shared helper
studio/duo/tools/duo_capture.py poses the iPhone Duo simulator (iOS 27.1) with
duo-pose.sh, reinstalls the app per shot, sets a 9:41 status bar and asserts
the sizes. Upload: studio/appstoreconnect/tools/duo_record.py (DUO-MANIFEST.md).
"""
import os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "../../studio/duo/tools"))
from duo_capture import capture   # noqa: E402

PROJECT, SCHEME, BUNDLE = "Kakuro.xcodeproj", "Kakuro", "de.kaikunze.kakuro"
SCENE = ["-KakuroScreenshotScene", "game", "-KakuroScreenshotUnlock"]
DERIVED = "/tmp/kakuro-duo-shots"
DUO = os.environ.get("DUO_UDID")   # an iPhone Duo simulator (iOS 27.1) you created
SHOTS = [("portrait", SCENE, "01-inner-light-game.png", "light"),
         ("landscape", SCENE, "02-inner-light-game-landscape.png", "light"),
         ("close", SCENE, "03-outer-light-game.png", "light"),
         ("portrait", SCENE, "04-inner-dark-game.png", "dark"),
         ("close", SCENE, "05-outer-dark-game.png", "dark")]


def build():
    subprocess.run(["xcodebuild", "-project", os.path.join(ROOT, PROJECT), "-scheme", SCHEME,
                    "-configuration", "Debug", "-destination", "generic/platform=iOS Simulator",
                    "-derivedDataPath", DERIVED, "build"], check=True, capture_output=True)
    return os.path.join(DERIVED, "Build/Products/Debug-iphonesimulator/Kakuro.app")


def main():
    if not DUO:
        sys.exit("set DUO_UDID to an iPhone Duo simulator (iOS 27.1)")
    problems = capture(DUO, BUNDLE, build(), os.path.join(ROOT, "AppStore/screenshots/duo-upload"), SHOTS, settle=20.0)   # medium boards can take ~10 s to generate
    for p in problems:
        print("PROBLEM", p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
