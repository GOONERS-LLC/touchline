//
//  CareerDecisions.swift
//  Touchline
//
//  Things that land on the manager's desk and want an answer: a rumour about
//  a player, a row on the training ground, a late night out. Each is a card
//  on Home with two or three choices, and every choice says what it does.
//  Unanswered cards settle themselves after two weeks.
//

import Foundation

public enum DecisionKind: String, Codable {
    case rumour, shirtNumber, teamMeeting, fight, scandal
    case testimonial, returningPlayer, charityMatch, tribute
}

public struct DecisionOption: Codable, Hashable {
    public var title: String
    public var detail: String
}

public struct CareerDecision: Codable, Hashable, Identifiable {
    public var id = UUID()
    public var kind: DecisionKind
    public var title: String
    public var body: String
    public var options: [DecisionOption]
    /// The players it concerns, the first being the main one.
    public var playerIds: [UUID] = []
    public var clubId: UUID?
    public var number: Int?
    public var weeksLeft = 2
    /// What happens if nobody answers.
    public var fallback: Int
}

extension GameState {

    /// Cards waiting for an answer, oldest first.
    public var openDecisions: [CareerDecision] { gameMode == .manageClub && !isUnemployed ? extras.decisions : [] }

    func raise(_ decision: CareerDecision) {
        guard extras.decisions.count < 3 else { return }
        extras.decisions.append(decision)
    }

    /// Cards whose player has left are dropped, and old ones settle themselves.
    func ageDecisions() {
        guard let club = userClub else { extras.decisions = []; return }
        extras.decisions.removeAll { card in
            // Retired players are no longer in the squad.
            let aboutSquad = card.kind != .tribute && card.kind != .returningPlayer && card.kind != .charityMatch
            return aboutSquad && card.playerIds.contains { club.player(withId: $0) == nil }
        }
        for i in extras.decisions.indices { extras.decisions[i].weeksLeft -= 1 }
        for card in extras.decisions where card.weeksLeft <= 0 {
            answer(card.id, option: card.fallback)
        }
    }

    /// Carries out a choice. Returns what came of it.
    @discardableResult
    public func answer(_ id: UUID, option: Int) -> String {
        guard let i = extras.decisions.firstIndex(where: { $0.id == id }) else { return "" }
        let card = extras.decisions.remove(at: i)
        guard card.options.indices.contains(option), let c = clubs.firstIndex(where: { $0.isUserClub }) else { return "" }
        let outcome: String
        switch card.kind {
        case .rumour: outcome = answerRumour(card, option, c)
        case .shirtNumber: outcome = answerShirt(card, option, c)
        case .teamMeeting: outcome = answerMeeting(option, c)
        case .fight: outcome = answerFight(card, option, c)
        case .scandal: outcome = answerScandal(card, option, c)
        case .testimonial: outcome = answerTestimonial(card, option, c)
        case .returningPlayer: outcome = answerReturn(card, option, c)
        case .charityMatch: outcome = answerCharity(option, c)
        case .tribute: outcome = answerTribute(card, option, c)
        }
        if !outcome.isEmpty {
            addNews(headline: card.title, body: outcome, category: .general, sender: "Assistant Manager")
        }
        return outcome
    }

    // MARK: - Helpers

    /// Changes one player's mood. A no-op when he has left.
    func cheer(_ id: UUID?, _ c: Int) {
        guard let id, let p = clubs[c].players.firstIndex(where: { $0.id == id }) else { return }
        clubs[c].players[p].boostMorale()
    }

    func upset(_ id: UUID?, _ c: Int) {
        guard let id, let p = clubs[c].players.firstIndex(where: { $0.id == id }) else { return }
        clubs[c].players[p].dampenMorale()
    }

    /// The captain, or his vice-captain, if he is fit and a real leader.
    func strongCaptain(_ club: Club) -> Player? {
        [club.tactics.captain, club.tactics.viceCaptain].compactMap { $0 }
            .compactMap { club.player(withId: $0) }
            .first { !$0.isInjured && $0.attributes.leadership >= 72 }
    }

    // MARK: - Rumours

    private func answerRumour(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard let id = card.playerIds.first, let player = clubs[c].player(withId: id) else { return "" }
        switch option {
        case 0:
            // Believed by most; a player on poor money or out of the side is harder to convince.
            let happy = player.morale != .unhappy && player.morale != .furious
            if Double.random(in: 0..<1) < (happy ? 0.85 : 0.5) {
                cheer(id, c)
                return "\(player.fullName) was glad to hear he is wanted. The story has done no harm."
            }
            upset(id, c)
            return "\(player.fullName) was not convinced, and the story is still on his mind."
        case 1:
            upset(id, c)
            extras.rumours.indices.filter { extras.rumours[$0].playerId == id }.forEach { extras.rumours[$0].encouraged = true }
            return "Word is out that \(player.fullName) can leave for the right price. He is unsettled, and any bid that comes will be about 15% higher."
        default:
            if player.personality != .professional && Double.random(in: 0..<1) < 0.4 {
                upset(id, c)
                return "Your silence unsettled \(player.fullName). He wonders whether the club wants to sell him."
            }
            return "\(player.fullName) paid no attention to the papers."
        }
    }

