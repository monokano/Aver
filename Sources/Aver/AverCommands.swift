import SwiftUI

struct AverCommands: Commands {
    @FocusedObject private var vm: ViewModel?

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}

        CommandGroup(replacing: .undoRedo) {}

        // Edit メニュー: 選択行をコピー
        CommandGroup(after: .pasteboard) {
            Divider()
            Button(String(localized: "Copy Selected Row")) {
                vm?.copySelectedRow()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(vm?.selectedApp == nil)
        }

        // File メニュー: Finderで表示
        CommandGroup(after: .saveItem) {
            Button(String(localized: "Show in Finder")) {
                vm?.showInFinder()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(vm?.selectedApp == nil)
        }

        // 表示メニュー: 更新 + フィルタ + ビルド番号
        // （中身はツールバーの「…」メニューと共通＝ViewOptionsMenuItems）
        CommandGroup(before: .sidebar) {
            ViewOptionsMenuItems(vm: vm, withShortcuts: true)

            Divider()
        }

        // Help メニュー: ヘルプは付けない（標準の「Aver ヘルプ」項目も出さない）
        CommandGroup(replacing: .help) {}
    }
}

/// 表示メニューとツールバーの「…」メニューで共通の中身（更新・フィルタ・ビルド番号を表示）。
/// 片方だけ直してずれないよう、項目はここにだけ書く
struct ViewOptionsMenuItems: View {
    let vm: ViewModel?
    /// ⌘R を付けるか。表示メニュー側だけ true にする（ツールバー側にも付けると同じショートカットが二重に登録される）
    let withShortcuts: Bool

    // 表示に使う値は、作るときに vm から取り出して持っておく。
    // vm の参照だけを持たせていたときは、メニューが起動直後（アプリ一覧が空・フィルタなし）のまま
    // 更新されなかった。入力が変わらないため SwiftUI が body を描き直さなかったと見ている（ステップ6）
    private let filterAppName: String
    private let appNames: [String]
    private let showBuildNumber: Bool

    init(vm: ViewModel?, withShortcuts: Bool = false) {
        self.vm = vm
        self.withShortcuts = withShortcuts
        filterAppName = vm?.filterAppName ?? ""
        appNames = vm?.uniqueAppNames ?? []
        showBuildNumber = vm?.showBuildNumber ?? false
    }

    var body: some View {
        refreshButton

        Divider()

        // 各項目は Toggle（選択中に ✓）。「すべて」とアプリ名の間に区切り線を入れる
        Menu(String(localized: "Filter")) {
            filterToggle(String(localized: "All"), name: "")
            Divider()
            ForEach(appNames, id: \.self) { name in
                filterToggle(name, name: name)
            }
        }

        Divider()

        Toggle(String(localized: "Show Build Number"), isOn: Binding(
            get: { showBuildNumber },
            set: { vm?.showBuildNumber = $0 }
        ))
    }

    /// フィルタの1項目。選択中のものに ✓ が付き、選ぶとそのアプリ名で絞り込む（name が空なら「すべて」）
    private func filterToggle(_ title: String, name: String) -> some View {
        Toggle(title, isOn: Binding(
            get: { filterAppName == name },
            set: { _ in vm?.setFilter(name) }
        ))
    }

    @ViewBuilder
    private var refreshButton: some View {
        let button = Button(String(localized: "Refresh")) { vm?.refresh() }
        if withShortcuts {
            button.keyboardShortcut("r", modifiers: .command)
        } else {
            button
        }
    }
}
