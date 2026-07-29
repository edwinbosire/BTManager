import SwiftUI

struct DeviceRow: View {
    let snapshot: BluetoothDeviceSnapshot
    let operation: BluetoothOperationState?
    let actionLabel: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: snapshot.category.symbolName)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(snapshot.isConnected ? Color.accentColor : .secondary)
                .frame(width: 30, height: 30)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.name)
                    .font(.body.weight(snapshot.isConnected ? .medium : .regular))
                    .lineLimit(1)

                Text(operation?.label ?? snapshot.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if operation != nil {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(operation?.label ?? "Working")
            } else if snapshot.isConnected {
                Button(actionLabel, action: action)
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .accessibilityLabel("\(actionLabel) \(snapshot.name)")
            } else {
                Button(actionLabel, action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityLabel("\(actionLabel) \(snapshot.name)")
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 56)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(snapshot.isConnected
                      ? Color.accentColor.opacity(0.08)
                      : Color.primary.opacity(0.035))
        )
        .contextMenu {
            Button(actionLabel, action: action)
            if let address = snapshot.address {
                Button("Copy Address") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(address, forType: .string)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("deviceRow.\(snapshot.id)")
    }
}
