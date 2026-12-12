import SwiftUI

struct SnoozyStaticArt: View {
    let id: String
    let draw: (inout GraphicsContext, CGSize) -> Void

    var body: some View {
        Drawing(id: id, draw: draw)
            .equatable()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private struct Drawing: View, Equatable {
        let id: String
        let draw: (inout GraphicsContext, CGSize) -> Void

        nonisolated static func == (lhs: Drawing, rhs: Drawing) -> Bool { lhs.id == rhs.id }

        var body: some View {
            Canvas(renderer: draw)
        }
    }
}
