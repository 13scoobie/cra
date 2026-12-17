import CraCore
import Testing

/// Settings ▸ General and Settings ▸ Profiles offer the same engines as a space's Search Engine menu: the
/// profile's built-in engines and the ones the user added on chrome://settings/searchEngines (a custom Kagi,
/// for example), then Startpage. They left out every custom engine, so Kagi could be a space's engine but not
/// the profile's default.
struct SearchEngineChoicesTests {
    typealias E = SiteSearchTests
    static let kagi = ChromiumSearchEngine(id: 40, name: "Kagi", keyword: "k", url: "https://kagi.com/search?q={searchTerms}")
    static let autoAdded = ChromiumSearchEngine(
        id: 41, name: "YouTube", keyword: "youtube.com",
        url: "https://www.youtube.com/results?search_query={searchTerms}", safeForAutoreplace: true, isActive: 0)
    static let starter = ChromiumSearchEngine(
        id: 42, name: "History", keyword: "@history", url: "chrome://history/?q={searchTerms}",
        safeForAutoreplace: true, isActive: 1, starterPackID: 2)

    @Test func settingsOffersCustomEnginesBesideBuiltInsAndStartpage() {
        let rows = [E.google, E.duck, Self.kagi, Self.autoAdded, Self.starter]
        let settings = ChromiumSearchEngine.settingsChoices(among: rows, current: E.google)
        #expect(settings.map(\.keyword) == ["google.com", "duckduckgo.com", "k", "startpage.com"])
        #expect(ChromiumSearchEngine.spaceChoices(among: rows).map(\.keyword) == settings.map(\.keyword))
    }

    @Test func aCustomDefaultStaysInPlaceAndAnUnknownOneLeads() {
        let rows = [E.google, E.duck, Self.kagi]
        let picked = ChromiumSearchEngine.settingsChoices(among: rows, current: Self.kagi)
        #expect(picked.map(\.keyword) == ["google.com", "duckduckgo.com", "k", "startpage.com"])
        let legacy = ChromiumSearchEngine.settingsChoices(among: [E.google, E.duck], current: ChromiumSearchEngine(.kagi))
        #expect(legacy.map(\.keyword) == ["kagi.com", "google.com", "duckduckgo.com", "startpage.com"])
    }
}
