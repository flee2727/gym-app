#!/usr/bin/env python3
"""Brand the launch screen that the OS displays before Flutter starts."""
import argparse
import subprocess
from pathlib import Path
from xml.etree import ElementTree as ET

BACKGROUND = '#090909'
WORDMARK_WIDTH = 164
WORDMARK_HEIGHT = 86


def render_wordmark(root: Path, output: Path, scale: int) -> None:
    subprocess.run([
        'rsvg-convert', '-w', str(WORDMARK_WIDTH * scale),
        '-h', str(WORDMARK_HEIGHT * scale),
        str(root / 'assets/branding/startup_wordmark.svg'), '-o', str(output),
    ], check=True)


def prepare_android(root: Path) -> None:
    res = root / 'android/app/src/main/res'
    wordmark_dir = res / 'drawable-xxxhdpi'
    wordmark_dir.mkdir(exist_ok=True)
    render_wordmark(root, wordmark_dir / 'splash_wordmark.png', 4)
    (res / 'drawable/splash_wordmark_centered.xml').write_text('''<bitmap
    xmlns:android="http://schemas.android.com/apk/res/android"
    android:gravity="center"
    android:src="@drawable/splash_wordmark" />
''')

    (res / 'values/splash_colors.xml').write_text(
        f'<resources><color name="splash_background">{BACKGROUND}</color></resources>\n',
    )

    layout = '''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />
    <item android:drawable="@drawable/splash_wordmark_centered" />
</layer-list>
'''
    for directory in ('drawable', 'drawable-v21'):
        (res / directory / 'launch_background.xml').write_text(layout)

    for directory in ('values', 'values-night'):
        source = res / directory / 'styles.xml'
        styles = ET.parse(source)
        normal_background = styles.find(
            "./style[@name='NormalTheme']/item[@name='android:windowBackground']",
        )
        normal_background.text = '@color/splash_background'
        styles.write(source, encoding='utf-8', xml_declaration=True)

        # Android 12+ draws its own splash using these dedicated attributes.
        launch = styles.find("./style[@name='LaunchTheme']")
        for name, value in (
            ('android:windowSplashScreenBackground', '@color/splash_background'),
            ('android:windowSplashScreenAnimatedIcon', '@drawable/splash_wordmark_centered'),
        ):
            ET.SubElement(launch, 'item', name=name).text = value
        target = res / f'{directory}-v31'
        target.mkdir(exist_ok=True)
        ET.indent(styles, space='    ')
        styles.write(target / 'styles.xml', encoding='utf-8', xml_declaration=True)


def prepare_ios(root: Path) -> None:
    runner = root / 'ios/Runner'
    images = runner / 'Assets.xcassets/LaunchImage.imageset'
    for scale, suffix in ((1, ''), (2, '@2x'), (3, '@3x')):
        render_wordmark(root, images / f'LaunchImage{suffix}.png', scale)

    screen = runner / 'Base.lproj/LaunchScreen.storyboard'
    storyboard = ET.parse(screen)
    color = storyboard.find(".//color[@key='backgroundColor']")
    channel = str(int(BACKGROUND[1:3], 16) / 255)
    color.attrib.update(red=channel, green=channel, blue=channel)
    image = storyboard.find(".//resources/image[@name='LaunchImage']")
    image.attrib.update(width=str(WORDMARK_WIDTH), height=str(WORDMARK_HEIGHT))
    storyboard.write(screen, encoding='utf-8', xml_declaration=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('platform', choices=('android', 'ios'))
    parser.add_argument('root', type=Path)
    args = parser.parse_args()
    if args.platform == 'android':
        prepare_android(args.root)
    else:
        prepare_ios(args.root)
