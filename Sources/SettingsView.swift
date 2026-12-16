import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: RuleStore
    @Environment(\.dismiss) private var dismiss

    @State private var primaryMB = ""
    @State private var backupMB = ""
    @State private var primaryLX = ""
    @State private var backupLX = ""
    @State private var loaded = false

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("免白规则地址", text: $primaryMB)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    TextField("免白备用地址", text: $backupMB)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("免白规则")
                } footer: {
                    Text("默认地址来自原安卓端内置的云端接口")
                }

                Section {
                    TextField("离线规则地址", text: $primaryLX)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    TextField("离线备用地址", text: $backupLX)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("离线规则")
                }

                Section {
                    Toggle("主地址失败时自动用备用地址", isOn: $store.autoBackup)
                } footer: {
                    Text("关掉后只请求主地址，失败就提示失败")
                }

                Section {
                    Button("恢复默认地址") {
                        store.resetURLs(for: .mianbai)
                        store.resetURLs(for: .lixian)
                        syncFromStore()
                    }
                    Button {
                        save()
                        dismiss()
                    } label: {
                        Text("保存并关闭")
                            .font(.system(size: 16, weight: .semibold))
                    }
                }

                Section {
                    Text("接口地址是原安卓端里内置的云端地址。如果哪天作者换了服务器导致取不到，把新地址填到上面即可，不用重装。")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        save()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if !loaded {
                    syncFromStore()
                    loaded = true
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func syncFromStore() {
        primaryMB = store.primaryURL(for: .mianbai)
        backupMB = store.backupURL(for: .mianbai)
        primaryLX = store.primaryURL(for: .lixian)
        backupLX = store.backupURL(for: .lixian)
    }

    private func save() {
        store.setPrimaryURL(primaryMB, for: .mianbai)
        store.setBackupURL(backupMB, for: .mianbai)
        store.setPrimaryURL(primaryLX, for: .lixian)
        store.setBackupURL(backupLX, for: .lixian)
    }
}
