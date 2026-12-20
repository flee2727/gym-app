#!/usr/bin/env python3
"""Prepare an unsigned Flutter-generated iOS runner without account secrets."""
import argparse
import os
import plistlib
import re
from pathlib import Path

BUNDLE_ID = "com.h2hfitness.h2hfitness"


def prepare(root: Path) -> None:
    ios = root / "ios"
    runner = ios / "Runner"
    info = runner / "Info.plist"
    project = ios / "Runner.xcodeproj" / "project.pbxproj"
    if not info.is_file() or not project.is_file():
        raise SystemExit("Generate the Flutter iOS runner before preparing it")

    with info.open("rb") as stream:
        values = plistlib.load(stream)
    values["CFBundleDisplayName"] = "H2HFITNESS"
    values["FlutterDeepLinkingEnabled"] = False
    values["FirebaseMessagingAutoInitEnabled"] = False
    values["FirebaseAppDelegateProxyEnabled"] = True
    modes = values.setdefault("UIBackgroundModes", [])
    if "remote-notification" not in modes:
        modes.append("remote-notification")
    url_types = values.setdefault("CFBundleURLTypes", [])
    if not any("h2hfitness" in item.get("CFBundleURLSchemes", []) for item in url_types):
        url_types.append({"CFBundleTypeRole": "Editor", "CFBundleURLSchemes": ["h2hfitness"]})
    with info.open("wb") as stream:
        plistlib.dump(values, stream, sort_keys=False)

    for config, environment in (("Debug", "development"), ("Profile", "production"),
                                ("Release", "production")):
        with (runner / f"Push-{config}.entitlements").open("wb") as stream:
            plistlib.dump({"aps-environment": environment}, stream)

    source = project.read_text()
    # Firebase Apple SDK 12 needs iOS 15 or newer. Keep higher targets intact.
    def deployment(match: re.Match) -> str:
        major = int(match.group(1).split(".")[0])
        return "IPHONEOS_DEPLOYMENT_TARGET = " + ("15.0" if major < 15 else match.group(1)) + ";"
    source = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = ([0-9.]+);", deployment, source)

    # Only modify the Runner target, not RunnerTests or extension targets.
    pattern = re.compile(r"(?m)^(\s*)(PRODUCT_BUNDLE_IDENTIFIER = " + re.escape(BUNDLE_ID) + r";)$")
    if "CODE_SIGN_ENTITLEMENTS = \"Runner/Push-$(CONFIGURATION).entitlements\";" not in source:
        source, count = pattern.subn(
            lambda m: m.group(1) + 'CODE_SIGN_ENTITLEMENTS = "Runner/Push-$(CONFIGURATION).entitlements";\n'
                      + m.group(1) + m.group(2), source)
        if count != 3:
            raise SystemExit(f"Unexpected Runner build settings: {count} bundle configurations")
    if source.count('CODE_SIGN_ENTITLEMENTS = "Runner/Push-$(CONFIGURATION).entitlements";') != 3:
        raise SystemExit("Runner push entitlement configuration incomplete")
    project.write_text(source)

    # Flutter may enable Swift Package Manager or CocoaPods depending on version.
    # If a Podfile exists, align the explicit minimum platform version.
    podfile = ios / "Podfile"
    if podfile.exists():
        text = podfile.read_text()
        match = re.search(r"(?m)^\s*#?\s*platform\s*:ios,\s*['\"]([0-9.]+)['\"]", text)
        if match:
            if match.group(0).lstrip().startswith("#") or int(match.group(1).split(".")[0]) < 15:
                text = text[:match.start()] + "platform :ios, '15.0'" + text[match.end():]
        else:
            text = "platform :ios, '15.0'\n" + text
        podfile.write_text(text)

    # A real Firebase iOS app must be registered later. An unsigned CI compile
    # works when all iOS-specific values are absent, but partial config fails.
    app_id = os.environ.get("FCM_IOS_APP_ID", "")
    api_key = os.environ.get("FCM_IOS_API_KEY", "")
    bundle_id = os.environ.get("FCM_IOS_BUNDLE_ID", "")
    if any((app_id, api_key, bundle_id)):
        if not all((app_id, api_key, bundle_id, os.environ.get("FCM_PROJECT_ID"),
                    os.environ.get("FCM_SENDER_ID"))):
            raise SystemExit("Incomplete public Firebase iOS configuration")
        if bundle_id != BUNDLE_ID or ":ios:" not in app_id:
            raise SystemExit("Firebase iOS application identity does not match Runner")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    prepare(parser.parse_args().root)
