import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        @Bindable var cleanup = model.cleanup
        Form {
            Section {
                Stepper("Unused for \(cleanup.unusedDays) days", value: $cleanup.unusedDays, in: 7...365)
            } header: {
                Text("Conservative cleanup")
            } footer: {
                Text("A conservative clean only removes what has not been read or changed for this long. Where a tool decides for itself what is unused, its own rules apply.")
            }
            Section {
                Toggle("Suggest other tools", isOn: $model.tipSettings.suggestsAlternatives)
                Stepper(
                    "Projects count as dormant after \(model.tipSettings.dormantDays) days",
                    value: $model.tipSettings.dormantDays,
                    in: TipSettings.dormantDaysRange,
                    step: TipSettings.dormantDaysStep
                )
            } header: {
                Text("Tips")
            } footer: {
                Text("Tips are based on what a scan finds. Other tools are suggested where one stores the same things more compactly. A project is dormant when none of its files outside rebuildable folders changed for this long.")
            }
            UpdatesSection()
            LicensesSection()
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}
