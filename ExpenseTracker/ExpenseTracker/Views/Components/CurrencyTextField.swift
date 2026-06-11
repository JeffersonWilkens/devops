import SwiftUI

struct CurrencyTextField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text("R$")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .keyboardType(.decimalPad)
                .font(.title2)
                .fontWeight(.semibold)
                .multilineTextAlignment(.leading)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
