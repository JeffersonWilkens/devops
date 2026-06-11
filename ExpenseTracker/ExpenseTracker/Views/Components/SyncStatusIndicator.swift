import SwiftUI

struct SyncStatusIndicator: View {
    let status: SyncStatus

    var body: some View {
        HStack(spacing: 4) {
            icon
                .font(.system(size: 12, weight: .medium))
            if case .error(let msg) = status {
                Text(msg.prefix(30))
                    .font(.caption2)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(color.opacity(0.12), in: Capsule())
    }

    @ViewBuilder private var icon: some View {
        switch status {
        case .idle:
            Image(systemName: "icloud")
        case .syncing:
            Image(systemName: "arrow.triangle.2.circlepath")
                .rotationEffect(.degrees(rotating ? 360 : 0))
                .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: rotating)
                .onAppear { rotating = true }
        case .synced:
            Image(systemName: "checkmark.icloud.fill")
        case .error:
            Image(systemName: "exclamationmark.icloud.fill")
        case .offline:
            Image(systemName: "icloud.slash")
        }
    }

    @State private var rotating = false

    private var color: Color {
        switch status {
        case .idle: return .secondary
        case .syncing: return .blue
        case .synced: return .green
        case .error: return .red
        case .offline: return .orange
        }
    }
}
