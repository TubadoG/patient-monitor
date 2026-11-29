import SwiftUI

enum BodyView: String, CaseIterable, Identifiable, Codable {
    case front, back
    var id: String { rawValue }
    var label: String { self == .front ? "Front" : "Back" }
}

/// Side of HER body (not the side of the screen).
enum BodySide: String, Codable {
    case left, right, center
}

enum BodySlot: String, CaseIterable, Codable {
    case head, neck, shoulder, chest, abdomen, pelvis, upperArm, forearm, hand, thigh, lowerLeg, foot

    var isCenter: Bool { self == .neck }

    func name(_ v: BodyView) -> String {
        switch (self, v) {
        case (.head, .front): "face"
        case (.head, .back): "back of head"
        case (.neck, .front): "front of neck"
        case (.neck, .back): "back of neck"
        case (.shoulder, _): "shoulder"
        case (.chest, .front): "chest"
        case (.chest, .back): "upper back"
        case (.abdomen, .front): "belly"
        case (.abdomen, .back): "lower back"
        case (.pelvis, .front): "hip / groin"
        case (.pelvis, .back): "buttock"
        case (.upperArm, .front): "upper arm (front)"
        case (.upperArm, .back): "upper arm (back)"
        case (.forearm, .front): "forearm (inner)"
        case (.forearm, .back): "forearm (outer)"
        case (.hand, .front): "palm / fingers"
        case (.hand, .back): "back of hand"
        case (.thigh, .front): "thigh (front)"
        case (.thigh, .back): "thigh (back)"
        case (.lowerLeg, .front): "shin"
        case (.lowerLeg, .back): "calf"
        case (.foot, .front): "top of foot"
        case (.foot, .back): "heel / sole"
        }
    }
}

struct RegionID: Hashable, Codable, Identifiable {
    var view: BodyView
    var slot: BodySlot
    var side: BodySide

    var id: String { "\(view.rawValue).\(slot.rawValue).\(side.rawValue)" }

    var label: String {
        let n = slot.name(view)
        switch side {
        case .center: return n.prefix(1).uppercased() + n.dropFirst()
        case .left: return "Left " + n
        case .right: return "Right " + n
        }
    }

    static let all: [RegionID] = BodyView.allCases.flatMap { v in
        BodySlot.allCases.flatMap { s in
            s.isCenter
                ? [RegionID(view: v, slot: s, side: .center)]
                : [RegionID(view: v, slot: s, side: .left), RegionID(view: v, slot: s, side: .right)]
        }
    }
}

/// Region shapes in a 200 x 440 unit space.
/// Front view: her right side is on the left of the screen. Back view: her left side is on the left.
enum BodyGeometry {
    static let size = CGSize(width: 200, height: 440)

    static let paths: [RegionID: Path] = Dictionary(uniqueKeysWithValues: RegionID.all.map { ($0, makePath($0)) })

    private static let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 200, ty: 0)

    /// Shapes for paired parts, drawn on the left of the screen.
    private static func pairedShape(_ slot: BodySlot) -> Path? {
        switch slot {
        case .shoulder: Path(roundedRect: CGRect(x: 46, y: 72, width: 28, height: 26), cornerRadius: 12)
        case .upperArm: Path(roundedRect: CGRect(x: 46, y: 101, width: 22, height: 72), cornerRadius: 10)
        case .forearm: Path(roundedRect: CGRect(x: 40, y: 176, width: 22, height: 66), cornerRadius: 10)
        case .hand: Path(ellipseIn: CGRect(x: 36, y: 245, width: 26, height: 40))
        case .thigh: Path(roundedRect: CGRect(x: 77, y: 246, width: 22, height: 90), cornerRadius: 10)
        case .lowerLeg: Path(roundedRect: CGRect(x: 79, y: 340, width: 19, height: 74), cornerRadius: 9)
        case .foot: Path(roundedRect: CGRect(x: 72, y: 418, width: 26, height: 18), cornerRadius: 8)
        default: nil
        }
    }

    /// Shapes on the midline that are cut into a left half and a right half.
    private static func splitShape(_ slot: BodySlot) -> Path? {
        switch slot {
        case .head: Path(ellipseIn: CGRect(x: 78, y: 6, width: 44, height: 54))
        case .chest: Path(roundedRect: CGRect(x: 76, y: 74, width: 48, height: 76), cornerRadius: 14)
        case .abdomen: Path(roundedRect: CGRect(x: 77, y: 153, width: 46, height: 56), cornerRadius: 10)
        case .pelvis: Path(roundedRect: CGRect(x: 77, y: 212, width: 46, height: 30), cornerRadius: 10)
        default: nil
        }
    }

    private static func makePath(_ r: RegionID) -> Path {
        if r.slot == .neck {
            return Path(roundedRect: CGRect(x: 90, y: 60, width: 20, height: 12), cornerRadius: 4)
        }
        let onScreenLeft = (r.view == .front) == (r.side == .right)
        if let p = pairedShape(r.slot) {
            return onScreenLeft ? p : p.applying(mirror)
        }
        if let full = splitShape(r.slot) {
            let half = onScreenLeft
                ? CGRect(x: 0, y: 0, width: 99.2, height: 440)
                : CGRect(x: 100.8, y: 0, width: 99.2, height: 440)
            return full.intersection(Path(half))
        }
        return Path()
    }

    /// Finds the region under a point. If no region is directly under it, takes the nearest region within 8 units.
    static func region(at p: CGPoint, view: BodyView) -> RegionID? {
        let candidates = RegionID.all.filter { $0.view == view }
        if let hit = candidates.first(where: { paths[$0]!.contains(p) }) { return hit }
        let near = candidates.compactMap { r -> (RegionID, CGFloat)? in
            let b = paths[r]!.boundingRect
            guard b.insetBy(dx: -8, dy: -8).contains(p) else { return nil }
            return (r, hypot(b.midX - p.x, b.midY - p.y))
        }
        return near.min { $0.1 < $1.1 }?.0
    }
}
