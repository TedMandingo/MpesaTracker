import SwiftUI

struct MainTabView: View {
    @Binding var toastMessage: String?
    @State private var selectedTab: AppTab = .dashboard
    @State private var showQuickPasteSheet = false

    enum AppTab: Hashable {
        case dashboard
        case transactions
        case insights
        case sync
    }

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                DashboardView(
                    onOpenImport: { showQuickPasteSheet = true },
                    onOpenSyncTab: { selectedTab = .sync },
                    onOpenTransactionsTab: { selectedTab = .transactions }
                )
                .tabItem {
                    Label("Dashboard", systemImage: "square.grid.2x2.fill")
                }
                .tag(AppTab.dashboard)

                TransactionsListView(onOpenImport: { showQuickPasteSheet = true })
                    .tabItem {
                        Label("Activity", systemImage: "list.bullet.rectangle.portrait.fill")
                    }
                    .tag(AppTab.transactions)

                BudgetsInsightsView()
                    .tabItem {
                        Label("Budgets", systemImage: "chart.pie.fill")
                    }
                    .tag(AppTab.insights)

                SMSSyncView()
                    .tabItem {
                        Label("SMS Sync", systemImage: "message.badge.filled.fill")
                    }
                    .tag(AppTab.sync)
            }
            .tint(Color(red: 0.08, green: 0.62, blue: 0.32))

            if let message = toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.white)
                    Text(message)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(red: 0.08, green: 0.52, blue: 0.27), in: Capsule())
                .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                .padding(.top, 12)
                .padding(.horizontal, 20)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                        withAnimation {
                            toastMessage = nil
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showQuickPasteSheet) {
            QuickPasteSMSSheet()
        }
    }
}
