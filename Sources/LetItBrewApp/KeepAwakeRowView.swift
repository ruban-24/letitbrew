import LetItBrewAppCore
import SwiftUI

struct KeepAwakeRowView: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.menuSurface) private var surface
    @State private var showsUntil = false
    @State private var untilTime = ManualSessionUntil.defaultTime(now: Date())

    private var isNotch: Bool { surface == .notch }

    var body: some View {
        Group {
            if let row = model.keepAwakeRow {
                running(row)
            } else {
                picker
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: model.keepAwakeRow == nil) { showsUntil = false }
    }

    private func running(_ row: MenuKeepAwakeRunningPresentation) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionLabel
            runningLine(row)
        }
    }

    private func runningLine(_ row: MenuKeepAwakeRunningPresentation) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                runningTitle(row)
                    .font(.system(size: 13))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                Text(row.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(mutedColor)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if row.canExtend {
                Button("+1h") { model.extendManualSession() }
                    .buttonStyle(DurationChipStyle(surface: surface))
                    .accessibilityLabel("Add one hour")
            }
            Button("End") { model.endManualSession() }
                .buttonStyle(DurationChipStyle(surface: surface, isSelected: true))
                .accessibilityLabel("End keep awake session")
        }
    }

    private func runningTitle(_ row: MenuKeepAwakeRunningPresentation) -> Text {
        guard let timeLeft = row.timeLeft else { return Text(row.title) }
        return Text("\(row.status) · ")
            + Text(timeLeft).bold().monospacedDigit()
            + Text(" left")
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: isNotch ? 8 : 6) {
            if isNotch {
                HStack(spacing: 8) {
                    sectionLabel
                    Spacer(minLength: 8)
                    HStack(spacing: 6) { chips }
                }
            } else {
                sectionLabel
                WrappingRow(spacing: 6) { chips }
            }
            if showsUntil {
                untilLine
            }
            if model.isPaused {
                Text(MenuKeepAwakePresentationPolicy.pausedCaption)
                    .font(.system(size: 12))
                    .foregroundStyle(mutedColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var chips: some View {
        ForEach(ManualSessionLength.presets, id: \.label) { preset in
            Button(preset.label) { model.startManualSession(preset.length) }
                .buttonStyle(DurationChipStyle(surface: surface))
        }
        untilButton
        Button {
            model.startManualSession(.indefinitely)
        } label: {
            Text(isNotch ? "∞" : "Indefinitely")
        }
        .buttonStyle(DurationChipStyle(surface: surface))
        .help("Keep awake until you end it")
        .accessibilityLabel("Indefinitely")
    }

    @ViewBuilder
    private var untilButton: some View {
        if showsUntil {
            Button("Until…") { showsUntil = false }
                .buttonStyle(DurationChipStyle(surface: surface, isSelected: true))
        } else {
            Button("Until…") {
                untilTime = ManualSessionUntil.defaultTime(now: Date())
                showsUntil = true
            }
            .buttonStyle(DurationChipStyle(surface: surface))
        }
    }

    private var untilLine: some View {
        HStack(spacing: 8) {
            Text("Until")
                .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
            DatePicker("Keep awake until", selection: $untilTime, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.field)
                .fixedSize()
            TimelineView(.everyMinute) { context in
                Text(ManualSessionUntil.dayWord(
                    for: ManualSessionUntil.deadline(for: untilTime, now: context.date),
                    now: context.date
                ))
            }
            .foregroundStyle(mutedColor)
            Spacer(minLength: 8)
            Button("Start") {
                model.startManualSession(.until(
                    ManualSessionUntil.deadline(for: untilTime, now: Date())
                ))
            }
            .buttonStyle(DurationChipStyle(surface: surface, isSelected: true))
        }
        .font(.system(size: 13))
    }

    private var sectionLabel: some View {
        Text("Keep awake")
            .font(.system(size: 12, weight: isNotch ? .regular : .semibold))
            .foregroundStyle(mutedColor)
            .accessibilityAddTraits(.isHeader)
    }

    private var mutedColor: Color {
        isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }
}

private struct WrappingRow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let lines = lines(for: subviews, width: width)
        let height = lines.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, lines.count - 1))
        let used = lines.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? used, height: height)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var y = bounds.minY
        for line in lines(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in line.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += line.height + spacing
        }
    }

    private struct Line {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func lines(for subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var current = Line()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty, needed > width {
                lines.append(current)
                current = Line()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { lines.append(current) }
        return lines
    }
}
