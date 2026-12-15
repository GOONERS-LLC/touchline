//
//  RoleRatings.swift
//  Touchline
//
//  Leadership and set-piece ratings. The attribute templates only set what a
//  position is known for, so almost everyone led, shot free kicks and took
//  penalties at exactly 50. These give each player a rating that fits his
//  position, quality and age, with room for specialists.
//

import Foundation

extension PlayerAttributes {
    /// Sets leadership, free kicks, penalties, crossing and balance where the
    /// position's template leaves them out. `roll` returns 0..<1 for each
    /// numbered attribute: random for a new player, fixed for a saved one.
    mutating func setRoleRatings(overall: Int, position: Position, age: Int, roll: (Int) -> Double) {
        /// Most players land near the middle of the range, few at the ends.
        func spread(_ salt: Int, _ range: Double) -> Double {
            (roll(salt) + roll(salt + 50) - 1) * range
        }
        func rated(_ value: Double) -> Int { Int(min(96, max(5, value)).rounded()) }
        let level = Double(overall)

        // Leadership comes with age and experience more than with talent.
        let seasons = Double(min(14, max(0, age - 18)))
        let spine = [Position.GK, .CB, .CDM, .CM].contains(position) ? 4.0 : 0.0
        leadership = rated(36 + seasons * 2 + (level - 60) * 0.3 + spine + spread(1, 20))

        guard position != .GK else {
            freeKicks = rated(13 + spread(2, 8))
            penalties = rated(18 + spread(3, 10))
            crossing = rated(13 + spread(4, 8))
            balance = rated(level - 8 + spread(5, 10))
            return
        }

        let freeKickGap: Double
        let penaltyGap: Double
        switch position {
        case .CAM: freeKickGap = -4; penaltyGap = -2
        case .LW, .RW: freeKickGap = -8; penaltyGap = -4
        case .LM, .RM, .CM: freeKickGap = -8; penaltyGap = -8
        case .CF: freeKickGap = -8; penaltyGap = 0
        case .ST: freeKickGap = -14; penaltyGap = 4
        case .LB, .RB, .LWB, .RWB: freeKickGap = -13; penaltyGap = -15
        case .CDM: freeKickGap = -16; penaltyGap = -13
        case .CB, .GK: freeKickGap = -27; penaltyGap = -21
        }
        freeKicks = rated(level + freeKickGap + spread(2, 18))
        // A striker's template already sets his penalties.
        if position != .ST { penalties = rated(level + penaltyGap + spread(3, 14)) }

        switch position {
        case .CAM: crossing = rated(level - 5 + spread(4, 12))
        case .CM: crossing = rated(level - 9 + spread(4, 12))
        case .CF: crossing = rated(level - 10 + spread(4, 12))
        case .CDM: crossing = rated(level - 15 + spread(4, 12))
        case .ST: crossing = rated(level - 17 + spread(4, 12))
        case .CB: crossing = rated(level - 26 + spread(4, 12))
        default: break      // set by the template of every wide player
        }
        balance = rated(level - 2 + spread(5, 10))
    }
}

extension Player {
    /// Whether he still has the old placeholder ratings. They all began at 50
    /// and moved together each summer, so they are equal to one another
    /// (balance falls a point a year from 35).
    private var hasPlaceholderRatings: Bool {
        let a = attributes
        let pair = primaryPosition == .ST ? a.crossing : a.penalties
        return a.freeKicks == pair && (0...5).contains(a.freeKicks - a.balance)
    }

    /// Replaces the placeholders in an older save. The result depends only on
    /// the player, and a player with real ratings is left alone.
    @discardableResult
    mutating func repairRoleRatings() -> Bool {
        guard hasPlaceholderRatings else { return false }
        var seed: UInt64 = 1469598103934665603
        for b in id.uuidString.utf8 { seed = (seed ^ UInt64(b)) &* 1099511628211 }
        attributes.setRoleRatings(overall: overall, position: primaryPosition, age: age) { salt in
            var x = seed &+ UInt64(salt) &* 0x9E37_79B9_7F4A_7C15
            x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
            x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
            x ^= x >> 31
            return Double(x % 10_000) / 10_000
        }
        return true
    }
}

extension GameState {
    /// Gives everyone in an older save proper leadership and set-piece ratings.
    func repairRoleRatings() {
        for c in clubs.indices {
            var changed = false
            for p in clubs[c].players.indices where clubs[c].players[p].repairRoleRatings() { changed = true }
            for p in clubs[c].academyProspects.indices { clubs[c].academyProspects[p].repairRoleRatings() }
            // The takers were chosen among equals. Yours stay as you set them,
            // apart from a goalkeeper, who is replaced by `updateLineupRoles`.
            if changed && !clubs[c].isUserClub {
                clubs[c].tactics.penaltyTaker = nil
                clubs[c].tactics.freeKickTaker = nil
                clubs[c].tactics.cornerTaker = nil
            }
            clubs[c].updateLineupRoles()
        }
        for p in freeAgents.indices { freeAgents[p].repairRoleRatings() }
        for t in nationalTeams.indices {
            for p in nationalTeams[t].players.indices { nationalTeams[t].players[p].repairRoleRatings() }
        }
    }
}

// MARK: - Games for your club

extension Player {
    /// Games he has played for one of your clubs while you have run it.
    public func games(forClub clubId: UUID) -> Int { clubGames?[clubId.uuidString] ?? 0 }

    mutating func countGame(forClub clubId: UUID) {
        clubGames = (clubGames ?? [:]).merging([clubId.uuidString: 1], uniquingKeysWith: +)
    }
}

extension GameState {
    /// Older saves: the club records hold each player's games in past seasons.
    /// This season's are added unless he arrived after it kicked off, because
    /// his season total then includes games for someone else.
    func seedClubGames() {
        guard let idx = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let clubId = clubs[idx].id
        guard !clubs[idx].players.contains(where: { $0.clubGames != nil }) else { return }
        let past = Dictionary((history.legends[clubId.uuidString] ?? []).map { ($0.id, $0.appearances) },
                              uniquingKeysWith: max)
        let kickOff = "\(season.year.prefix(4))-08-08"
        let newcomers = Set(transferHistory.filter { $0.toClubId == clubId && $0.date >= kickOff }.map(\.playerId))
        for p in clubs[idx].players.indices {
            let player = clubs[idx].players[p]
            let late = newcomers.contains(player.id) || player.isOnLoan || player.awaitingDebut == true
            let games = past[player.id, default: 0] + (late ? 0 : player.seasonStats.appearances)
            if games > 0 { clubs[idx].players[p].clubGames = [clubId.uuidString: games] }
        }
    }
}
