import ServiceManagement
import SwiftUI

struct CDTLoginToggle: View {
    @State private var isOn = SMAppService.mainApp.status == .enabled

    var body: some View {
        Toggle("Open at Login", isOn: $isOn)
            .onChange(of: isOn) { _, isOn in change(to: isOn) }
    }

    private func change(to isOn: Bool) {
        let service = SMAppService.mainApp
        guard isOn != (service.status == .enabled) else { return }
        do {
            if isOn { try service.register() } else { try service.unregister() }
        } catch {
            NSLog("Conduit couldn't change its login item: \(error)")
        }
        // It can be turned off in System Settings, and only there back on.
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        self.isOn = service.status == .enabled
    }
}
