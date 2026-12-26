#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DISPLAY_NAME="WhereIsPP"
EXECUTABLE_NAME="WhereIsPP"
BUNDLE_ID="com.personal.whereispp"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_DISPLAY_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

INSTALL_TO_APPLICATIONS=false
if [[ "${1:-}" == "--install" ]]; then
    INSTALL_TO_APPLICATIONS=true
fi

echo "==> Building release binary..."
cd "$ROOT_DIR"
SWIFT_BUILD_ARGS=(-c release)
if [[ "${SWIFT_DISABLE_SANDBOX:-0}" == "1" ]]; then
    SWIFT_BUILD_ARGS+=(--disable-sandbox)
fi
swift build "${SWIFT_BUILD_ARGS[@]}"

BIN_PATH="$(swift build "${SWIFT_BUILD_ARGS[@]}" --show-bin-path)/$EXECUTABLE_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: Built executable not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> Assembling ${APP_DISPLAY_NAME}.app..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$EXECUTABLE_NAME"
chmod +x "$MACOS_DIR/$EXECUTABLE_NAME"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_DISPLAY_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXECUTABLE_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_DISPLAY_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSDesktopFolderUsageDescription</key>
    <string>WhereIsPP shows your files in search and your recent screenshots.</string>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>WhereIsPP shows your files in search and your recent screenshots.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Generating AppIcon.icns..."
swift - "$RESOURCES_DIR/AppIcon.icns" <<'SWIFT'
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let outputPath = CommandLine.arguments[1]
let entries: [(String, Int)] = [
    ("icp4", 16),
    ("ic11", 32),
    ("icp5", 32),
    ("ic12", 64),
    ("icp6", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

let colorSpace = CGColorSpaceCreateDeviceRGB()

func renderPNG(px: Int) -> Data {
    let f = CGFloat(px)
    guard let ctx = CGContext(
        data: nil,
        width: px,
        height: px,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset = f * 0.08
    let bgRect = CGRect(x: inset, y: inset, width: f - inset * 2, height: f - inset * 2)
    let corner = bgRect.width * 0.225
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let gradColors = [
        CGColor(red: 0.13, green: 0.16, blue: 0.25, alpha: 1.0),
        CGColor(red: 0.24, green: 0.34, blue: 0.64, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: bgRect.minX, y: bgRect.maxY),
            end: CGPoint(x: bgRect.maxX, y: bgRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    ctx.setLineWidth(max(1.0, f * 0.016))
    ctx.strokePath()

    let strokeW = max(1.6, f * 0.072)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)

    let lensCenter = CGPoint(x: f * 0.455, y: f * 0.555)
    let lensRadius = f * 0.175
    ctx.addEllipse(in: CGRect(
        x: lensCenter.x - lensRadius,
        y: lensCenter.y - lensRadius,
        width: lensRadius * 2,
        height: lensRadius * 2
    ))
    ctx.strokePath()

    let angle = -CGFloat.pi / 4.0
    let handleStart = CGPoint(
        x: lensCenter.x + cos(angle) * (lensRadius + strokeW * 0.35),
        y: lensCenter.y + sin(angle) * (lensRadius + strokeW * 0.35)
    )
    let handleEnd = CGPoint(x: f * 0.72, y: f * 0.29)
    ctx.move(to: handleStart)
    ctx.addLine(to: handleEnd)
    ctx.strokePath()

    let spCenter = CGPoint(x: f * 0.27, y: f * 0.73)
    let spOuter = f * 0.075
    let spInner = spOuter * 0.28
    let sparkle = CGMutablePath()
    for i in 0..<8 {
        let a = CGFloat(i) * (.pi / 4.0)
        let r = (i % 2 == 0) ? spOuter : spInner
        let pt = CGPoint(x: spCenter.x + cos(a) * r, y: spCenter.y + sin(a) * r)
        if i == 0 { sparkle.move(to: pt) } else { sparkle.addLine(to: pt) }
    }
    sparkle.closeSubpath()
    ctx.setFillColor(CGColor(red: 0.72, green: 0.86, blue: 1.0, alpha: 0.95))
    ctx.addPath(sparkle)
    ctx.fillPath()

    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to make CGImage")
    }

    let data = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Failed to create PNG destination")
    }
    CGImageDestinationAddImage(dest, cgImage, nil)
    guard CGImageDestinationFinalize(dest) else {
        fatalError("Failed to finalize PNG")
    }
    return data as Data
}

var cache: [Int: Data] = [:]
var body = Data()

for (tag, px) in entries {
    let png = cache[px] ?? {
        let rendered = renderPNG(px: px)
        cache[px] = rendered
        return rendered
    }()
    body.append(contentsOf: tag.utf8)
    var chunkLen = UInt32(8 + png.count).bigEndian
    body.append(Data(bytes: &chunkLen, count: 4))
    body.append(png)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
var totalLen = UInt32(8 + body.count).bigEndian
icns.append(Data(bytes: &totalLen, count: 4))
icns.append(body)

try icns.write(to: URL(fileURLWithPath: outputPath))
SWIFT

# Signs with the certificate from make-signing-certificate.sh when this Mac has it, so macOS keeps
# treating new builds as the same app. Without it, or with ADHOC_SIGN=1, signs ad hoc.
SIGN_IDENTITY="-"
if [[ "${ADHOC_SIGN:-0}" != "1" ]]; then
    SIGN_IDENTITY="$(security find-identity -p codesigning "$HOME/Library/Keychains/login.keychain-db" \
        | awk '/"WhereIsPP Local Signing"/ { print $2; exit }')"
    SIGN_IDENTITY="${SIGN_IDENTITY:--}"
fi
if [[ "$SIGN_IDENTITY" == "-" ]]; then
    echo "==> Codesigning ad hoc..."
else
    echo "==> Codesigning with your local certificate..."
fi
codesign --force --deep --timestamp=none --sign "$SIGN_IDENTITY" "$APP_BUNDLE"

echo "==> Verifying bundle..."
codesign --verify --deep --strict "$APP_BUNDLE"
file "$MACOS_DIR/$EXECUTABLE_NAME"

if [[ "$INSTALL_TO_APPLICATIONS" == "true" ]]; then
    echo "==> Installing to /Applications/${APP_DISPLAY_NAME}.app..."
    rm -rf "/Applications/${APP_DISPLAY_NAME}.app"
    cp -R "$APP_BUNDLE" "/Applications/${APP_DISPLAY_NAME}.app"
    echo "Installed: /Applications/${APP_DISPLAY_NAME}.app"
fi

echo "Done: $APP_BUNDLE"
