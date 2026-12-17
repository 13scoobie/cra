import AppKit
import SwiftUI

/// Chromium's default search engine, the one chrome://settings/searchEngines sets (Arc: Settings ▸
/// Profiles ▸ Default Search Engine, beside "Search Settings"): its built-in engines, the custom
/// ones the user added there, Startpage, and whichever is the default. The page adds, edits and removes them.
struct SearchEnginePicker: View {
    let store: SidebarStore
    /// The profile whose card this is (nil is Default): the pick is that profile's own, as in Arc (#1057).
    let profileID: UUID?
    @State private var engines: [ChromiumSearchEngine] = []
    @State private var selected = ""
    /// The profile's engine as it searches now, for Kagi's key button (#1284).
    @State private var current: ChromiumSearchEngine?

    var body: some View {
        HStack(spacing: 6) {
            // Not in Arc: Orion's key beside Kagi, for Kagi's private session link (#1284).
            if let current, KagiSessionLink.offers(current) {
                let token = KagiSessionLink.token(of: current)
                Button { askForKagiLink(token: token) } label: {
                    Image(systemName: token == nil ? "key" : "key.fill").font(.system(size: 12))
                }
                .buttonStyle(.borderless)
                .help(token.map { "Kagi private session link \(KagiSessionLink.masked($0))" } ?? "Add a Kagi private session link…")
                .accessibilityLabel("Kagi Private Session Link")
            }
            SearchEngineMenu(engines: engines, selected: selected, pick: pick)
                .fixedSize()
        }
        .onAppear(perform: reload)
        .onChange(of: profileID) { reload() }
    }

    private func reload() {
        let path = store.profilePath(profile: profileID)
        let current = SearchEngines.shared.defaultEngine(profilePath: path, legacy: store.settings.searchEngine)
        // A profile that never loaded has no list of its own yet: Default's built-in engines are the same ones.
        var rows = SearchEngines.shared.keywords(profilePath: path)
        if rows.isEmpty { rows = SearchEngines.shared.keywords(profilePath: nil).filter(\.isBuiltIn) }
        engines = ChromiumSearchEngine.settingsChoices(among: rows, current: current)
        selected = current.keyword
        self.current = current
    }

    private func pick(_ keyword: String) {
        guard let engine = engines.first(where: { $0.keyword == keyword }) else { return }
        SearchEngines.shared.setDefault(engine, profileID: profileID, store: store)
        selected = keyword
        reload()
    }

    /// The Search engine row's pop-up, an NSPopUpButton so a profile's engines stay a plain macOS menu and a
    /// scenario can read its items (as Settings ▸ General's Web engine menu is).
    private struct SearchEngineMenu: NSViewRepresentable {
        let engines: [ChromiumSearchEngine]
        let selected: String
        let pick: (String) -> Void

        func makeCoordinator() -> Coordinator { Coordinator(pick: pick) }

        func makeNSView(context: Context) -> NSPopUpButton {
            let button = NSPopUpButton(frame: .zero, pullsDown: false)
            button.setAccessibilityLabel("Search engine")
            button.target = context.coordinator
            button.action = #selector(Coordinator.choose(_:))
            return button
        }

        func updateNSView(_ button: NSPopUpButton, context: Context) {
            context.coordinator.pick = pick
            let shown = button.itemArray.map { ($0.title, $0.representedObject as? String ?? "") }
            if shown.map(\.0) != engines.map(\.name) || shown.map(\.1) != engines.map(\.keyword) {
                button.removeAllItems()
                for engine in engines {
                    button.addItem(withTitle: engine.name)
                    button.lastItem?.representedObject = engine.keyword
                }
            }
            if let index = engines.firstIndex(where: { $0.keyword == selected }), button.indexOfSelectedItem != index {
                button.selectItem(at: index)
            }
            button.isEnabled = context.environment.isEnabled
        }

        final class Coordinator: NSObject {
            var pick: (String) -> Void

            init(pick: @escaping (String) -> Void) { self.pick = pick }

            @objc func choose(_ sender: NSPopUpButton) {
                if let keyword = sender.selectedItem?.representedObject as? String { pick(keyword) }
            }
        }
    }

    /// The link from kagi.com ▸ Settings ▸ Account, in a field that doesn't show it, with Remove once one is set.
    private func askForKagiLink(token: String?) {
        guard let window = NSApp.keyWindow else { return }
        let alert = NSAlert()
        alert.messageText = "Kagi Private Session Link"
        alert.informativeText = "Paste the private session link from Kagi's Account settings. Searches from this profile, "
            + "its incognito spaces included, then use your Kagi account without signing in. Anyone with the link can search as you."
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 22))
        field.placeholderString = token.map { "Set (\(KagiSessionLink.masked($0)))" } ?? "https://kagi.com/search?token=…"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        if token != nil { alert.addButton(withTitle: "Remove") }
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { response in
            switch response {
            case .alertFirstButtonReturn:
                guard let pasted = KagiSessionLink.token(in: field.stringValue) else {
                    let wrong = NSAlert()
                    wrong.messageText = "That isn't a Kagi session link"
                    wrong.informativeText = "Copy the private session link from kagi.com ▸ Settings ▸ Account and paste it whole."
                    wrong.beginSheetModal(for: window)
                    return
                }
                SearchEngines.shared.setKagiToken(pasted, profileID: profileID, store: store)
            case .alertThirdButtonReturn:
                SearchEngines.shared.setKagiToken(nil, profileID: profileID, store: store)
            default: return
            }
            reload()
        }
    }
}
