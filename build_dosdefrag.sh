#!/bin/bash
# DOS-Defrag Bildschirmschoner: bauen und installieren mit  bash build_dosdefrag.sh
set -euo pipefail
NAME=DOSDefrag
TMP=$(mktemp -d)
B="$TMP/$NAME.saver"
mkdir -p "$B/Contents/MacOS"

cat > "$TMP/main.swift" <<'SWIFT'
import ScreenSaver

enum Cell { case free, used, done, fixed, bad, reading, writing }

@objc(DOSDefragView)
final class DOSDefragView: ScreenSaverView {
    let cols = 76, rows = 16
    var disk: [Cell] = []
    var targets: [Int] = [], sources: [Int] = []
    var ptr = 0, phase = 0, total = 0, moved = 0, pause = 0
    var started = Date(), ended: Date?
    var cw: CGFloat = 0, ch: CGFloat = 0, ox: CGFloat = 0, oy: CGFloat = 0
    var font = NSFont.monospacedSystemFont(ofSize: 12, weight: .bold)

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 0.12
        reset()
    }
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        animationTimeInterval = 0.12
        reset()
    }
    override var isFlipped: Bool { true }

    func reset() {
        disk = (0..<cols * rows).map { i in
            let r = Int.random(in: 0..<1000)
            if i < 40 || r < 12 { return .fixed }
            if r < 15 { return .bad }
            return r < (i < cols * rows / 2 ? 700 : 430) ? .used : .free
        }
        total = disk.filter { $0 == .used }.count
        ptr = 0; phase = 0; moved = 0; pause = 0
        started = Date(); ended = nil
    }

    func step() {
        switch phase {
        case 0: // lesen
            let remaining = disk[ptr...].filter { $0 == .used }.count
            if remaining == 0 {
                if ended == nil { ended = Date() }
                pause += 1
                if pause > 60 { reset() }
                return
            }
            let n = min(Int.random(in: 2...9), remaining)
            targets = []
            var i = ptr
            while targets.count < n && i < disk.count {
                if disk[i] == .used || disk[i] == .free { targets.append(i) }
                i += 1
            }
            let inPlace = targets.filter { disk[$0] == .used }
            let later = (i..<disk.count).filter { disk[$0] == .used }
            sources = Array(later.shuffled().prefix(targets.count - inPlace.count))
            for j in inPlace + sources { disk[j] = .reading }
        case 1: // schreiben
            for j in sources { disk[j] = .free }
            for j in targets { disk[j] = .writing }
        default:
            for j in targets { disk[j] = .done }
            moved += targets.count
            ptr = targets.last! + 1
            if ptr >= disk.count { ptr = disk.count - 1 }
        }
        phase = (phase + 1) % 3
    }

    override func animateOneFrame() {
        step()
        needsDisplay = true
    }

    func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
        NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
    }
    var blue: NSColor { rgb(0, 0, 170) }
    var grey: NSColor { rgb(170, 170, 170) }
    var yellow: NSColor { rgb(255, 255, 85) }

    func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: NSColor) {
        c.setFill()
        NSRect(x: ox + CGFloat(x) * cw, y: oy + CGFloat(y) * ch,
               width: CGFloat(w) * cw, height: CGFloat(h) * ch).fill()
    }
    func text(_ s: String, _ x: Int, _ y: Int, _ c: NSColor = .white) {
        let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: c]
        for (i, k) in s.enumerated() where k != " " {
            String(k).draw(at: NSPoint(x: ox + CGFloat(x + i) * cw, y: oy + CGFloat(y) * ch), withAttributes: a)
        }
    }
    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ title: String) {
        let line = String(repeating: "═", count: w - 2)
        text("╔" + line + "╗", x, y)
        text("╚" + line + "╝", x, y + h - 1)
        for r in 1..<(h - 1) { text("║", x, y + r); text("║", x + w - 1, y + r) }
        let t = " \(title) "
        let tx = x + (w - t.count) / 2
        fill(tx, y, t.count, 1, blue)
        text(t, tx, y, yellow)
    }
    // ein Block = eine Textzelle mit schmalem Spalt
    func block(_ x: Int, _ y: Int, _ c: Cell) {
        let r = NSRect(x: ox + CGFloat(x) * cw, y: oy + CGFloat(y) * ch, width: cw, height: ch)
            .insetBy(dx: cw * 0.08, dy: ch * 0.08)
        let color: NSColor
        var mark = ""
        switch c {
        case .free: color = rgb(85, 85, 255)
        case .used: color = .white
        case .done: color = yellow
        case .fixed: color = grey; mark = "X"
        case .bad: color = rgb(170, 0, 0); mark = "B"
        case .reading: color = rgb(85, 255, 85); mark = "r"
        case .writing: color = rgb(255, 85, 85); mark = "W"
        }
        color.setFill()
        if c == .free {
            r.insetBy(dx: r.width * 0.3, dy: r.height * 0.38).fill()
        } else {
            r.fill()
            if !mark.isEmpty { text(mark, x, y, .black) }
        }
    }

    override func draw(_ rect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        // 80 x 28 Zeichen, Seitenverhaeltnis 1:1.8
        cw = min(bounds.width / 80, bounds.height / (28 * 1.8))
        ch = cw * 1.8
        ox = (bounds.width - 80 * cw) / 2
        oy = (bounds.height - 28 * ch) / 2
        font = NSFont(name: "Menlo-Bold", size: cw * 1.6) ?? NSFont.monospacedSystemFont(ofSize: cw * 1.6, weight: .bold)

        fill(0, 0, 80, 28, blue)
        fill(0, 0, 80, 1, grey)
        text("Optimieren", 2, 0, .black)
        text("Laufwerk C:", 67, 0, .black)

        for (i, c) in disk.enumerated() { block(2 + i % cols, 2 + i / cols, c) }

        box(1, 19, 39, 7, "Fortschritt")
        let p = total == 0 ? 1.0 : min(1.0, Double(moved) / Double(total))
        text("Cluster \(moved) von \(total)", 3, 20)
        text("\(Int(p * 100))%", 34, 20)
        let n = Int(p * 35)
        text(String(repeating: "█", count: n) + String(repeating: "░", count: 35 - n), 3, 22, yellow)
        let s = Int((ended ?? Date()).timeIntervalSince(started))
        text(String(format: "Laufzeit  %02d:%02d", s / 60, s % 60), 3, 24)

        box(41, 19, 38, 7, "Legende")
        let legend: [(Cell, String)] = [(.used, "belegt"), (.done, "optimiert"), (.reading, "lesen"),
                                        (.writing, "schreiben"), (.fixed, "fixiert"), (.bad, "defekt"), (.free, "frei")]
        for (i, e) in legend.enumerated() {
            let x = 44 + (i % 2) * 17, y = 20 + i / 2
            block(x, y, e.0)
            text(e.1, x + 2, y)
        }

        fill(0, 27, 80, 1, grey)
        let status = ended != nil ? "Fertig. Neustart folgt ..." : ["Lese ...", "Schreibe ...", "Aktualisiere FAT ..."][(phase + 2) % 3]
        text(status, 2, 27, .black)
    }
}
SWIFT

cat > "$B/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$NAME</string>
<key>CFBundleExecutable</key><string>$NAME</string>
<key>CFBundleIdentifier</key><string>local.dosdefrag</string>
<key>CFBundlePackageType</key><string>BNDL</string>
<key>CFBundleVersion</key><string>1.0</string>
<key>NSPrincipalClass</key><string>DOSDefragView</string>
</dict></plist>
PLIST

for ARCH in arm64 x86_64; do
  swiftc -O -emit-library -module-name $NAME -target $ARCH-apple-macos12 \
    -framework ScreenSaver -framework AppKit "$TMP/main.swift" -o "$TMP/$ARCH"
done
lipo -create "$TMP/arm64" "$TMP/x86_64" -output "$B/Contents/MacOS/$NAME"
codesign --force --sign - "$B"

DEST="$HOME/Library/Screen Savers"
mkdir -p "$DEST"
rm -rf "$DEST/$NAME.saver"
cp -R "$B" "$DEST/"
rm -rf "$TMP"
echo "Installiert: $DEST/$NAME.saver"
