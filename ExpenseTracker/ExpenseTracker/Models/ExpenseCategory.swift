import SwiftUI

enum ExpenseCategory: String, CaseIterable, Codable, Identifiable {
    case food = "Food"
    case transport = "Transport"
    case housing = "Housing"
    case health = "Health"
    case entertainment = "Entertainment"
    case education = "Education"
    case shopping = "Shopping"
    case investment = "Investment"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .food: return "fork.knife"
        case .transport: return "car.fill"
        case .housing: return "house.fill"
        case .health: return "heart.fill"
        case .entertainment: return "tv.fill"
        case .education: return "book.fill"
        case .shopping: return "bag.fill"
        case .investment: return "chart.line.uptrend.xyaxis"
        case .other: return "ellipsis.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .food: return .orange
        case .transport: return .blue
        case .housing: return .brown
        case .health: return .red
        case .entertainment: return .purple
        case .education: return .green
        case .shopping: return .pink
        case .investment: return .teal
        case .other: return .gray
        }
    }
}
