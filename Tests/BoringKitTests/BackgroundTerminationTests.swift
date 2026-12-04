import Foundation
import Testing

@testable import BoringKit

@Test(arguments: [
    ("unexplained", false, false, true),   // reclaimed or swiped away in the background: dropped
    ("unexplained", true, false, true),    // background launch killed in startup, never foreground: dropped
    ("unexplained", true, true, false),    // killed in the foreground: kept
    ("memory_limit", false, false, false), // a real reason: kept
])
func dropsOnlyBackgroundUnexplainedTerminations(reason: String, perceptible: Bool, foreground: Bool, dropped: Bool) {
    let report = """
        {"report":{"monitor_id":"Termination"},
         "crash":{"error":{"type":"termination","termination_reason":"\(reason)"}},
         "system":{"application_stats":{"user_perceptible":\(perceptible),"application_in_foreground":\(foreground)}}}
        """
    #expect(BoringKit.isBackgroundTermination(Data(report.utf8)) == dropped)
}

@Test func keepsOtherReports() {
    #expect(!BoringKit.isBackgroundTermination(Data(#"{"report":{"monitor_id":"Signal"}}"#.utf8)))
    #expect(!BoringKit.isBackgroundTermination(Data("not json".utf8)))
}
