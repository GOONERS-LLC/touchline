//
//  SquadNumbers.swift
//  Touchline
//
//  Shirt numbers for the manager's squad, and the players who want a
//  particular one.
//

import Foundation

extension GameState {

    /// The numbers a position is known for, the best first.
    static func classicNumbers(for position: Position) -> [Int] {
        switch position {
        case .GK: return [1, 13]
        case .RB, .RWB: return [2, 12]
        case .LB, .LWB: return [3, 14]
        case .CB: return [5, 4, 15]
        case .CDM: return [6, 16]
        case .CM: return [8, 18]
        case .CAM: return [10, 20]
        case .RM, .RW: return [7, 17]
        case .LM, .LW: return [11, 21]
        case .ST, .CF: return [9, 10, 19]
        }
    }

    public func freeNumbers() -> [Int] {
        let taken = Set((userClub?.players ?? []).compactMap { $0.squadNumber })
        return (1...99).filter { !taken.contains($0) }
    }

    /// What he can change to: his position's usual numbers, taken or not,
    /// then the free ones.
    public func numberChoices(for player: Player) -> [Int] {
        let classic = Self.classicNumbers(for: player.primaryPosition).filter { $0 != player.squadNumber }
        let rest = freeNumbers().filter { !classic.contains($0) }.prefix(30)
        return classic + Array(rest)
    }

    /// Gives a number to anyone without one, and sorts out two players with
    /// the same one. The better player has first pick.
    func ensureSquadNumbers() {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        var taken = Set<Int>()
        var missing: [Int] = []
        let order = clubs[c].players.indices.sorted { clubs[c].players[$0].overall > clubs[c].players[$1].overall }
        for p in order {
            if let n = clubs[c].players[p].squadNumber, (1...99).contains(n), taken.insert(n).inserted { continue }
            missing.append(p)
        }
        for p in missing {
            let classic = Self.classicNumbers(for: clubs[c].players[p].primaryPosition)
            guard let n = (classic + Array(12...99) + Array(2...11)).first(where: { !taken.contains($0) }) else { continue }
            taken.insert(n)
            clubs[c].players[p].squadNumber = n
        }
    }

    /// Changes a number. If someone else wears it, the two swap.
    public func setSquadNumber(_ number: Int, for playerId: UUID) {
        guard (1...99).contains(number), let c = clubs.firstIndex(where: { $0.isUserClub }),
              let p = clubs[c].players.firstIndex(where: { $0.id == playerId }) else { return }
        let old = clubs[c].players[p].squadNumber
        if let other = clubs[c].players.firstIndex(where: { $0.squadNumber == number && $0.id != playerId }) {
            clubs[c].players[other].squadNumber = old
            // A regular who loses his shirt without being asked is not pleased.
            if clubs[c].tactics.startingXI.contains(clubs[c].players[other].id) { clubs[c].players[other].dampenMorale() }
        }
        clubs[c].players[p].squadNumber = number
    }

    /// Now and then a key player asks for a famous shirt another man wears.
    func maybeAskForShirt() {
        guard let club = userClub, Double.random(in: 0..<1) < 0.03,
              !extras.decisions.contains(where: { $0.kind == .shirtNumber }) else { return }
        let level = club.startingXIAverageOverall
        for player in club.players.shuffled() where !player.isOnLoan && Double(player.overall) >= level + 1 {
            guard let wish = Self.classicNumbers(for: player.primaryPosition).first(where: { $0 <= 11 }), player.squadNumber != wish,
                  !Self.classicNumbers(for: player.primaryPosition).contains(player.squadNumber ?? 0),
                  let holder = club.players.first(where: { $0.squadNumber == wish }), holder.overall <= player.overall else { continue }
            raise(CareerDecision(
                kind: .shirtNumber,
                title: "\(player.fullName) Wants the Number \(wish)",
                body: "\(player.fullName) wears \(player.squadNumber.map { "\($0)" } ?? "no number") and would like the number \(wish). \(holder.fullName) has it now.",
                options: [
                    DecisionOption(title: "Give him the shirt", detail: "\(player.lastName)'s morale goes up, \(holder.lastName)'s goes down"),
                    DecisionOption(title: "\(holder.lastName) keeps it", detail: "Even chance that \(player.lastName) takes it badly")
                ],
                playerIds: [player.id, holder.id], number: wish, fallback: 1))
            return
        }
    }
}
