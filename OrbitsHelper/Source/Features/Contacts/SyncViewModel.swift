import Foundation
import SwiftUI

@MainActor
final class SyncViewModel: ObservableObject {
    @Published var isSyncing = false
    @Published var syncStatus: String?
    @Published var syncError: String?
    
    private let syncEngine = SyncEngine()
    
    func triggerSync() async {
        isSyncing = true
        syncStatus = "Syncing contacts and messages..."
        syncError = nil
        
        do {
            try await syncEngine.runFullSync()
            syncStatus = "Sync complete at \(Date().formatted())"
        } catch {
            syncStatus = nil
            syncError = "Sync failed: \(error.localizedDescription)"
        }
        
        isSyncing = false
    }
}

