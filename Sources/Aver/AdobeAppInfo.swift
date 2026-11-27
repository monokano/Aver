import AppKit

struct AdobeAppInfo: Identifiable {
    let id = UUID()
    var appURL: URL
    var appSimpleName: String
    var nameDisplay: String
    var version: String
    var versionBuild: String
    var releaseLabel: String  // "Beta", "Prerelease", or ""
    var isRunning: Bool
    var icon: NSImage
    var versionDouble: Double

    func rowText(showBuild: Bool = false) -> String {
        let appName = nameDisplay
            .replacingOccurrences(of: ".app", with: "")
            .trimmingCharacters(in: .whitespaces)

        if releaseLabel.isEmpty {
            // 通常版: 数値ビルドはドット連結 "21.3.0.60"、非数値は " / " 区切り "24.7.5 / 20240823.r.1448"
            let versionStr: String
            if showBuild && !versionBuild.isEmpty {
                let isNumeric = versionBuild.allSatisfy(\.isNumber)
                versionStr = isNumeric ? "\(version).\(versionBuild)" : "\(version) - \(versionBuild)"
            } else {
                versionStr = version
            }
            return "\(appName) (\(versionStr))"
        } else {
            // Beta / Prerelease: 従来の表記を維持
            var buildSuffix = ""
            if !versionBuild.isEmpty {
                let isNumeric = versionBuild.allSatisfy(\.isNumber)
                buildSuffix = isNumeric ? " #\(versionBuild)" : ", \(versionBuild)"
            }
            return "\(appName) (\(releaseLabel)) (\(version)\(buildSuffix))"
        }
    }
}
