import Foundation

#if canImport(Darwin)
/// Text users see, looked up in the package's string catalog
/// (`Resources/Localizable.xcstrings`). Xcode extracts every literal passed
/// here, interpolations included, when `scripts/sync-strings.sh` runs.
func localized(_ value: String.LocalizationValue) -> String {
    String(localized: value, bundle: .module)
}
#else
/// Text users see. Only the Mac app is translated: elsewhere (`vclean` on
/// Linux) the text stays English.
func localized(_ value: String) -> String {
    value
}
#endif
