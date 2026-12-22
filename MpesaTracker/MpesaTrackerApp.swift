import SwiftUI
import SwiftData

@main
struct MpesaTrackerApp: App {
    @State private var toastMessage: String?

    var body: some Scene {
        WindowGroup {
            MainTabView(toastMessage: $toastMessage)
                .modelContainer(SharedModelContainer.shared)
                .task {
                    MpesaImportService.seedDefaultBudgetsIfNeeded(in: SharedModelContainer.shared.mainContext)
                }
                .onOpenURL { url in
                    handleIncomingURL(url)
                }
        }
    }

    /// Supports custom URL trigger: mpesapulse://log?sms=<URL-encoded Safaricom SMS>
    @MainActor
    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "mpesapulse",
              url.host?.lowercased() == "log",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let smsText = components.queryItems?.first(where: { $0.name == "sms" || $0.name == "text" })?.value,
              !smsText.isEmpty else {
            return
        }

        let summary = MpesaImportService.importSMS(smsText, into: SharedModelContainer.shared.mainContext)
        if summary.importedCount > 0, let tx = summary.latestTransaction {
            toastMessage = "Logged \(KESFormatter.signedString(from: tx.amount, direction: tx.direction)) • \(tx.counterparty)"
        } else if summary.duplicateCount > 0 {
            toastMessage = "M-Pesa transaction already logged"
        } else {
            toastMessage = "Could not parse M-Pesa SMS"
        }
    }
}
