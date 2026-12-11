import LetItBrewAppCore
import SwiftUI

struct AwakeDurationText: View {
    let since: Date

    var body: some View {
        TimelineView(.periodic(from: since, by: 60)) { context in
            Text(AwakeStretch.format(context.date.timeIntervalSince(since)))
                .monospacedDigit()
        }
    }
}
