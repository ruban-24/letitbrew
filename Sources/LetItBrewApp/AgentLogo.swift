import SwiftUI

struct AgentLogo: View {
    let toolID: String

    var body: some View {
        Group {
            switch toolID.lowercased() {
            case "claude":
                Image("ClaudeAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "codex":
                Image("CodexAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "opencode":
                Image("OpenCodeAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "pi":
                Image("PiAgent")
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "copilot":
                Image("CopilotAgent")
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "cursor":
                Image("CursorAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "gemini":
                Image("GeminiAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "qwen":
                Image("QwenAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            case "kimi":
                Image("KimiAgent")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            default:
                Image(systemName: "terminal")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.secondary)
                    .padding(3)
            }
        }
        .accessibilityHidden(true)
    }
}
