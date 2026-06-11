import SwiftUI

struct ExpenseRowView: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(expense.categoryEnum.color.opacity(0.15))
                    .frame(width: 42, height: 42)
                Image(systemName: expense.categoryEnum.icon)
                    .font(.system(size: 17))
                    .foregroundStyle(expense.categoryEnum.color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(expense.wrappedCategory)
                    .font(.subheadline).fontWeight(.medium)
                if !expense.wrappedDescriptionText.isEmpty {
                    Text(expense.wrappedDescriptionText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(expense.wrappedDate.shortDateString)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(CurrencyFormatter.string(from: expense.amount))
                    .font(.subheadline).fontWeight(.semibold)
                if !expense.isSynced {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
