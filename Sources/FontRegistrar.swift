import CoreText
import Foundation

enum FontRegistrar {
    static func registerBundledFonts() {
        guard let resourceURL = Bundle.main.resourceURL else { return }
        let fontsURL = resourceURL.appendingPathComponent("Fonts", isDirectory: true)
        guard let fileURLs = try? FileManager.default.contentsOfDirectory(
            at: fontsURL,
            includingPropertiesForKeys: nil
        ) else {
            return
        }

        for fileURL in fileURLs where ["ttf", "otf"].contains(fileURL.pathExtension.lowercased()) {
            CTFontManagerRegisterFontsForURL(fileURL as CFURL, .process, nil)
        }
    }
}
