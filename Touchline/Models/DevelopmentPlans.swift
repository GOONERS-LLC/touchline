//
//  DevelopmentPlans.swift
//  Touchline
//
//  Positions a player can play, how he learns new ones, and the manager's
//  development plan for each player.
//
//  A player is natural in every position on his list and in its close
//  equivalent (left midfield and left wing, striker and centre-forward,
//  full-back and wing-back, holding and central midfield). Anywhere else he
//  is out of position.
//
//  He learns a new position two ways: 12 points of experience make it his.
//  Every match of 45 minutes or more played there is worth 1 point; every
//  month on a "Learn a position" plan is worth 3 (4 with a level 4 or 5
//  training ground). Plan alone takes about four months; playing alone,
//  about twelve matches.
//
//  The other plans focus his monthly training on a group of attributes.
//  Each month a player with room to grow gains a point in one of them,
//  more often when he is young and the training ground is good. When the
//  gains lift his rating in his own position, his overall goes up too.
//

import Foundation

public enum DevelopmentFocus: String, Codable, CaseIterable, Identifiable, Hashable {
    case balanced = "Balanced"
    case finishing = "Finishing"
    case playmaking = "Playmaking"
    case dribbling = "Dribbling and pace"
    case defending = "Defending"
    case physical = "Physical"
    case aerial = "Aerial"
    case mental = "Mental"
    case goalkeeping = "Goalkeeping"
    case newPosition = "Learn a position"

    public var id: String { rawValue }

    public var summary: String {
        switch self {
        case .balanced: return "Normal training. Gains come in his overall rating."
        case .finishing: return "Shooting, composure, off the ball, long shots."
        case .playmaking: return "Passing, vision, first touch, decisions."
        case .dribbling: return "Dribbling, pace, agility, balance."
        case .defending: return "Tackling, marking, positioning, concentration."
        case .physical: return "Stamina, strength, pace, work rate."
        case .aerial: return "Heading, jumping, strength."
        case .mental: return "Composure, decisions, concentration, leadership, teamwork."
        case .goalkeeping: return "Reflexes, handling, positioning, one-on-ones, kicking."
        case .newPosition: return "Learns a new position in about four months, faster if he plays there."
        }
    }

    var attributes: [WritableKeyPath<PlayerAttributes, Int>] {
        switch self {
        case .balanced, .newPosition: return []
        case .finishing: return [\.shooting, \.composure, \.offTheBall, \.longShots]
        case .playmaking: return [\.passing, \.vision, \.firstTouch, \.decisions]
        case .dribbling: return [\.dribbling, \.pace, \.agility, \.balance]
        case .defending: return [\.tackling, \.marking, \.positioning, \.concentration]
        case .physical: return [\.stamina, \.strength, \.pace, \.workRate]
        case .aerial: return [\.heading, \.jumping, \.strength]
        case .mental: return [\.composure, \.decisions, \.concentration, \.leadership, \.teamwork]
        case .goalkeeping: return [\.reflexes, \.handling, \.gkPositioning, \.oneOnOnes, \.kicking]
        }
    }
}

public struct DevelopmentPlan: Codable, Hashable {
    public var focus: DevelopmentFocus
    /// The position he is learning, for `.newPosition`.
    public var targetPosition: Position?

    public init(focus: DevelopmentFocus, targetPosition: Position? = nil) {
        self.focus = focus
        self.targetPosition = targetPosition
    }
}

extension Position {
    /// The role that is the same job under another name: a left midfielder
    /// is a left winger, a striker a centre-forward, a full-back a wing-back.
    var equivalentRoles: [Position] {
        switch self {
        case .LM: return [.LW]
        case .LW: return [.LM]
        case .RM: return [.RW]
        case .RW: return [.RM]
        case .ST: return [.CF]
        case .CF: return [.ST]
        case .LB: return [.LWB]
        case .LWB: return [.LB]
        case .RB: return [.RWB]
        case .RWB: return [.RB]
        case .CDM: return [.CM]
        case .CM: return [.CDM]
        default: return []
        }
    }
}

extension Player {
    /// Points of experience that make a position his.
    static let positionLearnPoints = 12

    /// Natural in this position: on his list, or its close equivalent.
    public func canPlay(_ position: Position) -> Bool {
        if positions.contains(position) { return true }
        return positions.contains { $0.equivalentRoles.contains(position) }
    }

    /// Every position he plays naturally, listed ones first.
    public var naturalPositions: [Position] {
        var all = positions
        for p in positions { for e in p.equivalentRoles where !all.contains(e) { all.append(e) } }
        return all
    }

    /// Progress (0 to 12) towards learning a position.
    public func learningProgress(_ position: Position) -> Int {
        positionTraining?[position.rawValue] ?? 0
    }

    /// Adds experience in a position; returns true when he has just learned it.
    @discardableResult
    mutating func gainPositionExperience(_ position: Position, points: Int) -> Bool {
        guard position != .GK, primaryPosition != .GK, !canPlay(position), points > 0 else { return false }
        var training = positionTraining ?? [:]
        let total = (training[position.rawValue] ?? 0) + points
        if total >= Self.positionLearnPoints {
            training[position.rawValue] = nil
            positionTraining = training.isEmpty ? nil : training
            positions.append(position)
            if developmentPlan?.focus == .newPosition && developmentPlan?.targetPosition == position {
                developmentPlan = nil
            }
            return true
        }
        training[position.rawValue] = total
        positionTraining = training
        return false
    }

    /// A month of the development plan. Returns a line for the training
    /// report, or nil when nothing came of it this month.
    mutating func applyDevelopmentPlan(trainingLevel: Int) -> String? {
        guard injury == nil, let plan = developmentPlan else { return nil }
        let level = max(1, min(5, trainingLevel))
        switch plan.focus {
        case .balanced:
            return nil
        case .newPosition:
            guard let target = plan.targetPosition else { return nil }
            let learned = gainPositionExperience(target, points: level >= 4 ? 4 : 3)
            return learned ? "\(fullName) has learned to play \(target.displayName)." : nil
        default:
            // Room to grow: below his ceiling, or young enough to keep improving.
            guard overall < potential || age <= 24 else { return nil }
            let ageFactor: Double = age <= 20 ? 1.0 : age <= 23 ? 0.8 : age <= 27 ? 0.55 : age <= 30 ? 0.3 : 0.12
            let chance = ageFactor * (0.4 + Double(level) * 0.12)       // 0.52 to 1.0 at its best
            guard Double.random(in: 0..<1) < chance else { return nil }
            let keys = plan.focus.attributes
            guard let key = keys.filter({ attributes[keyPath: $0] < 99 }).randomElement() else { return nil }
            let before = attributes.calculateOverall(for: primaryPosition)
            attributes[keyPath: key] = min(99, attributes[keyPath: key] + 1)
            let after = attributes.calculateOverall(for: primaryPosition)
            if after > before && overall < potential {
                overall = min(99, overall + 1)
                value = Player.calculateMarketValue(overall: overall, potential: potential, age: age, position: primaryPosition)
                return "\(fullName) improves on his \(plan.focus.rawValue.lowercased()) plan (now \(overall))."
            }
            return nil
        }
    }
}

extension GameState {
    /// Puts one of the user's players on a development plan (nil = balanced).
    public func setDevelopmentPlan(playerId: UUID, plan: DevelopmentPlan?) {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }),
              let p = clubs[c].players.firstIndex(where: { $0.id == playerId }) else { return }
        clubs[c].players[p].developmentPlan = plan?.focus == .balanced ? nil : plan
    }
}
