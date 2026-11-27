@preconcurrency import AppKit
import Combine

@MainActor
final class ViewModel: ObservableObject {
    @Published var apps: [AdobeAppInfo] = []
    @Published var selectedID: UUID? = nil
    @Published var macOSInfo: String = ""
    @Published var filterAppName: String = ""
    @Published var showBuildNumber: Bool = false

    private var cancellables = Set<AnyCancellable>()
    /// アプリ起動/終了の常駐オブザーバ（アプリ存続中ずっと購読）
    private var workspaceObservers: [NSObjectProtocol] = []

    var selectedApp: AdobeAppInfo? {
        displayedApps.first { $0.id == selectedID }
    }

    var displayedApps: [AdobeAppInfo] {
        if filterAppName.isEmpty { return apps }
        let filtered = apps.filter { $0.nameDisplay.contains(filterAppName) }
        return filtered.isEmpty ? apps : filtered
    }

    var labelText: String {
        var text = macOSInfo
        if let selected = selectedApp {
            text += "\n" + selected.rowText(showBuild: showBuildNumber)
        }
        return text
    }

    var uniqueAppNames: [String] {
        Array(Set(apps.map { $0.appSimpleName })).sorted()
    }

    init() {
        filterAppName = PreferencesService.loadRecentSelectedApp()
        showBuildNumber = PreferencesService.loadShowBuildNumber()
        macOSInfo = SystemInfoService.getInfo()
        apps = AdobeAppScanner.scanAll()

        $filterAppName
            .dropFirst()
            .sink { PreferencesService.saveRecentSelectedApp($0) }
            .store(in: &cancellables)

        $showBuildNumber
            .dropFirst()
            .sink { PreferencesService.saveShowBuildNumber($0) }
            .store(in: &cancellables)

        observeWorkspace()
    }

    // MARK: - Actions

    func refresh() {
        macOSInfo = SystemInfoService.getInfo()
        apps = AdobeAppScanner.scanAll()
        selectedID = nil
    }

    func copyLabel(shiftHeld: Bool = false) {
        let text: String
        if shiftHeld {
            var lines = [macOSInfo, ""]
            lines += displayedApps.map { $0.rowText(showBuild: showBuildNumber) }
            text = lines.joined(separator: "\n")
        } else {
            text = labelText
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func copySelectedRow() {
        guard let app = selectedApp else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(app.rowText(showBuild: showBuildNumber), forType: .string)
    }

    func showInFinder() {
        guard let app = selectedApp else { return }
        NSWorkspace.shared.activateFileViewerSelecting([app.appURL])
    }

    /// アプリが起動中なら終了、停止中なら起動する。
    /// 青ドットの更新は observeWorkspace() の常駐オブザーバが
    /// 実際の起動/終了通知を受けて自動で行う。
    func launchOrQuit(_ app: AdobeAppInfo) {
        if app.isRunning {
            let targets = NSWorkspace.shared.runningApplications.filter {
                $0.bundleURL?.standardized == app.appURL.standardized
            }
            // 終了前に対象アプリを最前面に出す（保存確認ダイアログを見せるため）
            targets.forEach { $0.activate(options: [.activateAllWindows]) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                targets.forEach { $0.terminate() }
            }
        } else {
            // Adobe アプリはバージョン違いでも同じ Bundle ID を共有するため、
            // 既に別バージョンが起動中だと LaunchServices が既存インスタンスを
            // アクティブにするだけで対象バージョンが起動しない。新規インスタンス
            // 生成を明示して、指定 URL のバージョンを確実に起動する。
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(at: app.appURL, configuration: config)
        }
    }

    /// システム全体のアプリ起動/終了通知を購読し、一覧内のアプリの
    /// 青ドットを更新する。Aver 以外（Finder/Dock・アプリ自身の終了・
    /// クラッシュ終了など）での状態変化もリアルタイムに反映される。
    private func observeWorkspace() {
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didTerminateApplicationNotification] {
            let token = nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let changed = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                let changedURL = changed?.bundleURL?.standardized
                // 通知クロージャは nonisolated 扱いのため、状態更新は MainActor 上で行う
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    // 一覧にあるアプリの変化だけ反映する
                    guard self.apps.contains(where: { $0.appURL.standardized == changedURL }) else { return }
                    self.refreshRunningStates()
                }
            }
            workspaceObservers.append(token)
        }
    }

    /// 各アプリの起動状態だけを再取得して反映する（行は維持）。
    func refreshRunningStates() {
        let running = NSWorkspace.shared.runningApplications
        apps = apps.map { info in
            var copy = info
            copy.isRunning = running.contains { $0.bundleURL?.standardized == info.appURL.standardized }
            return copy
        }
    }

    func setFilter(_ name: String) {
        filterAppName = name
        selectedID = nil
    }
}
