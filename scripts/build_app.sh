#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Building QSLnote (release)..."
swift build -c release

APP_DIR="$ROOT_DIR/dist/QSLnote.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RES_DIR"

BIN_PATH="$(swift build -c release --show-bin-path)/QSLnote"
cp "$BIN_PATH" "$MACOS_DIR/QSLnote"
chmod +x "$MACOS_DIR/QSLnote"

# Generate AppIcon.icns via Swift + CoreGraphics before writing Info.plist
ICONSET_DIR="$ROOT_DIR/dist/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

echo "==> Generating AppIcon.icns..."
ICONSET_DIR="$ICONSET_DIR" swift -e '
import Foundation
import AppKit

let outDir = ProcessInfo.processInfo.environment["ICONSET_DIR"]!
let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, sz) in sizes {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(sz),
        pixelsHigh: Int(sz),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let rect = NSRect(x: 0, y: 0, width: sz, height: sz)
    let inset = sz * 0.06
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let bgPath = NSBezierPath(roundedRect: cardRect, xRadius: sz * 0.22, yRadius: sz * 0.22)
    let grad = NSGradient(starting: NSColor(srgbRed: 0.08, green: 0.24, blue: 0.56, alpha: 1),
                          ending: NSColor(srgbRed: 0.14, green: 0.45, blue: 0.85, alpha: 1))!
    grad.draw(in: bgPath, angle: -45)

    // Draw QSL text
    let font = NSFont.systemFont(ofSize: sz * 0.30, weight: .heavy)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white
    ]
    let text = "QSL" as NSString
    let ts = text.size(withAttributes: attrs)
    text.draw(at: NSPoint(x: (sz - ts.width) / 2, y: (sz - ts.height) / 2 + sz * 0.06), withAttributes: attrs)

    // Morse "・ー" (dot + dash) under QSL
    NSColor(srgbRed: 0.99, green: 0.78, blue: 0.25, alpha: 1).setFill()
    let dotSize = sz * 0.095
    let gap = sz * 0.085
    let dashWidth = sz * 0.34
    let totalWidth = dotSize + gap + dashWidth
    let startX = (sz - totalWidth) / 2
    let morseY = sz * 0.21
    NSBezierPath(ovalIn: NSRect(x: startX, y: morseY, width: dotSize, height: dotSize)).fill()
    NSBezierPath(
        roundedRect: NSRect(x: startX + dotSize + gap, y: morseY, width: dashWidth, height: dotSize),
        xRadius: dotSize / 2,
        yRadius: dotSize / 2
    ).fill()

    NSGraphicsContext.restoreGraphicsState()
    if let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
    }
}
'
iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"
test -f "$RES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

cat > "$CONTENTS_DIR/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ja</string>
    <key>CFBundleExecutable</key>
    <string>QSLnote</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.eduyh.QSLnote</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>QSLnote</string>
    <key>CFBundleDisplayName</key>
    <string>QSLnote</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon.icns</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocationUsageDescription</key>
    <string>現在地から自局のグリッドロケーター（GL）・運用場所（QTH）・JCC/JCGを自動入力するために位置情報を利用します。</string>
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>現在地から自局のグリッドロケーター（GL）・運用場所（QTH）・JCC/JCGを自動入力するために位置情報を利用します。</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>無線機からのモールス信号（CW）をリアルタイムでデコードするためにマイク入力を利用します。</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>ADIF Amateur Radio Log</string>
            <key>CFBundleTypeRole</key>
            <string>Editor</string>
            <key>CFBundleTypeExtensions</key>
            <array>
                <string>adi</string>
                <string>adif</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

echo "==> Ad-hoc signing app bundle..."
codesign --force --deep --sign - "$APP_DIR"

touch "$APP_DIR" "$CONTENTS_DIR/Info.plist" "$RES_DIR/AppIcon.icns"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "$LSREGISTER" ]; then
    "$LSREGISTER" -f "$APP_DIR" >/dev/null 2>&1 || true
fi

echo "==> Done! App bundle created at: $APP_DIR"
