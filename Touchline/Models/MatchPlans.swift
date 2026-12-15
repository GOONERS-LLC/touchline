//
//  MatchPlans.swift
//  Touchline
//
//  The manager's own plans: three saved tactics, a man-marking order for one
//  match, and a comment about the rival manager before a big one.
//

import Foundation

// MARK: - Mind games

/// How the rival manager takes a public comment. Fixed for each manager.
public enum ManagerTemper: String, CaseIterable {
    case hotHeaded, proud, calm

    /// What the press say about him: the hint given before you choose.
    public var hint: String {
        switch self {
        case .hotHeaded: return "He has a short fuse and often bites back."
        case .proud: return "He hates being treated as the underdog."
        case .calm: return "He rarely rises to anything, though praise can relax him."
        }
    }
}

public enum MindGameLine: String, CaseIterable, Identifiable {
    case provoke, dismiss, praise

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .provoke: return "Provoke him"
        case .dismiss: return "Write them off"
        case .praise: return "Praise them"
        }
    }

    public var quote: String {
        switch self {
        case .provoke: return "He will lose his head before half-time. He always does."
        case .dismiss: return "With respect, this is a game we expect to win comfortably."
        case .praise: return "They are the favourites. All the pressure is on them."
        }
    }

    /// The chance it works on each kind of manager.
    func chance(on temper: ManagerTemper) -> Double {
        switch (self, temper) {
        case (.provoke, .hotHeaded), (.dismiss, .proud), (.praise, .calm): return 0.75
        case (.praise, .hotHeaded), (.provoke, .proud): return 0.45
        case (.praise, .proud), (.dismiss, .hotHeaded): return 0.35
        case (.provoke, .calm), (.dismiss, .calm): return 0.2
        }
    }
}

extension GameState {

    // MARK: - Saved tactics

    private var planClubIndex: Int? { clubs.firstIndex(where: { $0.isUserClub }) }

    /// Saves the tactics in use now into a slot, replacing what was there.
    public func saveTacticSlot(_ index: Int, name: String) {
        guard extras.tacticSlots.indices.contains(index), let idx = planClubIndex else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        extras.tacticSlots[index] = TacticSlot(name: trimmed.isEmpty ? "Tactic \(index + 1)" : String(trimmed.prefix(24)),
                                               tactics: clubs[idx].tactics)
    }

    public func useTacticSlot(_ index: Int) {
        guard extras.tacticSlots.indices.contains(index), let slot = extras.tacticSlots[index], let idx = planClubIndex else { return }
        let newShape = slot.formation != clubs[idx].tactics.formation
        slot.apply(to: &clubs[idx].tactics)
        // The same eleven, rearranged. In a live match the bench stays as named.
        if newShape { clubs[idx].fitLineupToFormation(repair: liveMatch == nil) }
    }

    /// The match the plans are for: the one being played, or the next one.
    public var planFixture: Fixture? {
        if let active = activeMatchFixture, !active.isPlayed { return active }
        return nextUserFixture
    }

    /// What these tactics should do against the next (or current) opponent.
    public func tacticsImpact(of plan: Tactics) -> MatchEngine.TacticsImpact? {
        guard let club = userClub, let fixture = planFixture else { return nil }
        let isHome = fixture.homeClubId == club.id
        guard let opponent = self.club(withId: isHome ? fixture.awayClubId : fixture.homeClubId) else { return nil }
        return MatchEngine.impact(of: plan, for: club, against: opponent, isHome: isHome)
    }

    // MARK: - Man-marking

    /// The opponents worth following: their best attacking players first.
    public func markingTargets(in fixture: Fixture) -> [Player] {
        guard let uid = userClubId,
              let opponent = club(withId: fixture.homeClubId == uid ? fixture.awayClubId : fixture.homeClubId) else { return [] }
        var eleven = opponent.startingXIPlayers
        // During a match, the men really on the pitch.
        if let session = liveMatch, session.fixtureId == fixture.id {
            let side = session.home.id == uid ? session.paused.away : session.paused.home
            eleven = side.active.filter { $0.isOnPitch }.map { $0.player }
        }
        return Array(eleven
            .filter { $0.primaryPosition.category == .forward || $0.primaryPosition.category == .midfielder }
            .sorted { $0.overall > $1.overall }
            .prefix(6))
    }

