import SwiftUI
import WidgetKit

@main
struct TallyCountWidgetBundle: WidgetBundle {
    var body: some Widget {
        SingleTimerWidget()
        TimersOverviewWidget()
        #if canImport(ActivityKit)
        TallyCountLiveActivity()
        #endif
        StreakCheckInControl()
    }
}
