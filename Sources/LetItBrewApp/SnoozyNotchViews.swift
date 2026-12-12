import AppKit
import LetItBrewAppCore
import SwiftUI

struct NotchMorphShape: Shape {
    var shoulder: CGFloat
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(shoulder, cornerRadius) }
        set {
            shoulder = newValue.first
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        let s = min(shoulder, width / 2, height)
        let r = max(0, min(cornerRadius, height - s, (width - 2 * s) / 2))
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: width, y: 0))
        path.addQuadCurve(to: CGPoint(x: width - s, y: s), control: CGPoint(x: width - s, y: 0))
        path.addLine(to: CGPoint(x: width - s, y: height - r))
        path.addQuadCurve(to: CGPoint(x: width - s - r, y: height), control: CGPoint(x: width - s, y: height))
        path.addLine(to: CGPoint(x: s + r, y: height))
        path.addQuadCurve(to: CGPoint(x: s, y: height - r), control: CGPoint(x: s, y: height))
        path.addLine(to: CGPoint(x: s, y: s))
        path.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: s, y: 0))
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

@MainActor
final class NotchEarState: ObservableObject {
    @Published var look: SnoozyLook = .nightcap
    @Published var mood: SnoozyMood = .asleep
    @Published var toolTip = ""
    @Published var accessibilityLabel = "Snoozy"
    @Published var islandRect: CGRect = .zero
    @Published var earRect: CGRect = .zero
    @Published var shoulder: CGFloat = 7
    @Published var cornerRadius: CGFloat = 10
}

struct NotchEarView: View {
    @ObservedObject var state: NotchEarState
    let open: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            NotchMorphShape(shoulder: state.shoulder, cornerRadius: state.cornerRadius)
                .fill(SnoozyColors.notchBlack)
                .frame(width: state.islandRect.width, height: state.islandRect.height)
                .padding(.leading, state.islandRect.minX)
            Button(action: open) {
                SnoozyFace(
                    look: state.look,
                    mood: .awake,
                    size: min(20, max(14, state.earRect.height - 12)),
                    style: .onBlack,
                    blinks: state.mood == .awake
                )
                .frame(width: state.earRect.width, height: state.earRect.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(state.toolTip)
            .accessibilityLabel(state.accessibilityLabel)
            .padding(.leading, state.earRect.minX)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@MainActor
final class NotchIslandState: ObservableObject {
    enum Mode: Equatable {
        case hidden
        case open
        case peek(NotchPeekPresentation)
    }

    @Published var mode: Mode = .hidden
    @Published var expanded = false
    @Published var contentHeight: CGFloat = 0
    @Published var notchSize = CGSize(width: 185, height: 32)
    @Published var notchShoulder: CGFloat = 7
    @Published var notchRadius: CGFloat = 10
    @Published var look: SnoozyLook = .nightcap
    weak var sessionCard: SessionCardController?
}

struct NotchIslandMetrics: Equatable {
    let width: CGFloat
    let shoulder: CGFloat
    let cornerRadius: CGFloat

    static let spring = Animation.spring(duration: 0.42, bounce: 0.18)

    @MainActor
    static var motion: Animation? {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : spring
    }

    static let open = NotchIslandMetrics(width: 560, shoulder: 12, cornerRadius: 28)
    static let peek = NotchIslandMetrics(width: 460, shoulder: 10, cornerRadius: 26)

    static func of(_ mode: NotchIslandState.Mode) -> NotchIslandMetrics {
        if case .peek = mode { return .peek }
        return .open
    }
}

struct NotchIslandActions {
    var close: @MainActor () -> Void = {}
    var expand: @MainActor () -> Void = {}
    var openSession: @MainActor (Int32) -> Void = { _ in }
}

struct NotchIslandView: View {
    @ObservedObject var state: NotchIslandState
    let model: LetItBrewAppModel
    var actions = NotchIslandActions()

    var body: some View {
        let metrics = NotchIslandMetrics.of(state.mode)
        let notch = state.notchSize
        let collapsedWidth = notch.width + 2 * state.notchShoulder
        let fullHeight = max(state.contentHeight, notch.height)
        ZStack(alignment: .top) {
            SnoozyColors.notchBlack
                .frame(width: metrics.width, height: fullHeight)
            if state.mode == .open {
                NotchNightSky()
                    .padding(.top, notch.height)
            }
            content(metrics: metrics)
                .frame(width: metrics.width)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    guard abs(state.contentHeight - height) > 0.5 else { return }
                    withAnimation(state.expanded ? NotchIslandMetrics.motion : nil) {
                        state.contentHeight = height
                    }
                }
                .opacity(state.expanded ? 1 : 0)
            if state.mode == .open {
                Color.clear
                    .frame(width: metrics.width, height: notch.height)
                    .contentShape(Rectangle())
                    .onTapGesture { actions.close() }
                    .accessibilityHidden(true)
            }
        }
        .frame(
            width: state.expanded ? metrics.width : collapsedWidth,
            height: state.expanded ? fullHeight : notch.height,
            alignment: .top
        )
        .clipShape(NotchMorphShape(
            shoulder: state.expanded ? metrics.shoulder : state.notchShoulder,
            cornerRadius: state.expanded ? metrics.cornerRadius : state.notchRadius
        ))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private func content(metrics: NotchIslandMetrics) -> some View {
        switch state.mode {
        case .hidden:
            Color.clear.frame(height: state.notchSize.height)
        case .open:
            MenuBarContentView(surface: .notch)
                .environmentObject(model)
                .environment(\.dismissMenuSurface, actions.close)
                .environment(\.sessionCardHost) { [weak state] in state?.sessionCard = $0 }
                .padding(.horizontal, metrics.shoulder + 20)
                .padding(.top, state.notchSize.height + MenuBoardMetrics.notchTopPadding)
                .padding(.bottom, MenuBoardMetrics.notchBottomPadding)
        case .peek(let peek):
            NotchPeekView(
                peek: peek,
                look: state.look,
                open: { pid in actions.openSession(pid) },
                expand: actions.expand
            )
            .padding(.horizontal, metrics.shoulder + 18)
            .padding(.top, state.notchSize.height + 8)
            .padding(.bottom, 20)
        }
    }
}

struct NotchPeekView: View {
    let peek: NotchPeekPresentation
    let look: SnoozyLook
    let open: (Int32) -> Void
    let expand: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            SnoozyFace(look: look, mood: .needsYou, size: 34, style: .onBlackAlert)
            VStack(alignment: .leading, spacing: 0) {
                Text(peek.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(height: 19)
                Text(peek.detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(SnoozyColors.notchMuted)
                    .frame(height: 18)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Button("Open") {
                if let pid = peek.agentPID {
                    open(pid)
                } else {
                    expand()
                }
            }
            .buttonStyle(SnoozyButtonStyle(kind: .primary, surface: .notch))
            .help(peek.agentPID == nil ? "Open Snoozy" : "Show this session's app")
        }
        .frame(minHeight: 38)
        .contentShape(Rectangle())
        .onTapGesture { expand() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(peek.title), \(peek.detail)")
    }
}
