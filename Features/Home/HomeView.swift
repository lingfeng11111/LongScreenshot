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

    @Environment(\.scenePhase)
    private var scenePhase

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
                CaptureStatusCard(
                    service: environment.globalHotKeyService,
                    selectionService: environment.selectionService
                )
                ScreenRecordingAuthorizationCard(
                    service: environment.screenRecordingAuthorizationService
                )
                LoginItemStatusCard(state: environment.loginItemState) {
                    environment.openLoginItemsSettings()
                }
                ShortcutPreviewCard(service: environment.globalHotKeyService)

                if environment.isUITestLaunch {
                    GroupBox {
                        HStack(spacing: 12) {
                            Button("Begin selection test") {
                                environment.selectionService.beginSelection()
                            }
                            .accessibilityIdentifier("begin-selection-test")

                            Button("Complete selection test") {
                                environment.selectionService.completeSelectionForTesting()
                            }
                            .accessibilityIdentifier("complete-selection-test")

                            Button("Cancel selection test") {
                                environment.selectionService.cancelSelection()
                            }
                            .accessibilityIdentifier("cancel-selection-test")
                        }
                    } label: {
                        Label("Selection test hooks", systemImage: "testtube.2")
                    }
                    .accessibilityIdentifier("selection-test-hooks")
                }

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
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            environment.screenRecordingAuthorizationService.refresh()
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
