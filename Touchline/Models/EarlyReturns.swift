//
//  EarlyReturns.swift
//  Touchline
//
//  Two conditions a player can carry into matches: coming back from an
//  injury before he is healed, and settling into a new country.
//

import Foundation

/// A player back before his injury has healed. Until `daysLeft` runs out he
/// plays below his level and is far likelier to break down again.
public struct RushedReturn: Codable, Hashable {
    public var type: InjuryType
    /// The length of the original lay-off; a relapse is half as long again.
    public var totalDays: Int
    public var daysLeft: Int

    /// Times the normal risk of injury in a match.
    static let riskFactor = 5.0
    /// His level while the injury is still healing.
    static let levelFactor = 0.95
}

/// A signing from abroad finding his feet.
public struct SettlingIn: Codable, Hashable {
    public var daysLeft: Int
    public var totalDays: Int

    /// 0.94 on arrival, rising to 1.0 once he is settled.
    var levelFactor: Double {
        1.0 - 0.06 * Double(max(0, daysLeft)) / Double(max(1, totalDays))
    }
    public var weeksLeft: Int { max(1, Int((Double(daysLeft) / 7).rounded(.up))) }
}

extension Player {
    /// What an unhealed injury and a new country take off his level.
    var circumstanceFactor: Double {
        (rushedReturn == nil ? 1.0 : RushedReturn.levelFactor) * (settlingIn?.levelFactor ?? 1.0)
    }

    /// Days passing for both conditions.
    mutating func passDaysForCircumstances(_ days: Int) {
        if var back = rushedReturn {
            back.daysLeft -= days
            rushedReturn = back.daysLeft > 0 ? back : nil
        }
        if var settling = settlingIn {
            settling.daysLeft -= days
            settlingIn = settling.daysLeft > 0 ? settling : nil
        }
    }
}

extension GameState {

    // MARK: - Coming back early

    /// An injured player can be rushed back once 60% of his lay-off is done.
    public func canReturnEarly(_ player: Player) -> Bool {
        guard gameMode == .manageClub, let injury = player.injury,
              userClub?.player(withId: player.id) != nil else { return false }
        return injury.daysRemaining * 100 <= injury.totalDays * 40
    }

    /// The chance of an injury over a full match: if he came back today, and
    /// for the same player fully healed.
    public func earlyReturnRisk(for player: Player) -> (early: Int, normal: Double) {
        let base = InjuryEngine.baseMatchRisk(player: player, proneness: InjuryEngine.proneness(of: player))
        let pressing = userClub?.tactics.pressing ?? .medium
        let risk = InjuryEngine.matchInjuryRisk(base: base, fatigue: 25, minute: 45, pressing: pressing, carryingKnock: false)
        let normal = MatchEngine.injuryChancePerMatch(risk: risk)
        return (max(1, Int((normal * RushedReturn.riskFactor * 100).rounded())), normal * 100)
    }

    @discardableResult
    public func returnEarly(playerId: UUID) -> Bool {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }),
              let p = clubs[c].players.firstIndex(where: { $0.id == playerId }),
              let injury = clubs[c].players[p].injury, canReturnEarly(clubs[c].players[p]) else { return false }
        clubs[c].players[p].injury = nil
        clubs[c].players[p].rushedReturn = RushedReturn(type: injury.type, totalDays: injury.totalDays,
                                                        daysLeft: injury.daysRemaining + 7)
        clubs[c].players[p].matchFitness = injury.totalDays >= 60 ? 55 : injury.totalDays >= 21 ? 65 : 75
        clubs[c].players[p].sharpness = min(clubs[c].players[p].sharpness, injury.totalDays >= 60 ? 35 : 50)
        let player = clubs[c].players[p]
        addNews(headline: "\(player.fullName) Back Early",
                body: "\(player.fullName) is available again before his \(injury.type.displayName.lowercased()) has healed. For the next \(Injury.durationText(days: injury.daysRemaining + 7)) he plays about 5% below his level and is five times likelier than usual to be hurt. A relapse would be worse than the first injury.",
                category: .injury, sender: "Medical Department")
        return true
    }

    // MARK: - Settling in

    /// The spell a signing needs to settle, or nil when the move is not to a
    /// new country. Countrymen in the squad and a steady character shorten it.
    func settlingPeriod(for player: Player, from seller: Club?, to buyer: Club) -> SettlingIn? {
        let country = buyer.leagueTier.country
        if player.nationality == country.displayName { return nil }
        if let seller, seller.leagueTier.country == country { return nil }
        // A free agent with no club to judge by is only abroad if he is foreign,
        // which the first check has settled.
        var weeks = 10
        let countrymen = buyer.players.filter { $0.id != player.id && $0.nationality == player.nationality }.count
        weeks -= min(4, countrymen * 2)
        if player.personality == .professional || player.personality == .leader { weeks -= 2 }
        if player.personality == .nervous { weeks += 3 }
        if player.age >= 28 { weeks -= 1 }
        let days = max(3, weeks) * 7
        return SettlingIn(daysLeft: days, totalDays: days)
    }
}
