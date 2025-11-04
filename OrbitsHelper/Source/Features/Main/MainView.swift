import SwiftUI

struct MainView: View {
    @StateObject private var viewModel = MainViewModel()

    var body: some View {
        NavigationSplitView {
            // Sidebar with sync status
            VStack(spacing: 20) {
                Text("Orbits Helper")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Divider()
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Status")
                        .font(.headline)
                    
                    Text(viewModel.syncStatus)
                        .foregroundStyle(.secondary)
                        .font(.caption)
                        .multilineTextAlignment(.leading)
                        .textSelection(.enabled)
                    
                    if let permissionStatus = viewModel.permissionStatus,
                       !permissionStatus.allGranted {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Required Permissions:")
                                .font(.caption)
                                .fontWeight(.medium)
                            if let instructions = permissionStatus.instructions {
                                Text(instructions)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(8)
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(6)
                    }
                    
                    if viewModel.isSyncing {
                        ProgressView()
                            .controlSize(.small)
                    } else if viewModel.permissionStatus?.contactsAccess == true {
                        Button("Sync Now") {
                            viewModel.triggerSync()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else {
                        Button("Check Permissions") {
                            Task {
                                await viewModel.checkPermissions()
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding()
                
                if viewModel.permissionStatus?.fullDiskAccess == false {
                    Text("(Message sync requires Full Disk Access)")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .textSelection(.enabled)
                        .padding(.horizontal)
                }
                
                Spacer()
            }
            .frame(minWidth: 200)
        } detail: {
            ContactsListView()
        }
        .frame(minWidth: 800, minHeight: 600)
    }
}