import SwiftUI

@main
struct ExpenseTrackerApp: App {
    private let coreData = CoreDataManager.shared

    init() {
        coreData.seedDataIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, coreData.context)
                .onOpenURL { url in
                    // Handle MSAL redirect URI callback
                    // MSALPublicClientApplication.handleMSALResponse(url, sourceApplication: nil)
                    _ = url
                }
        }
    }
}
