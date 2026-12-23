// Fenêtre « À propos de eSLIFY » : modèle Socle (DESIGN/Socle/swift/AboutWindow.swift), textes dans les 4 langues.

import AppKit
import EslCore

@MainActor
enum About {
    private static var window: NSWindow?

    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300

    static func show() {
        window?.close()  // reconstruite à chaque ouverture : suit la langue choisie dans le menu Langue
        window = makeWindow()
        window?.socleCenter()
        window?.present()
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        field.textColor = secondary ? .secondaryLabelColor : .labelColor
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    /// Nom de l'appli : le « k » prend la couleur du logo (règle Socle « Nom de l'appli »).
    private static func nameLabel() -> NSTextField {
        let field = label("eSLIFY", size: 17, bold: true)
        let text = NSMutableAttributedString(string: "eSLIFY", attributes: [
            .font: NSFont.boldSystemFont(ofSize: 17), .foregroundColor: NSColor.labelColor])
        text.addAttribute(.foregroundColor, value: NSColor(srgbRed: 0x2e / 255, green: 0x8a / 255, blue: 0xd0 / 255, alpha: 1),
                          range: NSRange(location: 0, length: 1))
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        text.addAttribute(.paragraphStyle, value: para, range: NSRange(location: 0, length: text.length))
        field.attributedStringValue = text
        return field
    }

    // Lien « Soutenir » (règle Socle « Fenêtre À propos ») : facultatif et discret, jamais bloquant ni répété ailleurs que dans cette fenêtre.
    nonisolated private static let supportURL = URL(string: "https://github.com/sponsors/starbudweiser")!
    private final class SupportOpener: NSObject { @objc func go() { NSWorkspace.shared.open(About.supportURL) } }
    private static let supportOpener = SupportOpener()

    private static func supportLink() -> NSButton {
        let title = NSAttributedString(string: "♥ " + L("Soutenir le projet"), attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.labelColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue])
        let b = NSButton(title: "", target: supportOpener, action: #selector(SupportOpener.go))
        b.isBordered = false
        b.attributedTitle = title
        return b
    }

    private static func makeWindow() -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let views: [NSView] = [
            icon,
            nameLabel(),
            label(L("Version {v} ({b})", ["v": version, "b": build]), secondary: true),
            label(L("Marque des plugins comme ESL (light master) après avoir vérifié leurs FormID.")),
            label("Starbudweiser & Claude Code (Anthropic)", bold: true),
            label(L("Licence MIT. © 2026 Starbudweiser.")),
            label(L("Fourni en l'état, sans garantie d'aucune sorte."), secondary: true),
            label(L("Police Atkinson Hyperlegible Next (licence OFL). Outil facultatif pex de cecell (GPL-3.0), programme séparé."), secondary: true),
            supportLink(),
        ]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        // Largeur fixée : le texte garde ses marges de chaque côté quelle que soit la langue.
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = L("À propos d'eSLIFY")
        window.isReleasedWhenClosed = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        window.contentView = content
        content.layoutSubtreeIfNeeded()
        content.layoutSubtreeIfNeeded() // les textes à la ligne ne connaissent leur hauteur qu'après une première passe
        window.setContentSize(content.fittingSize)
        return window
    }
}
