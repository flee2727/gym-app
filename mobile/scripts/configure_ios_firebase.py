import os
import plistlib
import pathlib
import subprocess
import sys

root = pathlib.Path(sys.argv[1]).resolve()
runner = root / "ios" / "Runner"
config = plistlib.loads(os.environ["FIREBASE_IOS_CONFIG"].encode())
bundle = "com.h2hfitness.h2hfitness"
if config.get("BUNDLE_ID") != bundle:
    raise SystemExit("Firebase iOS bundle ID mismatch")
aps_env = os.environ.get("IOS_APS_ENV", "development").strip().lower()
if aps_env not in ("development", "production"):
    raise SystemExit("IOS_APS_ENV must be 'development' or 'production'")
with (runner / "GoogleService-Info.plist").open("wb") as f:
    plistlib.dump(config, f)
with (runner / "Runner.entitlements").open("wb") as f:
    plistlib.dump({"aps-environment": aps_env}, f)
info = runner / "Info.plist"
with info.open("rb") as f:
    data = plistlib.load(f)
modes = data.setdefault("UIBackgroundModes", [])
if "remote-notification" not in modes:
    modes.append("remote-notification")
with info.open("wb") as f:
    plistlib.dump(data, f)
# Add the plist to the Xcode target resources using the xcodeproj gem.
subprocess.run(["ruby", "-rxcodeproj", "-e", """
p = Xcodeproj::Project.open(ARGV[0])
t = p.targets.find { |x| x.name == 'Runner' }
g = p.main_group.find_subpath('Runner', false)
abort 'Runner target/group missing' unless t && g
f = g.files.find { |x| x.path == 'GoogleService-Info.plist' } || g.new_file('GoogleService-Info.plist')
already = t.resources_build_phase.files_references.any? { |x| x && x.path == 'GoogleService-Info.plist' }
t.resources_build_phase.add_file_reference(f, true) unless already
t.build_configurations.each do |c|
  c.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = ARGV[1]
  c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
end
p.save
""", str(root / "ios/Runner.xcodeproj"), bundle], check=True)
print(f"Configured Firebase iOS push ({bundle}, aps-environment={aps_env})")

