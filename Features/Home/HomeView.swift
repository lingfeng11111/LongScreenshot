import SwiftUI

struct HomeScene: View {
    let router: AppRouter
    let onQuit: () -> Void

    @Environment(\.openWindow)
    private var openWindow

    var body: some View {
        HomeView(onQuit: onQuit)
            .background {
                WindowAccessor { window in
                    router.registerHomeWindow(window)
                }
                .allowsHitTesting(false)
            }
            .onAppear {
                router.installOpenHomeWindowAction {
                    openWindow(id: "home")
                }
                router.showHome()
            }
    }
}

struct HomeView: View {
    let onQuit: () -> Void

    @Environment(AppEnvironment.self)
    private var environment

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("LongScreenshot")
                        .font(.largeTitle.weight(.semibold))
                        .accessibilityIdentifier("app-title")

                    Text("A native macOS foundation for long screenshots")
                        .foregroundStyle(.secondary)
                }

                AppStatusCard(status: environment.appStatus)
                CaptureStatusCard(service: environment.globalHotKeyService)
                LoginItemStatusCard(state: environment.loginItemState) {
                    environment.openLoginItemsSettings()
                }
                ShortcutPreviewCard(service: environment.globalHotKeyService)

                Divider()

                HStack {
                    Spacer()

                    Button("Quit LongScreenshot", role: .destructive) {
                        onQuit()
                    }
                    .accessibilityIdentifier("quit-button")
                }
            }
            .padding(32)
        }
        .frame(minWidth: 520, minHeight: 580)
        .task {
            environment.start()
        }
        .alert(
            "Unable to open Login Items settings",
            isPresented: Binding(
                get: { environment.settingsErrorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        environment.dismissSettingsError()
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                environment.dismissSettingsError()
            }
        } message: {
            Text(environment.settingsErrorMessage ?? "")
        }
    }
}
