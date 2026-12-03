import SwiftUI
import CoreText

/// Roboto 300/400/500/700, bundled in Resources/Fonts and registered at launch.
enum FluxFont {
    static let files = ["Roboto-Light", "Roboto-Regular", "Roboto-Medium", "Roboto-Bold"]

    static func registerAll() {
        for name in files {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

enum RobotoWeight {
    case light, regular, medium, bold

    var postScriptName: String {
        switch self {
        case .light: return "Roboto-Light"
        case .regular: return "Roboto-Regular"
        case .medium: return "Roboto-Medium"
        case .bold: return "Roboto-Bold"
        }
    }
}

extension Font {
    /// Roboto that scales with Dynamic Type.
    static func roboto(_ size: CGFloat, _ weight: RobotoWeight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.postScriptName, size: size, relativeTo: style)
    }
}
