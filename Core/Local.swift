import Foundation

// Text people read goes through here in Core, so it can be translated on Apple devices.
// Tests on Linux, which has no translations, get the English back.
#if canImport(Darwin)
func local(_ text: String.LocalizationValue) -> String { String(localized: text) }
#else
func local(_ text: String) -> String { text }
#endif
