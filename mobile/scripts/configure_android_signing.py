#!/usr/bin/env python3
"""Inject a release keystore into a generated Flutter Android project.

Reads secrets from environment variables and never prints their values:
  ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD,
  ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

REQUIRED = (
    "ANDROID_KEYSTORE_PATH",
    "ANDROID_KEYSTORE_PASSWORD",
    "ANDROID_KEY_ALIAS",
    "ANDROID_KEY_PASSWORD",
)


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: configure_android_signing.py <flutter_project_root>")
        return 2
    missing = [name for name in REQUIRED if not os.environ.get(name)]
    if missing:
        print("Missing signing secrets: " + ", ".join(missing))
        return 1

    root = Path(sys.argv[1]).resolve()
    app_gradle = root / "android" / "app" / "build.gradle.kts"
    key_properties = root / "android" / "key.properties"
    if not app_gradle.exists():
        print(f"Android Gradle file not found: {app_gradle}")
        return 1

    keystore = Path(os.environ["ANDROID_KEYSTORE_PATH"]).resolve()
    if not keystore.is_file():
        print(f"Keystore file not found: {keystore}")
        return 1

    key_properties.write_text(
        "\n".join(
            [
                f"storeFile={keystore}",
                f"storePassword={os.environ['ANDROID_KEYSTORE_PASSWORD']}",
                f"keyAlias={os.environ['ANDROID_KEY_ALIAS']}",
                f"keyPassword={os.environ['ANDROID_KEY_PASSWORD']}",
                "",
            ]
        )
    )

    source = app_gradle.read_text()
    if 'signingConfigs.getByName("release")' not in source:
        if "import java.io.FileInputStream" not in source:
            source = "import java.io.FileInputStream\nimport java.util.Properties\n\n" + source
        signing_block = '''
    signingConfigs {
        create("release") {
            val propertiesFile = rootProject.file("key.properties")
            if (propertiesFile.exists()) {
                val properties = Properties()
                FileInputStream(propertiesFile).use { stream -> properties.load(stream) }
                storeFile = file(properties.getProperty("storeFile"))
                storePassword = properties.getProperty("storePassword")
                keyAlias = properties.getProperty("keyAlias")
                keyPassword = properties.getProperty("keyPassword")
            }
        }
    }
'''
        if "\nandroid {" not in source:
            print("Could not locate the android block in build.gradle.kts")
            return 1
        source = source.replace("\nandroid {", "\nandroid {" + signing_block, 1)
        if 'signingConfig = signingConfigs.getByName("debug")' not in source:
            print("Could not locate the generated debug signing config")
            return 1
        source = source.replace(
            'signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = signingConfigs.getByName("release")',
            1,
        )
        app_gradle.write_text(source)

    print("Release signing configured.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
