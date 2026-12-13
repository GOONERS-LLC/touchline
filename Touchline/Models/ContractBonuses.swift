//
//  ContractBonuses.swift
//  Touchline
//
//  Performance bonuses in a player's contract: so much per appearance,
//  goal, assist, clean sheet or win. The club pays them after each match.
//
//  Players weigh a bonus by what it should earn them in a season: an
//  appearance bonus is worth a lot to a regular and little to a reserve, a
//  goal bonus a lot to a striker and nothing to a keeper. They count it at
//  75% of that (a bonus is not guaranteed), so every £1 of expected bonus
//  takes about 75p off the wage they need.
//

import Foundation

public enum BonusKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case appearance = "Appearance"
    case goal = "Goal"
    case assist = "Assist"
    case cleanSheet = "Clean sheet"
    case win = "Win"

    public var id: String { rawValue }

    public var perWhat: String {
        switch self {
        case .appearance: return "per appearance"
        case .goal: return "per goal"
        case .assist: return "per assist"
        case .cleanSheet: return "per clean sheet"
        case .win: return "per win he plays in"
        }
    }

    /// Default size as a share of his weekly wage.
    var wageShare: Double {
        switch self {
        case .appearance: return 0.1
        case .goal: return 0.25
        case .assist: return 0.15
        case .cleanSheet: return 0.2
        case .win: return 0.1
        }
    }
}

public struct ContractBonus: Codable, Hashable, Identifiable {
    public var kind: BonusKind
    public var amount: Int
    public var id: BonusKind { kind }

    public init(kind: BonusKind, amount: Int) {
        self.kind = kind
        self.amount = amount
    }
}

/// A bonus the manager can offer one player, sized to his game.
public struct BonusOption: Identifiable, Hashable {
    public let kind: BonusKind
    /// How many times he should earn it in a season.
    public let expectedPerSeason: Double
    public let suggested: Int
    public let step: Int
    public let maximum: Int
    public let reason: String
    public var id: BonusKind { kind }
}

extension GameState {
    /// Matches in a season he should play, by his place in the squad.
    func expectedAppearances(of player: Player, at club: Club?) -> Double {
        guard let club else { return 30 }
        switch squadRole(of: player, at: club) {
        case .keyPlayer: return 42
        case .firstTeam: return 36
        case .rotation: return 24
        case .youngster: return 12
        case .backup, .notNeeded: return 8
        }
    }

    /// The bonuses that suit this player: goal bonuses for forwards, clean
    /// sheets for keepers and defenders, appearance money for youngsters
    /// fighting for a place and veterans near the end. Best suited first.
    public func bonusOptions(for player: Player, wage: Int, at club: Club?) -> [BonusOption] {
        let apps = expectedAppearances(of: player, at: club)
        let pos = player.primaryPosition
        let stats = player.seasonStats
        let played = stats.appearances >= 8
        let goalRate: Double = played ? Double(stats.goals) / Double(stats.appearances) : {
            switch pos {
            case .ST, .CF: return 0.45
            case .LW, .RW: return 0.3
            case .CAM: return 0.22
            case .LM, .RM: return 0.15
            case .CM: return 0.1
            case .CDM: return 0.05
            case .GK: return 0
            default: return 0.04
            }
        }()
        let assistRate: Double = played ? Double(stats.assists) / Double(stats.appearances) : {
            switch pos {
            case .LW, .RW, .CAM: return 0.25
            case .ST, .CF, .CM, .LM, .RM: return 0.15
            case .LB, .RB, .LWB, .RWB: return 0.1
            case .GK: return 0.01
            default: return 0.05
            }
        }()

        func option(_ kind: BonusKind, per: Double, reason: String) -> BonusOption {
            let base = Double(max(wage, 1_000)) * kind.wageShare
            let step = Self.roundedStep(base / 5)
            let suggested = max(step, Int((base / Double(step)).rounded()) * step)
            return BonusOption(kind: kind, expectedPerSeason: apps * per, suggested: suggested,
                               step: step, maximum: suggested * 4, reason: reason)
        }

        var list: [BonusOption] = []
        let young = player.age <= 21
        let veteran = player.age >= 31
        switch pos.category {
        case .forward:
            list.append(option(.goal, per: goalRate, reason: "His goals win matches."))
            list.append(option(.assist, per: assistRate, reason: "He sets up as well as scores."))
        case .midfielder:
            if goalRate >= 0.15 { list.append(option(.goal, per: goalRate, reason: "He chips in with goals.")) }
            list.append(option(.assist, per: assistRate, reason: "He creates chances."))
            if pos == .CDM { list.append(option(.cleanSheet, per: 0.3, reason: "He shields the back four.")) }
        case .defender:
            list.append(option(.cleanSheet, per: 0.3, reason: "Clean sheets are his job."))
            if [.LB, .RB, .LWB, .RWB].contains(pos) { list.append(option(.assist, per: assistRate, reason: "He gets forward and crosses.")) }
        case .goalkeeper:
            list.append(option(.cleanSheet, per: 0.32, reason: "Keepers are judged by clean sheets."))
        }
        list.insert(option(.appearance, per: 1,
                           reason: young ? "Young players want to know they will play."
                               : veteran ? "Veterans want reward for every game they can still give."
                               : "Paid every time he plays."),
                    at: young || veteran ? 0 : list.count)
        list.append(option(.win, per: 0.45, reason: "Shared reward for results."))
        return list
    }

    /// What a set of bonuses should pay him in a season.
    func expectedBonusPerSeason(_ bonuses: [ContractBonus], options: [BonusOption]) -> Double {
        bonuses.reduce(0) { total, b in
            total + Double(b.amount) * (options.first { $0.kind == b.kind }?.expectedPerSeason ?? 0)
        }
    }

    /// The weekly value he puts on these bonuses: three quarters of what
    /// they should earn him, spread over a year.
    func weeklyBonusValue(_ bonuses: [ContractBonus], player: Player, wage: Int, at club: Club?) -> Double {
        let options = bonusOptions(for: player, wage: wage, at: club)
        return expectedBonusPerSeason(bonuses, options: options) * 0.75 / 52
    }

    static func roundedStep(_ raw: Double) -> Int {
        let r = max(50, raw)
        let magnitude = pow(10, floor(log10(r)))
        return max(50, Int((r / magnitude).rounded() * magnitude))
    }
}

extension Club {
    /// Bonuses owed after a match, for every player who earned one.
    func bonusesOwed(minutes: Int, goals: Int, assists: Int, cleanSheet: Bool, won: Bool, contract: Contract?) -> Int {
        guard minutes > 0, let bonuses = contract?.bonuses else { return 0 }
        return bonuses.reduce(0) { total, b in
            switch b.kind {
            case .appearance: return total + b.amount
            case .goal: return total + b.amount * goals
            case .assist: return total + b.amount * assists
            case .cleanSheet: return total + (cleanSheet ? b.amount : 0)
            case .win: return total + (won ? b.amount : 0)
            }
        }
    }
}
