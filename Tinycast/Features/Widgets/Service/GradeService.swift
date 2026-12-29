import Foundation

/// Reads the grade summary off the Vault Task Manager's local server. The server owns the ladder and
/// the points, so the launcher asks it rather than reading the vault itself.
enum GradeService {
    /// The Task Manager's own port; its launcher binds `127.0.0.1` only, and its token guards the
    /// write routes rather than this read.
    static let endpoint = URL(string: "http://127.0.0.1:8765/api/summary")!

    /// Short timeout: a widget asks while he is looking at it, and a stopped server should say so
    /// rather than hold the card in a loading state.
    static func load() async -> GradeSummary? {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 4
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONDecoder().decode(GradeSummary.self, from: data)
    }
}
