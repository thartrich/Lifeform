import Foundation

/// Everything someone has made of a card so far. It's kept on this device, so
/// leaving halfway or picking an app that drops the words loses nothing.
struct CardDraft: Equatable, Codable {
    var face: ShareFace
    /// What they'll say with it.
    var post: String
    /// The season's own words when this began, to notice when they've changed.
    private var began: CardWords

    static let longestPost = 1_200

    /// A good start without Apple Intelligence.
    init(_ season: Season) {
        let words = CardWords(season), isOver = season.endedAt != nil
        face = ShareFace(words: words, look: CardLook(CardScene.own(season.home) ?? (isOver ? .sunset : .shore)))
        began = words
        let name = words.title.isEmpty ? "" : " It\(isOver ? " was" : "'s") called \(words.title)."
        post = isOver ? "I just finished a season of my life.\(name)" : "I'm in a new season of my life.\(name)"
    }

    private static func key(_ season: Season) -> String {
        "shareCard-\(season.key)-\(season.endedAt == nil ? "begun" : "finished")"
    }

    /// The one they left, if there is one.
    static func kept(for season: Season) -> CardDraft? {
        guard !season.key.isEmpty, let data = Keeping.defaults.data(forKey: key(season)),
              var draft = try? JSONDecoder().decode(CardDraft.self, from: data) else { return nil }
        let words = CardWords(season)
        if draft.began != words {
            draft.face.words = words
            draft.began = words
        }
        return draft
    }

    func keep(for season: Season) {
        guard !season.key.isEmpty, let data = try? JSONEncoder().encode(self) else { return }
        Keeping.defaults.set(data, forKey: Self.key(season))
    }
}
