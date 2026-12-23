import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
enum AwakeSessionPrompt {
    enum DurationUnit: CaseIterable, Equatable {
        case seconds
        case minutes
        case hours

        var secondsPerUnit: TimeInterval {
            switch self {
            case .seconds: return 1
            case .minutes: return 60
            case .hours: return 60 * 60
            }
        }

        var maximumValue: Double {
            (24 * 60 * 60) / secondsPerUnit
        }

        var localizedTitle: String {
            switch self {
            case .seconds: return L("Seconds")
            case .minutes: return L("Minutes")
            case .hours: return L("Hours")
            }
        }
    }

    static func customDuration() -> TimeInterval? {
        duration(
            message: L("Custom Awake Duration"),
            confirmation: L("Start Awake Session")
        )
    }

    static func customExtension() -> TimeInterval? {
        duration(
            message: L("Extend Awake Session"),
            confirmation: L("Extend Awake Session")
        )
    }

    static func durationInSeconds(valueText: String, unit: DurationUnit) -> TimeInterval? {
        guard let value = Double(valueText.trimmingCharacters(in: .whitespacesAndNewlines)),
              value.isFinite,
              value > 0,
              value <= unit.maximumValue else {
            return nil
        }
        return value * unit.secondsPerUnit
    }

    private static func duration(message: String, confirmation: String) -> TimeInterval? {
        let valueField = NSTextField(string: "60")
        valueField.alignment = .right
        valueField.setAccessibilityLabel(L("Duration Value"))

        let unitPicker = NSPopUpButton(frame: .zero, pullsDown: false)
        unitPicker.addItems(withTitles: DurationUnit.allCases.map(\.localizedTitle))
        unitPicker.selectItem(at: DurationUnit.allCases.firstIndex(of: .minutes) ?? 0)
        unitPicker.setAccessibilityLabel(L("Duration Unit"))

        // NSStackView has a zero-sized frame until it is laid out. Passing it
        // directly to NSAlert makes the text field collapse to its intrinsic
        // width, which is the one-character field shown in the broken prompt.
        // Give the accessory a real frame and pin the controls so the alert can
        // measure it before the modal window is displayed.
        let accessory = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 28))
        accessory.translatesAutoresizingMaskIntoConstraints = false

        let row = NSStackView(views: [valueField, unitPicker])
        row.orientation = .horizontal
        row.spacing = 8
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        accessory.addSubview(row)
        NSLayoutConstraint.activate([
            accessory.widthAnchor.constraint(equalToConstant: 220),
            accessory.heightAnchor.constraint(equalToConstant: 28),
            row.leadingAnchor.constraint(equalTo: accessory.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: accessory.trailingAnchor),
            row.topAnchor.constraint(equalTo: accessory.topAnchor),
            row.bottomAnchor.constraint(equalTo: accessory.bottomAnchor),
            valueField.widthAnchor.constraint(equalToConstant: 90),
            unitPicker.widthAnchor.constraint(greaterThanOrEqualToConstant: 100),
        ])

        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = L("Enter a duration greater than zero and no longer than 24 hours.")
        alert.accessoryView = accessory
        alert.addButton(withTitle: confirmation)
        alert.addButton(withTitle: L("Cancel"))
        alert.window.initialFirstResponder = valueField
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let selectedUnitIndex = unitPicker.indexOfSelectedItem
        guard DurationUnit.allCases.indices.contains(selectedUnitIndex) else { return nil }
        return durationInSeconds(
            valueText: valueField.stringValue,
            unit: DurationUnit.allCases[selectedUnitIndex]
        )
    }

    static func endDate() -> Date? {
        let picker = NSDatePicker()
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = [.yearMonthDay, .hourMinute]
        picker.minDate = Date().addingTimeInterval(1)
        picker.dateValue = Date().addingTimeInterval(60 * 60)
        picker.frame.size = NSSize(width: 240, height: 28)
        picker.setAccessibilityLabel(L("Awake End Date"))

        let alert = NSAlert()
        alert.messageText = L("Awake Until Date")
        alert.informativeText = L("Choose a future date and time for the session to end.")
        alert.accessoryView = picker
        alert.addButton(withTitle: L("Start Awake Session"))
        alert.addButton(withTitle: L("Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn,
              picker.dateValue > Date() else { return nil }
        return picker.dateValue
    }

    static func applicationBundleIdentifier() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.prompt = L("Monitor Application")
        panel.message = L("Select a running application. The session ends when it quits.")
        guard panel.runModal() == .OK,
              let url = panel.url,
              let identifier = Bundle(url: url)?.bundleIdentifier,
              !identifier.isEmpty else { return nil }
        return identifier
    }
}
