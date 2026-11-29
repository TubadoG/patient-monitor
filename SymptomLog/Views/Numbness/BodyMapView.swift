import SwiftUI

/// Draws the body regions for 1 view. The caller sets the frame.
struct BodyMapCanvas: View {
    let view: BodyView
    var fill: (RegionID) -> Color
    var showSideLabels = true

    var body: some View {
        Canvas { ctx, size in
            let t = Self.transform(for: size)
            for r in RegionID.all where r.view == view {
                let p = BodyGeometry.paths[r]!.applying(t)
                ctx.fill(p, with: .color(fill(r)))
                ctx.stroke(p, with: .color(.secondary.opacity(0.45)), lineWidth: 0.8)
            }
            if showSideLabels {
                let (l, r) = view == .front ? ("Your\nright", "Your\nleft") : ("Your\nleft", "Your\nright")
                let style = { (s: String) in Text(s).font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
                ctx.draw(style(l), at: CGPoint(x: 22, y: 26).applying(t))
                ctx.draw(style(r), at: CGPoint(x: 178, y: 26).applying(t))
            }
        }
    }

    static func transform(for size: CGSize) -> CGAffineTransform {
        let s = min(size.width / BodyGeometry.size.width, size.height / BodyGeometry.size.height)
        let dx = (size.width - BodyGeometry.size.width * s) / 2
        let dy = (size.height - BodyGeometry.size.height * s) / 2
        return CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: dx, ty: dy)
    }
}

/// Tap a region to mark or unmark it. Drag across regions to mark (or unmark) several.
struct BodyMapPicker: View {
    let view: BodyView
    @Binding var selected: [RegionID]

    @State private var addMode: Bool?
    @State private var touched: Set<RegionID> = []

    var body: some View {
        GeometryReader { geo in
            BodyMapCanvas(view: view, fill: { selected.contains($0) ? Color.red.opacity(0.8) : Color(.systemGray5) })
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            let p = v.location.applying(BodyMapCanvas.transform(for: geo.size).inverted())
                            guard let r = BodyGeometry.region(at: p, view: view), !touched.contains(r) else { return }
                            touched.insert(r)
                            if addMode == nil { addMode = !selected.contains(r) }
                            if addMode == true {
                                if !selected.contains(r) { selected.append(r) }
                            } else {
                                selected.removeAll { $0 == r }
                            }
                        }
                        .onEnded { _ in
                            addMode = nil
                            touched = []
                        }
                )
        }
        .sensoryFeedback(.selection, trigger: selected.count)
        .accessibilityLabel("Body map, \(view.label.lowercased()) view")
        .accessibilityValue(selected.filter { $0.view == view }.map(\.label).joined(separator: ", "))
    }
}

/// Front and back views colored by how often each region was marked.
struct BodyHeatMap: View {
    let counts: [RegionID: Int]
    var showSideLabels = true

    var body: some View {
        let maxCount = max(counts.values.max() ?? 0, 1)
        HStack(spacing: 12) {
            ForEach(BodyView.allCases) { v in
                VStack(spacing: 4) {
                    BodyMapCanvas(view: v, fill: { r in
                        let c = counts[r] ?? 0
                        return c == 0 ? Color(.systemGray5) : Color.red.opacity(0.25 + 0.75 * Double(c) / Double(maxCount))
                    }, showSideLabels: showSideLabels)
                    .aspectRatio(BodyGeometry.size.width / BodyGeometry.size.height, contentMode: .fit)
                    Text(v.label).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    static func counts(for episodes: [Episode]) -> [RegionID: Int] {
        episodes.flatMap(\.areas).reduce(into: [:]) { $0[$1.region, default: 0] += 1 }
    }
}
