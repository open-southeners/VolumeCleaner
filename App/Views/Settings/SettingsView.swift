import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var language = AppLanguage.chosen
    @State private var needsRelaunch = AppLanguage.needsRelaunch

    var body: some View {
        @Bindable var model = model
        @Bindable var cleanup = model.cleanup
        Form {
            Section {
                Picker("Language", selection: $language) {
                    Text("System default").tag(String?.none)
                    ForEach(AppLanguage.all) { option in
                        Text(verbatim: option.name).tag(Optional(option.code))
                    }
                }
                .onChange(of: language) {
                    AppLanguage.chosen = language
                    needsRelaunch = AppLanguage.needsRelaunch
                }
                if needsRelaunch {
                    LabeledContent("VolumeCleaner changes language when it starts again.") {
                        Button("Relaunch", action: AppLanguage.relaunch)
                    }
                }
            } header: {
                Text("Language")
            } footer: {
                Text("System default follows the order of languages in System Settings.")
            }
            Section {
                Stepper("Unused for \(cleanup.unusedDays) days", value: $cleanup.unusedDays, in: 7...365)
            } header: {
                Text("Unused cleanup")
            } footer: {
                Text("The Unused cleanup only takes what has not been read or changed for this long. Where a tool decides for itself what is unused, its own rules apply.")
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
