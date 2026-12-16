import SwiftUI
import UIKit

// MARK: - 弹层

struct ActiveSheet: Identifiable {
    enum Kind {
        case settings
        case detail(RuleKind)
        case export(URL)
        case share([Any])
    }

    let id = UUID()
    let kind: Kind
}

// MARK: - 主界面

struct ContentView: View {
    @EnvironmentObject private var store: RuleStore

    @State private var sheet: ActiveSheet?

    var body: some View {
        NavigationView {
            ZStack {
                background
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        ForEach(RuleKind.allCases) { kind in
                            RuleCard(
                                kind: kind,
                                item: store.item(kind),
                                onFetch: { store.fetch(kind) },
                                onView: { sheet = ActiveSheet(kind: .detail(kind)) },
                                onExport: { export(kind) },
                                onShare: { share(kind) }
                            )
                        }
                        footer
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        sheet = ActiveSheet(kind: .settings)
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 17, weight: .semibold))
                    }
                    .accessibilityLabel("设置")
                }
            }
            .sheet(item: $sheet) { active in
                switch active.kind {
                case .settings:
                    SettingsView().environmentObject(store)
                case .detail(let kind):
                    DetailView(kind: kind, item: store.item(kind)).environmentObject(store)
                case .export(let url):
                    DocumentExporter(url: url)
                case .share(let items):
                    ShareSheet(items: items)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: 子视图

    private var background: some View {
        LinearGradient(
            colors: [Color(red: 0.06, green: 0.08, blue: 0.14),
                     Color(red: 0.02, green: 0.03, blue: 0.06)],
            startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "cloud.fill")
                    .foregroundColor(.cyan)
                Text("云端规则")
                    .font(.system(size: 28, weight: .heavy))
                    .foregroundColor(.white)
            }
            Text("免白 / 离线 双规则 · 一键拉取最新")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text("规则来自云端接口，拉取后自动保存在本机")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.35))
            Text("可导出到「文件」App 或直接分享给好友")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.35))
        }
        .padding(.top, 6)
        .padding(.bottom, 24)
    }

    // MARK: 动作

    private func export(_ kind: RuleKind) {
        let url = store.fileURL(for: kind)
        if !FileManager.default.fileExists(atPath: url.path) {
            let item = store.item(kind)
            guard !item.content.isEmpty else {
                store.fetch(kind)
                return
            }
            try? item.content.data(using: .utf8)?.write(to: url, options: .atomic)
        }
        sheet = ActiveSheet(kind: .export(url))
    }

    private func share(_ kind: RuleKind) {
        let url = store.fileURL(for: kind)
        if FileManager.default.fileExists(atPath: url.path) {
            sheet = ActiveSheet(kind: .share([url]))
        } else {
            let item = store.item(kind)
            if item.content.isEmpty {
                store.fetch(kind)
            } else {
                sheet = ActiveSheet(kind: .share([item.content]))
            }
        }
    }
}

// MARK: - 规则卡片

struct RuleCard: View {
    let kind: RuleKind
    let item: RuleItem
    let onFetch: () -> Void
    let onView: () -> Void
    let onExport: () -> Void
    let onShare: () -> Void

    private var accent: Color { kind == .mianbai ? .cyan : .orange }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.16))
                        .frame(width: 44, height: 44)
                    Image(systemName: kind.symbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(kind.title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Text(kind.subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer()

                statusPill
            }

            HStack(spacing: 18) {
                infoBlock(title: "大小", value: item.byteCount > 0 ? RuleStore.sizeText(item.byteCount) : "—")
                infoBlock(title: "行数", value: item.lineCount > 0 ? "\(item.lineCount)" : "—")
                infoBlock(title: "更新", value: RuleStore.timeText(item.fetchedAt))
            }

            if item.status.isSuccess, let host = URL(string: item.sourceURL)?.host {
                Text(item.usedBackup ? "规则来源：\(host)（备用地址）" : "规则来源：\(host)")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            }

            if case .failure(let msg) = item.status {
                Text("获取失败：\(msg)")
                    .font(.system(size: 12))
                    .foregroundColor(.red.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button(action: onFetch) {
                    HStack(spacing: 6) {
                        if item.status.isLoading {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.down.circle.fill")
                        }
                        Text(item.status.isLoading ? "获取中…" : "获取最新")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(accent)
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(item.status.isLoading)

                smallButton(icon: "doc.text.magnifyingglass", label: "查看", action: onView)
                smallButton(icon: "square.and.arrow.down", label: "导出", action: onExport)
                smallButton(icon: "square.and.arrow.up", label: "分享", action: onShare)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)
            Text(statusText)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(statusColor)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(statusColor.opacity(0.12))
        .clipShape(Capsule())
    }

    private var statusText: String {
        switch item.status {
        case .idle: return "未获取"
        case .loading: return "获取中"
        case .success: return "\(kind.title)已获取"
        case .failure: return "失败"
        }
    }

    private var statusColor: Color {
        switch item.status {
        case .idle: return .gray
        case .loading: return .yellow
        case .success: return .green
        case .failure: return .red
        }
    }

    private func infoBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func smallButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                Text(label)
                    .font(.system(size: 10, weight: .medium))
            }
            .frame(width: 52, height: 44)
            .background(Color.white.opacity(0.06))
            .foregroundColor(.white.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

// MARK: - 文件导出 / 分享

struct DocumentExporter: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        UIDocumentPickerViewController(forExporting: [url], asCopy: true)
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
