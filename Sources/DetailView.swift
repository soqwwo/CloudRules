import SwiftUI
import UIKit

struct DetailView: View {
    let kind: RuleKind
    let item: RuleItem
    @EnvironmentObject private var store: RuleStore
    @Environment(\.dismiss) private var dismiss

    @State private var shareItems: [Any]?

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.05, green: 0.06, blue: 0.10).ignoresSafeArea()

                if item.content.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "tray")
                            .font(.system(size: 34))
                            .foregroundColor(.white.opacity(0.3))
                        Text("还没有内容，先点「获取最新」")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.5))
                    }
                } else {
                    ScrollView {
                        Text(item.content)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(.white.opacity(0.85))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        share()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 16) {
                    Label(RuleStore.sizeText(item.byteCount), systemImage: "internaldrive")
                    Label("\(item.lineCount) 行", systemImage: "list.number")
                    Label(RuleStore.timeText(item.fetchedAt), systemImage: "clock")
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.35))
            }
            .sheet(isPresented: Binding(
                get: { shareItems != nil },
                set: { if !$0 { shareItems = nil } }
            )) {
                ShareSheet(items: shareItems ?? [])
            }
        }
        .navigationViewStyle(.stack)
    }

    private func share() {
        let url = store.fileURL(for: kind)
        if FileManager.default.fileExists(atPath: url.path) {
            shareItems = [url]
        } else if !item.content.isEmpty {
            shareItems = [item.content]
        }
    }
}
