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

    @ViewBuilder
    private func running(_ row: MenuKeepAwakeRunningPresentation) -> some View {
        if isNotch {
            HStack(spacing: 12) {
                sectionLabel
                runningLine(row)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                sectionLabel
                runningLine(row)
            }
        }
    }

    private func runningLine(_ row: MenuKeepAwakeRunningPresentation) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 8) {
                runningTitle(row)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
                    .layoutPriority(1)
                Text(row.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(mutedColor)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 2)
            if row.canExtend {
                Button("+1h") { model.extendManualSession() }
                    .buttonStyle(DurationChipStyle(surface: surface))
                    .fixedSize()
                    .accessibilityLabel("Add one hour")
            }
            Button("End") { model.endManualSession() }
                .buttonStyle(DurationChipStyle(surface: surface, isSelected: true))
                .fixedSize()
                .accessibilityLabel("End keep awake session")
        }
        .frame(height: 28)
    }

    private func runningTitle(_ row: MenuKeepAwakeRunningPresentation) -> Text {
        guard let timeLeft = row.timeLeft else { return Text(row.title) }
        return Text("\(row.status) · ")
            + Text(timeLeft).monospacedDigit()
            + Text(" left")
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isNotch {
                HStack(spacing: 8) {
                    sectionLabel
                    Spacer(minLength: 8)
                    HStack(spacing: 6) { chips }
                }
            } else {
                sectionLabel
                FillingRow(spacing: 6) { chips }
            }
            if showsUntil {
                untilLine
            }
            if model.isPaused {
                Text(MenuKeepAwakePresentationPolicy.pausedCaption)
                    .font(.system(size: 12))
                    .foregroundStyle(mutedColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 17)
                    .padding(.top, -1)
            }
        }
    }

    @ViewBuilder
    private var chips: some View {
        ForEach(ManualSessionLength.presets, id: \.label) { preset in
            Button(preset.label) { model.startManualSession(preset.length) }
                .buttonStyle(DurationChipStyle(surface: surface))
                .accessibilityLabel(spoken(preset))
        }
        untilButton
        Button {
            model.startManualSession(.indefinitely)
        } label: {
            if isNotch {
                Text("∞").font(.system(size: 17))
            } else {
                Text("Indefinitely")
            }
        }
        .buttonStyle(DurationChipStyle(surface: surface))
        .help("Keep awake until you end it")
        .accessibilityLabel("Indefinitely")
    }

    private func spoken(_ preset: (label: String, length: ManualSessionLength)) -> String {
        guard case .duration(let interval) = preset.length else { return preset.label }
        return MenuDurationText(interval).spoken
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
                .fontWeight(.semibold)
                .foregroundStyle(isNotch ? Color.white : SnoozyColors.ink)
            DatePicker("Keep awake until", selection: $untilTime, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.field)
                .fixedSize()
            TimelineView(.everyMinute) { context in
                Text(ManualSessionUntil.dayWord(forPicked: untilTime, now: context.date))
            }
            .font(.system(size: 12))
            .foregroundStyle(mutedColor)
            Spacer(minLength: 8)
            Button("Start") {
                model.startManualSession(.until(
                    ManualSessionUntil.deadline(for: untilTime, now: Date())
                ))
            }
            .buttonStyle(DurationChipStyle(surface: surface, isSelected: true))
            .fixedSize()
        }
        .font(.system(size: 13))
        .frame(height: 28)
    }

    private var sectionLabel: some View {
        Text("Keep awake")
            .font(.system(size: 12, weight: isNotch ? .medium : .semibold))
            .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.ink)
            .lineLimit(1)
            .fixedSize()
            .frame(height: 17)
            .accessibilityAddTraits(.isHeader)
    }

    private var mutedColor: Color {
        isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText
    }
}

private struct FillingRow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let natural = sizes.reduce(gaps(subviews)) { $0 + $1.width }
        return CGSize(width: max(natural, proposal.width ?? natural), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let spare = bounds.width - sizes.reduce(gaps(subviews)) { $0 + $1.width }
        let extra = max(0, spare) / CGFloat(max(1, subviews.count))
        var x = bounds.minX
        for (subview, size) in zip(subviews, sizes) {
            let width = size.width + extra
            subview.place(
                at: CGPoint(x: x, y: bounds.minY),
                proposal: ProposedViewSize(width: width, height: size.height)
            )
            x += width + spacing
        }
    }

    private func gaps(_ subviews: Subviews) -> CGFloat {
        spacing * CGFloat(max(0, subviews.count - 1))
    }
}
