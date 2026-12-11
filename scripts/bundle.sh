#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="CleanMac"
BUILD_DIR="$ROOT_DIR/.build/release"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

echo "Building $APP_NAME (release)..."
cd "$ROOT_DIR"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/cleanmac-module-cache}"
export TMPDIR="${TMPDIR:-/tmp}"
swift build -c release --disable-sandbox -Xswiftc -module-cache-path -Xswiftc "$CLANG_MODULE_CACHE_PATH" --product "$APP_NAME"

echo "Creating $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

cp "$BUILD_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate crisp vector macOS app icon (.icns) using Swift + AppKit
swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" - "$RES_DIR/AppIcon.icns" << 'SWIFT'
import AppKit

let outPath = CommandLine.arguments[1]
let entries: [(String, CGFloat)] = [
    ("ic11", 32),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

func renderPNG(size: CGFloat) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.08
    let roundedRect = rect.insetBy(dx: inset, dy: inset)
    let corner = size * 0.22
    let bgPath = NSBezierPath(roundedRect: roundedRect, xRadius: corner, yRadius: corner)

    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.78, blue: 0.96, alpha: 1.0),
        NSColor(calibratedRed: 0.56, green: 0.30, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.92, green: 0.26, blue: 0.64, alpha: 1.0)
    ])!
    gradient.draw(in: bgPath, angle: -45)

    let ringInset = size * 0.19
    let ring = NSBezierPath(ovalIn: rect.insetBy(dx: ringInset, dy: ringInset))
    NSColor.white.withAlphaComponent(0.24).setStroke()
    ring.lineWidth = max(1.5, size * 0.03)
    ring.stroke()

    let symConfig = NSImage.SymbolConfiguration(pointSize: size * 0.38, weight: .bold)
    if let sym = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)?
        .withSymbolConfiguration(symConfig) {
        let tinted = NSImage(size: sym.size)
        tinted.lockFocus()
        NSColor.white.set()
        let symBounds = NSRect(origin: .zero, size: sym.size)
        sym.draw(in: symBounds)
        symBounds.fill(using: .sourceAtop)
        tinted.unlockFocus()

        let drawRect = NSRect(
            x: (size - sym.size.width) / 2,
            y: (size - sym.size.height) / 2,
            width: sym.size.width,
            height: sym.size.height
        )
        tinted.draw(in: drawRect)
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var body = Data()
for (osType, size) in entries {
    let png = renderPNG(size: size)
    var chunkLen = UInt32(8 + png.count).bigEndian
    body.append(contentsOf: osType.utf8)
    withUnsafeBytes(of: &chunkLen) { body.append(contentsOf: $0) }
    body.append(png)
}

var icns = Data("icns".utf8)
var totalLen = UInt32(8 + body.count).bigEndian
withUnsafeBytes(of: &totalLen) { icns.append(contentsOf: $0) }
icns.append(body)
try! icns.write(to: URL(fileURLWithPath: outPath))
SWIFT
rm -rf "$DIST_DIR/AppIcon.iconset"

cat > "$CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>CleanMac</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.CleanMac</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>CleanMac</string>
    <key>CFBundleDisplayName</key>
    <string>CleanMac</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

echo "Ad-hoc signing $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "Done! App bundle created at:"
echo "  $APP_BUNDLE"
echo ""
echo "To install to /Applications:"
echo "  cp -R \"$APP_BUNDLE\" /Applications/"
