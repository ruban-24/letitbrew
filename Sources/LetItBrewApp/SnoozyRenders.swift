import AppKit
import LetItBrewAppCore
import SwiftUI

enum SnoozyRenderPose: Hashable {
    case awake
    case asleep
    case needsYou
}

enum SnoozyRender: Hashable {
    case avatar(SnoozyLook, SnoozyRenderPose = .awake)
    case chooser(SnoozyLook)
    case closedLidScene
    case welcomeSky

    var resourceName: String {
        switch self {
        case .avatar(.nightcap, .awake): "hero-nightcap-awake"
        case .avatar(.nightcap, .asleep): "hero-nightcap-asleep"
        case .avatar(.nightcap, .needsYou): "hero-nightcap-needsyou"
        case .avatar(.tvHead, _): "avatar-tvhead-v2"
        case .avatar(.catBot, _): "avatar-catbot-v2"
        case .avatar(.bearBot, .asleep): "avatar-bearbot-nap@2x"
        case .avatar(.bearBot, _): "avatar-bearbot-v2"
        case .chooser(.nightcap): "hero-nightcap-awake"
        case .chooser(.tvHead): "avatar-tvhead-v2"
        case .chooser(.catBot): "avatar-catbot-stretch@2x"
        case .chooser(.bearBot): "avatar-bearbot-nap@2x"
        case .closedLidScene: "closed-lid-scene"
        case .welcomeSky: "welcome-sky"
        }
    }

    var fileExtension: String {
        self == .welcomeSky ? "jpg" : "png"
    }
}

enum SnoozyRenders {
    static func load(_ render: SnoozyRender) -> NSImage? {
        Bundle.main.url(forResource: render.resourceName, withExtension: render.fileExtension)
            .flatMap(NSImage.init(contentsOf:))
    }
}

struct SnoozyRenderImage: View {
    let render: SnoozyRender

    @State private var image: NSImage?

    init(_ render: SnoozyRender) {
        self.render = render
    }

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Color.clear
            }
        }
        .task(id: render) { image = SnoozyRenders.load(render) }
        .accessibilityHidden(true)
    }
}
