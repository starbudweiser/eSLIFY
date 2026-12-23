// Réglages de lecture de Socle : « Police très lisible » (Atkinson Hyperlegible Next, licence OFL, livrée dans
// Resources/fonts), « Taille du texte » (textes seuls) et « Taille de l'interface » (toute la fenêtre, InterfaceZoom.swift).
// Modèle : mGIT (Theme/Look.swift).

import AppKit
import CoreText
import SwiftUI

enum Look {
    static let family = "Atkinson Hyperlegible Next"
    static let textSizes: [Double] = [1, 1.15, 1.3, 1.5]
    nonisolated(unsafe) static var legible = false
    nonisolated(unsafe) static var textScale: CGFloat = 1

    /// Taille de base de la fenêtre (la plus petite à 100 %) : la taille de l'interface la multiplie.
    static let base = NSSize(width: 1040, height: 620)

    private static let registered: Bool = {
        guard let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    /// La police du système reste en place si l'autre ne peut pas être chargée.
    static func apply(legible on: Bool, textScale scale: Double) {
        legible = on && registered
        textScale = CGFloat(scale)
    }

    /// Colonnes de la page Plugins : élargies quand les textes grandissent.
    static var listWidth: CGFloat { (300 * max(1, textScale * 0.8)).rounded() }
    static var detailsWidth: CGFloat { (260 * max(1, textScale * 0.8)).rounded() }

    /// Zone utile de l'écran de la fenêtre (ou de l'écran principal).
    @MainActor static var screenArea: NSSize { (NSApp.mainWindow?.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1440, height: 900) }
}

extension Font {
    /// Toute police de l'appli passe ici. Le texte en chasse fixe (FormID, chemins) garde la police du système.
    static func app(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        let s = size * Look.textScale
        if Look.legible && design != .monospaced { return .custom(Look.family, fixedSize: s).weight(weight) }
        return .system(size: s, weight: weight, design: design)
    }
}

extension View {
    /// Cadre d'un élément qui porte du texte : il grandit avec lui.
    func textFrame(width: CGFloat, height: CGFloat) -> some View {
        frame(width: (width * Look.textScale).rounded(), height: (height * Look.textScale).rounded())
    }
}

/// Contenu de la fenêtre : à la taille d'interface choisie, redessiné quand la police ou la taille du texte changent.
struct ZoomedRoot: View {
    @Bindable var model: AppModel
    var body: some View {
        ZoomedContent(zoom: CGFloat(model.shownZoom)) {
            ContentView(model: model)
                .font(.app(size: 13))
                .id("\(model.legibleFont)-\(model.textSize)")
        }
    }
}
