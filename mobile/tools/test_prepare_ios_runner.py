import os
import plistlib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from prepare_ios_runner import BUNDLE_ID, prepare

class RunnerTest(unittest.TestCase):
    def test_runner_configuration_is_private_and_idempotent(self):
        with tempfile.TemporaryDirectory() as directory, patch.dict(os.environ, {}, clear=True):
            root = Path(directory)
            runner = root / "ios/Runner"
            project = root / "ios/Runner.xcodeproj/project.pbxproj"
            runner.mkdir(parents=True)
            project.parent.mkdir(parents=True)
            (runner / "Info.plist").write_bytes(plistlib.dumps({"UIBackgroundModes": ["audio"]}))
            project.write_text(("        PRODUCT_BUNDLE_IDENTIFIER = " + BUNDLE_ID + ";\n") * 3
                               + "        PRODUCT_BUNDLE_IDENTIFIER = " + BUNDLE_ID + ".RunnerTests;\n"
                               + "        IPHONEOS_DEPLOYMENT_TARGET = 13.0;\n")
            (root / "ios/Podfile").write_text("# platform :ios, '13.0'\n")
            prepare(root)
            prepare(root)
            values = plistlib.loads((runner / "Info.plist").read_bytes())
            self.assertFalse(values["FirebaseMessagingAutoInitEnabled"])
            self.assertTrue(values["FirebaseAppDelegateProxyEnabled"])
            self.assertEqual(values["UIBackgroundModes"].count("remote-notification"), 1)
            self.assertEqual(values["UIBackgroundModes"].count("audio"), 1)
            self.assertEqual(len(values["CFBundleURLTypes"]), 1)
            self.assertEqual(project.read_text().count("CODE_SIGN_ENTITLEMENTS"), 3)
            self.assertIn("IPHONEOS_DEPLOYMENT_TARGET = 15.0;", project.read_text())
            for config, env in (("Debug","development"),("Profile","production"),("Release","production")):
                self.assertEqual(plistlib.loads((runner / f"Push-{config}.entitlements").read_bytes()),
                                 {"aps-environment": env})

if __name__ == "__main__":
    unittest.main()
