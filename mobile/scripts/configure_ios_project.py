import pathlib
import re
import subprocess
import sys
from xml.etree import ElementTree as ET

BUNDLE_ID = "com.h2hfitness.h2hfitness"
DISPLAY_NAME = "H2HFİTNESS"
MIN_IOS = "13.0"
URL_SCHEME = "h2hfitness"

if len(sys.argv) < 2:
    raise SystemExit("Usage: python3 configure_ios_project.py <flutter_project_root>")

root = pathlib.Path(sys.argv[1]).resolve()
info_plist = root / "ios" / "Runner" / "Info.plist"
xcodeproj = root / "ios" / "Runner.xcodeproj"
podfile = root / "ios" / "Podfile"

if not info_plist.exists():
    raise SystemExit(f"Info.plist not found: {info_plist}")

import plistlib

with info_plist.open("rb") as f:
    data = plistlib.load(f)

data["CFBundleDisplayName"] = DISPLAY_NAME
data["ITSAppUsesNonExemptEncryption"] = False

url_types = data.setdefault("CFBundleURLTypes", [])
has_scheme = any(
    URL_SCHEME in (entry.get("CFBundleURLSchemes") or [])
    for entry in url_types
    if isinstance(entry, dict)
)
if not has_scheme:
    url_types.append({
        "CFBundleTypeRole": "Editor",
        "CFBundleURLName": BUNDLE_ID,
        "CFBundleURLSchemes": [URL_SCHEME],
    })

query_schemes = data.setdefault("LSApplicationQueriesSchemes", [])
if "tel" not in query_schemes:
    query_schemes.append("tel")

with info_plist.open("wb") as f:
    plistlib.dump(data, f)

launch_screen = root / "ios" / "Runner" / "Base.lproj" / "LaunchScreen.storyboard"
if launch_screen.exists():
    storyboard = ET.parse(launch_screen)
    for view in storyboard.findall(".//viewController/view[@key='view']"):
        background = view.find("./color[@key='backgroundColor']")
        if background is None:
            background = ET.SubElement(view, "color")
        background.attrib.clear()
        background.attrib.update(
            key="backgroundColor", colorSpace="custom", customColorSpace="sRGB",
            red=str(229 / 255), green=str(196 / 255), blue=str(169 / 255), alpha="1",
        )
    storyboard.write(launch_screen, encoding="utf-8", xml_declaration=True)

if podfile.exists():
    text = podfile.read_text(encoding="utf-8")
    updated = re.sub(
        r"(?m)^#\s*platform\s+:ios,\s*'[0-9.]+'",
        f"platform :ios, '{MIN_IOS}'",
        text,
    )
    if updated == text:
        updated = re.sub(
            r"(?m)^platform\s+:ios,\s*'[0-9.]+'",
            f"platform :ios, '{MIN_IOS}'",
            text,
        )
    podfile.write_text(updated, encoding="utf-8")

subprocess.run(
    [
        "ruby",
        "-rxcodeproj",
        "-e",
        """
p = Xcodeproj::Project.open(ARGV[0])
t = p.targets.find { |x| x.name == 'Runner' }
abort 'Runner target missing' unless t
min_ios = ARGV[2]
t.build_configurations.each do |c|
  c.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = ARGV[1]
  cur = c.build_settings['IPHONEOS_DEPLOYMENT_TARGET']
  if cur.nil? || Gem::Version.new(cur.to_s) < Gem::Version.new(min_ios)
    c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = min_ios
  end
end
p.build_configurations.each do |c|
  cur = c.build_settings['IPHONEOS_DEPLOYMENT_TARGET']
  if cur.nil? || Gem::Version.new(cur.to_s) < Gem::Version.new(min_ios)
    c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = min_ios
  end
end
p.save
""",
        str(xcodeproj),
        BUNDLE_ID,
        MIN_IOS,
    ],
    check=True,
)
print(f"Configured iOS project at {root} ({BUNDLE_ID}, iOS {MIN_IOS}+, scheme {URL_SCHEME}://)")
