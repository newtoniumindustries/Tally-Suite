import SwiftUI
import WidgetKit

@main
struct TallyCanastaWidgetBundle: WidgetBundle {
    var body: some Widget {
        CanastaScoreboardWidget()
        #if canImport(ActivityKit)
        TallyCanastaLiveActivity()
        #endif
        QuickRecordRoundControl()
    }
}
