#!/usr/bin/env python3
"""Apply the H2HFITNESS Android configuration to a generated Flutter project."""
from __future__ import annotations

import argparse
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

BUNDLE_ID = "com.h2hfitness.h2hfitness"
APP_LABEL = "H2HFİTNESS"
ANDROID_NS = "{http://schemas.android.com/apk/res/android}"
REPO_ROOT = Path(__file__).resolve().parents[2]
SUPPORT = REPO_ROOT / "mobile" / "android_support"


def patch_gradle(app_gradle: Path) -> None:
    source = app_gradle.read_text()
    for current, replacement in (
        ("compileSdk = flutter.compileSdkVersion", "compileSdk = 36"),
        ("minSdk = flutter.minSdkVersion", "minSdk = 26"),
    ):
        if replacement in source:
            continue
        if current not in source:
            raise SystemExit(f"Could not locate {current!r} in {app_gradle}")
        source = source.replace(current, replacement, 1)
    if BUNDLE_ID not in source:
        source = re.sub(
            r'applicationId\s*=\s*"[^"]+"',
            f'applicationId = "{BUNDLE_ID}"',
            source,
            count=1,
        )
    if "isMinifyEnabled = true" not in source:
        release = re.search(r"release\s*\{", source)
        if release is None:
            raise SystemExit("Could not locate the release build type in app/build.gradle.kts")
        r8_block = (
            "\n            isMinifyEnabled = true"
            "\n            isShrinkResources = true"
            '\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
        )
        source = source[: release.end()] + r8_block + source[release.end() :]
    app_gradle.write_text(source)


def patch_proguard(android_root: Path) -> None:
    (android_root / "app" / "proguard-rules.pro").write_text(
        (SUPPORT / "proguard-rules.pro").read_text()
    )


def patch_manifest(manifest: Path) -> None:
    content = manifest.read_text()
    content = re.sub(r'android:label="[^"]*"', f'android:label="{APP_LABEL}"', content, count=1)
    if "flutter_deeplinking_enabled" not in content:
        metadata = (
            '    <meta-data android:name="flutter_deeplinking_enabled" '
            'android:value="false" />'
        )
        content = content.replace("</activity>", metadata + "\n        </activity>", 1)
    if 'android:scheme="h2hfitness"' not in content:
        deep_link_filter = """
                <intent-filter>
                    <action android:name="android.intent.action.VIEW" />
                    <category android:name="android.intent.category.DEFAULT" />
                    <category android:name="android.intent.category.BROWSABLE" />
                    <data android:scheme="h2hfitness" android:host="login-callback" />
                </intent-filter>
        """
        content = content.replace("</activity>", deep_link_filter + "\n        </activity>", 1)
    if "com.google.android.apps.healthdata" not in content:
        package_query = '    <package android:name="com.google.android.apps.healthdata" />'
        if "<queries>" in content:
            content = content.replace("<queries>", "<queries>\n    " + package_query, 1)
        else:
            content = content.replace(
                "<application", "<queries>\n" + package_query + "\n</queries>\n    <application", 1
            )
    query_intents = """
    <intent>
        <action android:name="android.intent.action.VIEW" />
        <data android:scheme="https" />
    </intent>
    <intent>
        <action android:name="android.intent.action.DIAL" />
        <data android:scheme="tel" />
    </intent>
    <intent>
        <action android:name="android.intent.action.SENDTO" />
        <data android:scheme="mailto" />
    </intent>"""
    if "android.intent.action.SENDTO" not in content:
        content = content.replace("</queries>", query_intents + "\n</queries>", 1)
    permissions = [
        "android.permission.ACTIVITY_RECOGNITION",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.health.READ_STEPS",
        "android.permission.health.READ_DISTANCE",
        "android.permission.health.READ_RESTING_HEART_RATE",
        "android.permission.health.READ_HEART_RATE",
        "android.permission.health.READ_SLEEP",
        "android.permission.health.READ_EXERCISE",
    ]
    for permission in permissions:
        if permission in content:
            continue
        content = content.replace(
            "<application",
            f'    <uses-permission android:name="{permission}" />\n    <application',
            1,
        )
    rationale = """
        <activity android:name=".HealthPrivacyActivity" android:exported="true">
            <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" />
            </intent-filter>
        </activity>
        <activity-alias android:name=".ViewPermissionUsageActivity"
            android:exported="true"
            android:targetActivity=".HealthPrivacyActivity"
            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
            <intent-filter>
                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE" />
                <category android:name="android.intent.category.HEALTH_PERMISSIONS" />
            </intent-filter>
        </activity-alias>
    """
    if "ViewPermissionUsageActivity" not in content:
        content = content.replace("</application>", rationale + "\n    </application>", 1)

    root = ET.fromstring(content)
    assert root.find(
        f"./queries/package[@{ANDROID_NS}name='com.google.android.apps.healthdata']"
    ) is not None
    assert root.find(
        f"./application/activity-alias[@{ANDROID_NS}name='.ViewPermissionUsageActivity']"
    ) is not None
    manifest.write_text(content)


def patch_kotlin(android_root: Path) -> None:
    main_activity = next((android_root / "app/src/main/kotlin").rglob("MainActivity.kt"))
    package_line = next(
        line for line in main_activity.read_text().splitlines() if line.startswith("package ")
    )
    main_activity.write_text(package_line + "\n" + (SUPPORT / "MainActivity.kt").read_text())
    (main_activity.parent / "HealthPrivacyActivity.kt").write_text(
        package_line + "\n" + (SUPPORT / "HealthPrivacyActivity.kt").read_text()
    )


def configure_firebase(android_root: Path, config_path: Path) -> None:
    config = json.loads(config_path.read_text())
    packages = [
        client["client_info"]["android_client_info"]["package_name"]
        for client in config.get("client", [])
    ]
    if BUNDLE_ID not in packages:
        raise SystemExit("Firebase Android config does not contain the H2HFITNESS package")
    (android_root / "app" / "google-services.json").write_text(json.dumps(config))
    plugins = [
        (android_root / "settings.gradle.kts",
         'id("com.google.gms.google-services") version "4.4.2" apply false'),
        (android_root / "app" / "build.gradle.kts",
         'id("com.google.gms.google-services")'),
    ]
    for path, plugin in plugins:
        content = path.read_text()
        if "com.google.gms.google-services" in content:
            continue
        path.write_text(content.replace("plugins {", "plugins {\n    " + plugin, 1))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("project_root", type=Path)
    parser.add_argument("--firebase-config", type=Path)
    args = parser.parse_args()

    android_root = args.project_root.resolve() / "android"
    if not android_root.exists():
        raise SystemExit(f"Android project not found: {android_root}")

    patch_gradle(android_root / "app" / "build.gradle.kts")
    patch_proguard(android_root)
    patch_manifest(android_root / "app" / "src" / "main" / "AndroidManifest.xml")
    patch_kotlin(android_root)
    if args.firebase_config:
        configure_firebase(android_root, args.firebase_config)

    print("Android project configured for H2HFITNESS.")


if __name__ == "__main__":
    sys.exit(main())
