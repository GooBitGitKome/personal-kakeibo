import SwiftUI

/// A number field that always says what the number is and in which unit. A plain `TextField` keeps its
/// title only as a placeholder, so a field that starts with a value (the cycle count "12") shows a bare
/// number. Here the item name stays on the left and the unit follows the number.
struct UnitField: View {
    let title: String
    let unit: String
    @Binding var text: String
    /// The UI-test identifier of the text field itself (not of the row).
    let identifier: String
    var prompt = "0"

    var body: some View {
        LabeledContent {
            HStack(spacing: 4) {
                TextField(title, text: $text, prompt: Text(prompt))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityLabel("\(title)（\(unit)）")
                    .accessibilityIdentifier(identifier)
                Text(unit).foregroundStyle(.secondary).accessibilityHidden(true)
            }
        } label: {
            Text(title)
        }
    }
}
