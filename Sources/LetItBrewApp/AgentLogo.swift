import SwiftUI

struct AgentLogo: View {
    let toolID: String

    var body: some View {
        Group {
            if let asset {
                Image(asset)
                    .renderingMode(.original)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .environment(\.colorScheme, .light)
            } else {
                Image(systemName: "terminal")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(SnoozyColors.logoFallback)
                    .padding(3)
            }
        }
        .accessibilityHidden(true)
    }

    private var asset: String? {
        switch toolID.lowercased() {
        case "claude": "ClaudeAgent"
        case "codex": "CodexAgent"
        case "opencode": "OpenCodeAgent"
        case "pi": "PiAgent"
        case "copilot": "CopilotAgent"
        case "cursor": "CursorAgent"
        case "gemini": "GeminiAgent"
        case "qwen": "QwenAgent"
        case "kimi": "KimiAgent"
        default: nil
        }
    }

    static func wellFill(toolID: String, light: Color) -> Color {
        toolID.lowercased() == "pi" ? SnoozyColors.piWell : light
    }
}

struct AgentLogoWell: View {
    let toolID: String
    let side: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.27, style: .continuous)
        AgentLogo(toolID: toolID)
            .frame(width: (side * 0.69).rounded(), height: (side * 0.69).rounded())
            .frame(width: side, height: side)
            .background(shape.fill(AgentLogo.wellFill(toolID: toolID, light: SnoozyColors.logoWell)))
            .overlay(shape.strokeBorder(SnoozyColors.logoWellEdge, lineWidth: 0.5))
    }
}