    /// Your starters who could follow him, best first, with how much of his
    /// influence each should take away.
    public func markers(for target: Player) -> [(player: Player, grip: Double)] {
        guard let club = userClub else { return [] }
        return Array(club.startingXIPlayers
            .filter { $0.primaryPosition.category == .defender || $0.primaryPosition.category == .midfielder }
            .map { (player: $0, grip: MatchEngine.markingGrip(marker: $0, target: target)) }
            .sorted { $0.grip > $1.grip }
            .prefix(5))
    }

    public func setMarking(markerId: UUID, targetId: UUID, fixture: Fixture) {
        extras.marking = MarkingOrder(fixtureId: fixture.id, markerId: markerId, targetId: targetId)
    }

    public func clearMarking() { extras.marking = nil }

    public func markingOrder(for fixture: Fixture) -> MarkingOrder? {
        guard let order = extras.marking, order.fixtureId == fixture.id else { return nil }
        return order
    }

    // MARK: - Mind games

    /// Derbies, knockout ties and matches against a side of similar or
    /// greater standing are big enough for the press to ask.
    public func allowsMindGames(_ fixture: Fixture) -> Bool {
        guard let user = userClub, !Self.isPreseason(fixture.competition),
              let opponent = club(withId: fixture.homeClubId == user.id ? fixture.awayClubId : fixture.homeClubId) else { return false }
        return rivalry(between: user.id, and: opponent.id) != nil || fixture.isCupTie
            || fixture.isEuropean || opponent.reputation >= user.reputation - 2
    }

    public func temper(ofManagerOf club: Club) -> ManagerTemper {
        ManagerTemper.allCases[(club.manager.hashValueStable & 0x7FFF_FFFF) % ManagerTemper.allCases.count]
    }

    public func mindGameResult(for fixture: Fixture) -> MindGameResult? {
        guard let result = extras.mindGame, result.fixtureId == fixture.id else { return nil }
        return result
    }

    /// Says it. One comment per match, and the answer is settled at once.
    @discardableResult
    public func playMindGame(_ line: MindGameLine, for fixture: Fixture) -> MindGameResult? {
        guard gameMode == .manageClub, mindGameResult(for: fixture) == nil, liveMatch == nil, !fixture.isPlayed,
              let uid = userClubId,
              let opponent = club(withId: fixture.homeClubId == uid ? fixture.awayClubId : fixture.homeClubId) else { return nil }
        // A manager with a big name gets under people's skin more easily.
        let chance = min(0.85, max(0.1, line.chance(on: temper(ofManagerOf: opponent)) + managerPull * 0.08))
        let roll = Double.random(in: 0..<1)
        let factor: Double
        let message: String
        if roll < chance {
            factor = 0.98
            message = "It worked. \(opponent.manager) was rattled by the question, and \(opponent.name) start about 2% below their best."
        } else if roll < chance + (1 - chance) * 0.5 {
            factor = 1
            message = "\(opponent.manager) laughed it off. No effect on the match."
        } else {
            factor = 1.015
            message = "It backfired. \(opponent.manager) pinned your words to the dressing room wall, and \(opponent.name) start about 1.5% above their usual level."
        }
        let result = MindGameResult(fixtureId: fixture.id, opponentFactor: factor, message: message)
        extras.mindGame = result
        return result
    }

    // MARK: - Into the engine

    /// Adds the manager's plans for this fixture to the engine's settings.
    func applyMatchPlans(to config: inout MatchEngine.SimulationConfig, fixture: Fixture) {
        guard gameMode == .manageClub, let uid = userClubId, fixture.involves(clubId: uid) else { return }
        config.marking = markingOrder(for: fixture)
        if let result = mindGameResult(for: fixture) {
            if fixture.homeClubId == uid {
                config.awayCoachingMultiplier *= result.opponentFactor
            } else {
                config.homeCoachingMultiplier *= result.opponentFactor
            }
        }
    }
}
