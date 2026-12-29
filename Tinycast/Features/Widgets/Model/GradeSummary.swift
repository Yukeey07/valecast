import Foundation

/// The course grade as the vault's own server reports it: the band he is in, the points behind it,
/// and what the next band costs. Read from `/api/summary`, so the ladder never lives in two places.
struct GradeSummary: Equatable, Sendable, Decodable {
    let grade: String
    let points: Int
    let maxPoints: Int
    let gradeInfo: Info

    struct Info: Equatable, Sendable, Decodable {
        let bands: [Band]
        let next: Next?
    }

    /// A threshold and the grade it starts — `[38, "1-"]` on the wire.
    struct Band: Equatable, Sendable {
        let at: Int
        let grade: String
    }

    struct Next: Equatable, Sendable, Decodable {
        let grade: String
        let at: Int
        let need: Int
    }
}

// In an extension, so the memberwise initialisers survive for the settings preview.
extension GradeSummary.Band: Decodable {
    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        at = try container.decode(Int.self)
        grade = try container.decode(String.self)
    }
}

extension GradeSummary {
    /// The points the current band started at.
    var floor: Int { gradeInfo.bands.last { $0.at <= points }?.at ?? 0 }

    /// How far into the band he is; 1 once there is nothing left to climb.
    var fraction: Double {
        guard let next = gradeInfo.next, next.at > floor else { return 1 }
        return min(1, max(0, Double(points - floor) / Double(next.at - floor)))
    }

    /// `38 / 64 pts` — what he has against everything the course is worth.
    var pointsLabel: String { String(localized: "\(points) / \(maxPoints) pts") }

    /// `8 to 1`, or the top of the ladder once nothing is left.
    var nextLabel: String {
        guard let next = gradeInfo.next else { return String(localized: "Top band reached") }
        return String(localized: "\(next.need) to \(next.grade)")
    }

    /// Spoken and shown on hover, so the card reads without its colours.
    var detail: String {
        let climb =
            gradeInfo.next.map { String(localized: "\($0.need) to \($0.grade)") }
            ?? String(localized: "Top band reached")
        return [
            String(localized: "Grade \(grade)"),
            String(localized: "\(points) of \(maxPoints) points"), climb,
        ].joined(separator: " · ")
    }
}
