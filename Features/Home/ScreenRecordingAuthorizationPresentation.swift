import Foundation

struct ScreenRecordingAuthorizationPresentation: Equatable {
    let title: String
    let detail: String
    let actionTitle: String?
    let systemImageName: String

    init(state: ScreenRecordingAuthorizationState) {
        switch state {
        case .notRequested:
            title = "Screen Recording Access Needed"
            detail = "LongScreenshot reads only the screen region you select to build a long screenshot. It does not record audio."
            actionTitle = "Request Screen Recording Access"
            systemImageName = "record.circle"
        case .denied:
            title = "Screen Recording Access Denied"
            detail = "Allow LongScreenshot in System Settings > Privacy & Security > Screen & System Audio Recording, then return to LongScreenshot."
            actionTitle = nil
            systemImageName = "xmark.shield"
        case .restartRequired:
            title = "Restart LongScreenshot to Continue"
            detail = "Screen recording access changed. Quit and reopen LongScreenshot before capturing."
            actionTitle = nil
            systemImageName = "arrow.clockwise.circle"
        case .authorized:
            title = "Screen Recording Ready"
            detail = "LongScreenshot can use the selected screen region when capture is implemented. It does not record audio."
            actionTitle = nil
            systemImageName = "checkmark.shield.fill"
        }
    }
}
