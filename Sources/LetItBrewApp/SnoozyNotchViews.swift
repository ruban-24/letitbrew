import LetItBrewAppCore
import SwiftUI

struct NotchEarShape: Shape {
    var shoulder: CGFloat
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        let s = shoulder
        let r = max(0, min(cornerRadius, height - s, width - s))
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: width, y: 0))
        path.addQuadCurve(to: CGPoint(x: width - s, y: s), control: CGPoint(x: width - s, y: 0))
        path.addLine(to: CGPoint(x: width - s, y: height - r))
        path.addQuadCurve(to: CGPoint(x: width - s - r, y: height), control: CGPoint(x: width - s, y: height))
        path.addLine(to: CGPoint(x: 0, y: height))
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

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
    @Published var earRect: CGRect = .zero
    @Published var shoulder: CGFloat = 7
    @Published var cornerRadius: CGFloat = 10
}

struct NotchEarView: View {
    @ObservedObject var state: NotchEarState
    let open: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            NotchEarShape(shoulder: state.shoulder, cornerRadius: state.cornerRadius)
                .fill(SnoozyColors.notchBlack)
            Button(action: open) {
                SnoozyFace(
                    look: state.look,
                    mood: state.mood,
                    size: min(20, max(14, state.earRect.height - 12)),
                    style: .onBlack,
                    blinks: true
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
    @Published var notchRadius: CGFloat = 10
    @Published var look: SnoozyLook = .nightcap
}

struct NotchIslandMetrics: Equatable {
    let width: CGFloat
    let shoulder: CGFloat
    let cornerRadius: CGFloat

    static let spring = Animation.spring(duration: 0.42, bounce: 0.18)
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
        let collapsedWidth = notch.width + 2 * metrics.shoulder
        let fullHeight = max(state.contentHeight, notch.height)
        ZStack(alignment: .top) {
            NotchSkyBackground(showsStars: state.mode == .open)
                .frame(width: metrics.width, height: fullHeight)
            content(metrics: metrics)
                .frame(width: metrics.width)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    guard abs(state.contentHeight - height) > 0.5 else { return }
                    withAnimation(state.expanded ? NotchIslandMetrics.spring : nil) {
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
            shoulder: metrics.shoulder,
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
                .padding(.horizontal, metrics.shoulder + 20)
                .padding(.top, state.notchSize.height + 12)
                .padding(.bottom, 18)
        case .peek(let peek):
            NotchPeekView(
                peek: peek,
                look: state.look,
                open: { pid in actions.openSession(pid) },
                expand: actions.expand
            )
            .padding(.horizontal, metrics.shoulder + 18)
            .padding(.top, state.notchSize.height + 8)
            .padding(.bottom, 22)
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
            VStack(alignment: .leading, spacing: 2) {
                Text(peek.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text(peek.detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(SnoozyColors.notchMuted)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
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
        .contentShape(Rectangle())
        .onTapGesture { expand() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(peek.title), \(peek.detail)")
    }
}

struct NotchSkyBackground: View {
    let showsStars: Bool

    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, moon: Bool, opacity: Double)] = [
        (0.04, 0.10, 1.5, false, 0.5), (0.21, 0.34, 1, false, 0.4), (0.37, 0.09, 1.5, true, 0.55),
        (0.52, 0.22, 1, false, 0.45), (0.64, 0.06, 1.5, false, 0.5), (0.78, 0.30, 1, false, 0.4),
        (0.91, 0.14, 1.5, true, 0.5), (0.13, 0.62, 1, false, 0.35), (0.46, 0.74, 1, false, 0.3),
        (0.71, 0.58, 1.5, false, 0.35), (0.88, 0.80, 1, false, 0.3), (0.30, 0.88, 1, true, 0.35),
        (0.58, 0.92, 1, false, 0.3), (0.96, 0.46, 1, false, 0.35),
    ]

    var body: some View {
        SnoozyStaticArt(id: showsStars ? "notch-sky" : "notch-black") { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            guard showsStars else { return }
            let glow = Gradient(colors: [SnoozyColors.notchSkyGlow, .clear])
            context.fill(
                Path(ellipseIn: CGRect(x: size.width * 0.1, y: -size.height * 0.5, width: size.width * 0.8, height: size.height)),
                with: .radialGradient(
                    glow,
                    center: CGPoint(x: size.width / 2, y: 0),
                    startRadius: 0,
                    endRadius: size.width * 0.4
                )
            )
            for star in Self.stars {
                let rect = CGRect(
                    x: size.width * star.x,
                    y: size.height * star.y,
                    width: star.size,
                    height: star.size
                )
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color((star.moon ? SnoozyColors.moon : .white).opacity(star.opacity))
                )
            }
        }
    }
}