    // MARK: - Shirt numbers

    private func answerShirt(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard card.playerIds.count == 2, let number = card.number,
              let a = clubs[c].players.firstIndex(where: { $0.id == card.playerIds[0] }),
              let b = clubs[c].players.firstIndex(where: { $0.id == card.playerIds[1] }) else { return "" }
        let asker = clubs[c].players[a], holder = clubs[c].players[b]
        if option == 0 {
            clubs[c].players[b].squadNumber = asker.squadNumber
            clubs[c].players[a].squadNumber = number
            clubs[c].players[a].boostMorale()
            clubs[c].players[b].dampenMorale()
            return "\(asker.fullName) takes the number \(number) shirt and is delighted. \(holder.fullName) is not happy to lose it."
        }
        if Double.random(in: 0..<1) < 0.5 {
            clubs[c].players[a].dampenMorale()
            return "\(holder.fullName) keeps the number \(number). \(asker.fullName) is disappointed."
        }
        return "\(holder.fullName) keeps the number \(number). \(asker.fullName) took it well."
    }

    // MARK: - Team meeting

    private func answerMeeting(_ option: Int, _ c: Int) -> String {
        switch option {
        case 0:
            for p in clubs[c].players.indices where [.unhappy, .furious].contains(clubs[c].players[p].morale) {
                clubs[c].players[p].boostMorale()
            }
            return "The meeting was calm and honest. The unhappiest players left in a better mood."
        case 1:
            var up = 0, down = 0
            for p in clubs[c].players.indices {
                switch clubs[c].players[p].personality {
                case .leader, .professional, .bigGamePlayer: clubs[c].players[p].boostMorale(); up += 1
                case .nervous, .hothead: clubs[c].players[p].dampenMorale(); down += 1
                case .balanced: break
                }
            }
            return "Harsh words were said. \(up) player\(up == 1 ? "" : "s") responded well and \(down) took it badly."
        default:
            guard let captain = strongCaptain(clubs[c]) else {
                return "Your captain had little to say, and the room stayed quiet. Nothing changed."
            }
            for p in clubs[c].players.indices where clubs[c].players[p].morale != .delighted && clubs[c].players[p].morale != .happy {
                clubs[c].players[p].boostMorale()
            }
            return "\(captain.fullName) spoke for ten minutes and everyone listened. The whole squad is in a better mood."
        }
    }

    // MARK: - Training ground fight

    private func answerFight(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard card.playerIds.count == 2, let first = clubs[c].player(withId: card.playerIds[0]),
              let second = clubs[c].player(withId: card.playerIds[1]) else { return "" }
        switch option {
        case 0:
            cheer(first.id, c); upset(second.id, c)
            return "You backed \(first.fullName). He is grateful, and \(second.fullName) feels wronged."
        case 1:
            cheer(second.id, c); upset(first.id, c)
            return "You backed \(second.fullName). He is grateful, and \(first.fullName) feels wronged."
        default:
            let fine = first.wage + second.wage
            clubs[c].finances.balance += fine
            if let captain = strongCaptain(clubs[c]), captain.id != first.id, captain.id != second.id {
                return "Both were fined a week's wages (\(Player.formatCurrency(fine)) to the club). \(captain.fullName) made them shake hands, and it is forgotten."
            }
            upset(first.id, c); upset(second.id, c)
            return "Both were fined a week's wages (\(Player.formatCurrency(fine)) to the club). Neither is pleased, but the squad saw it was fair."
        }
    }

    // MARK: - Late night

    private func answerScandal(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard let id = card.playerIds.first, let player = clubs[c].player(withId: id) else { return "" }
        switch option {
        case 0:
            clubs[c].finances.balance += player.wage * 2
            extras.trouble[id] = 0
            upset(id, c)
            return "\(player.fullName) was fined two weeks' wages (\(Player.formatCurrency(player.wage * 2))). He is angry, but he will not do it again this season."
        case 1:
            extras.trouble[id] = 1
            return "\(player.fullName) was given a final warning. He may or may not listen."
        default:
            extras.trouble[id] = 3
            cheer(id, c)
            // The ones who do everything right notice.
            var noticed = 0
            for p in clubs[c].players.indices where clubs[c].players[p].personality == .professional && clubs[c].players[p].id != id && noticed < 3 {
                clubs[c].players[p].dampenMorale()
                noticed += 1
            }
            return "\(player.fullName) was grateful. " + (noticed > 0 ? "\(noticed) of your model professionals thought it was weak, and he is likely to do it again." : "He is likely to do it again.")
        }
    }
}
