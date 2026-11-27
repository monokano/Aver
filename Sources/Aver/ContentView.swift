import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var vm = ViewModel()
    @StateObject private var coordinator = TableCoordinator()

    var body: some View {
        VStack(spacing: 0) {
            headerView
            Divider()
            listView
            Divider()
            Color.clear.frame(height: 16)
        }
        .frame(minWidth: 300, minHeight: 300)
        .toolbar { viewOptionsToolbarItem }
        // ツールバーとヘッダーの間の境界線を出さない（AppKit の titlebarSeparatorStyle は SwiftUI に上書きされて効かなかった）
        .toolbarBackground(.hidden, for: .windowToolbar)
        .focusedSceneObject(vm)
        .onAppear {
            coordinator.onDoubleClick = { [vm] row in
                let apps = vm.displayedApps
                guard row >= 0, row < apps.count else { return }
                showContextMenu(for: apps[row])
            }
        }
    }

    // MARK: - Toolbar

    /// ツールバー右端の「…」ボタン。表示メニューと同じ項目（更新・フィルタ・ビルド番号を表示）を出す。
    /// macOS 27 でツールバーのボタンが大きくなったため、ボタンは 1 つにまとめている
    private var viewOptionsToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                ViewOptionsMenuItems(vm: vm)
            } label: {
                Label(String(localized: "View Options"), systemImage: "ellipsis")
            }
            .menuIndicator(.hidden)
            .help(String(localized: "View Options"))
        }
    }

    // MARK: - Header

    private var headerView: some View {
        // 上寄せ。見えない3行のテキストで、macOS 情報（2行）＋選択行の3行分の高さを常に取っておく。
        // 行を選んでもヘッダーの高さが変わらず、一覧がずれない（ステップ7）
        ZStack(alignment: .topLeading) {
            Text(verbatim: "X\nX\nX")
                .font(.system(size: 13))
                .hidden()
            Text(vm.labelText)
                .font(.system(size: 13))
                .lineLimit(nil)
                .textSelection(.enabled)
        }
        .padding(.top, 2)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.leading, 10)
    }

    // MARK: - List

    private var listView: some View {
        List(selection: $vm.selectedID) {
            ForEach(vm.displayedApps) { app in
                AppRowView(
                    app: app,
                    rowText: app.rowText(showBuild: vm.showBuildNumber),
                    isSelected: vm.selectedID == app.id
                )
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowSeparator(.hidden)
                .tag(app.id)
                .contextMenu {
                    Button(app.isRunning ? String(localized: "Quit") : String(localized: "Launch")) {
                        vm.launchOrQuit(app)
                    }
                    Divider()
                    Button(String(localized: "Show in Finder")) {
                        NSWorkspace.shared.activateFileViewerSelecting([app.appURL])
                    }
                }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
        .environment(\.defaultMinListRowHeight, 22)
        .transaction { $0.animation = nil }
        .configureTableView(coordinator: coordinator)
    }

    // MARK: - Context Menu（ダブルクリック用）

    private func showContextMenu(for app: AdobeAppInfo) {
        popUpContextMenu(entries: [
            .item(title: app.isRunning ? String(localized: "Quit") : String(localized: "Launch")) {
                vm.launchOrQuit(app)
            },
            .separator,
            .item(title: String(localized: "Show in Finder")) {
                NSWorkspace.shared.activateFileViewerSelecting([app.appURL])
            }
        ])
    }
}
