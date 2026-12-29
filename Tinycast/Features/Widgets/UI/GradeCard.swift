import SwiftUI

/// The course grade: the band he is in, the points behind it, and what the next band costs.
struct GradeCard: View {
    @Environment(WidgetCoordinator.self) private var widgets
    let span: Int

    var body: some View {
        if let summary = widgets.grade {
            Button {
                widgets.activate(.grade)
            } label: {
                GradeIndicator(summary: summary, span: span)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(widgets.primaryTitle(.grade))
        } else {
            WidgetPlaceholder(kind: .grade, detail: widgets.gradeMessage)
        }
    }
}

/// The card's own drawing, from a summary alone, so the settings preview shows the same thing.
struct GradeIndicator: View {
    @Environment(\.metrics) private var metrics
    let summary: GradeSummary
    var span = 3

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: metrics.spacing.sm) {
                Text(summary.grade)
                    .font(.system(size: metrics.scaled(24), weight: .semibold, design: .rounded))
                    .foregroundStyle(summary.color)
                    .monospacedDigit()
                Spacer(minLength: 0)
                Text(summary.pointsLabel)
                    .font(metrics.typography.keyCap)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .lineLimit(1)
            track
            Text(summary.nextLabel)
                .font(metrics.typography.keyCap)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.detail)
        .help(summary.detail)
    }

    /// The climb to the next band, filled by how far into this one he is.
    private var track: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.textPrimary.opacity(0.12))
                Capsule().fill(summary.color)
                    .frame(width: max(metrics.scaled(2), proxy.size.width * summary.fraction))
            }
        }
        .frame(height: metrics.scaled(3))
    }
}

extension GradeSummary {
    /// The band's colour — the ladder the vault's own grade bar draws, so the widget and the badge
    /// in the Task Manager agree.
    var color: Color {
        if grade.hasPrefix("1++") { return Color(red: 0.80, green: 0.65, blue: 0.97) }  // mauve
        if grade.hasPrefix("1+") { return Color(red: 0.58, green: 0.89, blue: 0.84) }  // teal
        if grade.hasPrefix("2.1") { return Color(red: 0.98, green: 0.89, blue: 0.69) }  // yellow
        if grade.hasPrefix("2.2") { return Color(red: 0.98, green: 0.70, blue: 0.53) }  // peach
        if grade.hasPrefix("3") { return Color(red: 0.95, green: 0.55, blue: 0.66) }  // red
        return Color(red: 0.65, green: 0.89, blue: 0.63)  // green: 1 and 1-
    }
}
