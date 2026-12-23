import Testing
@testable import OpenFind

@MainActor
@Suite("Awake Session Prompt Tests")
struct AwakeSessionPromptTests {
    @Test func convertsSecondsMinutesAndHours() {
        #expect(duration(valueText: "30", unit: .seconds) == 30)
        #expect(duration(valueText: "15", unit: .minutes) == 900)
        #expect(duration(valueText: "2", unit: .hours) == 7_200)
    }

    @Test func acceptsWhitespaceAndFractionalValues() {
        #expect(duration(valueText: " 1.5 ", unit: .hours) == 5_400)
    }

    @Test func rejectsInvalidValuesAndValuesLongerThanOneDay() {
        for value in ["", "0", "-1", "nan", "infinity", "abc"] {
            #expect(duration(valueText: value, unit: .minutes) == nil)
        }

        #expect(duration(valueText: "86401", unit: .seconds) == nil)
        #expect(duration(valueText: "1441", unit: .minutes) == nil)
        #expect(duration(valueText: "24.01", unit: .hours) == nil)
    }

    private func duration(
        valueText: String,
        unit: AwakeSessionPrompt.DurationUnit
    ) -> Int? {
        guard let value = AwakeSessionPrompt.durationInSeconds(valueText: valueText, unit: unit) else {
            return nil
        }
        return Int(value.rounded())
    }
}
