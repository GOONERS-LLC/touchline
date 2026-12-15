//
//  DealExtras.swift
//  Touchline
//
//  The finer points of a deal: a player going the other way, a pre-contract
//  for someone in his last months, a buy-back clause, a wage cut if the club
//  goes down, and the day a signing is shown to the fans.
//

import Foundation

/// The right to buy a player back from the club he was sold to.
public struct BuyBackClause: Codable, Hashable {
    public var playerId: UUID
    public var playerName: String
    /// Who holds the right, and who must sell.
    public var holderId: UUID
    public var clubId: UUID
    public var fee: Int
    public var until: String
}

/// A player from another club who has signed for next season.
public struct PreContract: Codable, Hashable {
    public var playerId: UUID
    public var playerName: String
    public var fromClubId: UUID
    public var toClubId: UUID
    public var wage: Int
    public var years: Int
}

extension Contract {
    /// What the relegation clause takes off the wage.
    static let relegationWageCut = 0.3
    /// Players want about 4% more to accept one.
    static let relegationClausePrice = 1.04
}

extension GameState {

    // MARK: - Swaps

    /// The user's players who could go the other way.
    public var swapCandidates: [Player] {
        guard let club = userClub, club.players.count > 17 else { return [] }
        return club.players.filter { !$0.isOnLoan && $0.injury == nil }.sorted { $0.value > $1.value }
    }

    /// What the selling club counts him as: nearly his full value if he
    /// would get near their side, about half if he would not.
    public func swapWorth(of player: Player, to seller: Club) -> Int {
        let useful = Double(player.overall) >= seller.startingXIAverageOverall - 5
        return Int(Double(player.value) * (useful ? 0.9 : 0.5))
    }

    /// Why he cannot be part of a deal with this club, or nil.
    func swapProblem(_ id: UUID, seller: Club) -> String? {
        guard let user = userClub, let player = user.player(withId: id), !player.isOnLoan else {
            return "That player is not yours to offer."
        }
        guard user.players.count > 17 else { return "Your squad is too small to send a player the other way." }
        if let refusal = refusalToJoin(player: player, buyer: seller, seller: user) { return refusal }
        if seller.totalWeeklyWageBill + player.wage > Int(Double(seller.finances.wageBudget) * 1.1) {
            return "\(seller.name) cannot afford \(player.fullName)'s wages, so he cannot be part of the deal."
        }
        return nil
    }

    /// Sends the swapped player the other way once the signing is complete.
    func completeSwap(_ id: UUID, to sellerIdx: Int, from userIdx: Int) {
        guard var leaving = clubs[userIdx].removePlayer(withId: id) else { return }
        let worth = swapWorth(of: leaving, to: clubs[sellerIdx])
        leaving.settlingIn = settlingPeriod(for: leaving, from: clubs[userIdx], to: clubs[sellerIdx])
        leaving.contract = Contract(wage: max(500, leaving.wage), yearsRemaining: max(3, leaving.contract?.yearsRemaining ?? 3),
                                    signingDate: season.currentDate)
        leaving.transferStatus = nil
        leaving.awaitingDebut = true
        leaving.squadNumber = nil
        clubs[sellerIdx].addPlayer(leaving)
        clubs[sellerIdx].ensureTacticalIntegrity()
        clubs[userIdx].ensureTacticalIntegrity()
        pendingTransferOffers.removeAll { $0.playerId == id && $0.isIncoming }
        transferHistory.append(TransferRecord(
            playerId: leaving.id, playerName: leaving.fullName,
            fromClubId: clubs[userIdx].id, fromClubName: clubs[userIdx].name,
            toClubId: clubs[sellerIdx].id, toClubName: clubs[sellerIdx].name,
            fee: worth, date: season.currentDate))
    }

    // MARK: - Pre-contracts

    /// From January a player whose deal ends in the summer may sign for next
    /// season, for no fee and without asking his club.
    public func canPreContract(_ player: Player, at club: Club?) -> Bool {
        guard gameMode == .manageClub, let user = userClub, let club, club.id != user.id, !player.isOnLoan,
              (player.contract?.yearsRemaining ?? 2) <= 1, (1...5).contains(currentMonth), !isEndOfSeason,
              preContract(for: player.id) == nil else { return false }
        return rivalry(between: club.id, and: user.id) == nil
    }

    public func preContract(for playerId: UUID) -> PreContract? {
        extras.preContracts.first { $0.playerId == playerId }
    }

    /// With no fee to pay, his agent asks for more than in a normal transfer.
    public func preContractDemand(for player: Player, at club: Club?) -> Int {
        guard let user = userClub else { return player.wage }
        var wage = Double(max(player.wage, player.value / 250)) * 1.15
        wage *= Self.statureWageDiscount(buyer: user, seller: club)
        return Self.roundedWage(max(500, Int(wage)))
    }

    public func offerPreContract(playerId: UUID, wage: Int, years: Int) -> NegotiationReply {
        if let signingBan { return NegotiationReply(.walkedAway, signingBan) }
        guard let user = userClub, let lookup = player(withId: playerId), let club = lookup.club,
              canPreContract(lookup.player, at: club) else {
            return NegotiationReply(.walkedAway, "He cannot sign a pre-contract with you now.")
        }
        let player = lookup.player
        if let refusal = refusalToJoin(player: player, buyer: user, seller: club) { return NegotiationReply(.walkedAway, refusal) }
        // Wages that end this summer make room for next season's.
        let leaving = user.players.filter { ($0.contract?.yearsRemaining ?? 0) <= 1 }.reduce(0) { $0 + $1.payrollWage }
        let agreed = extras.preContracts.filter { $0.toClubId == user.id }.reduce(0) { $0 + $1.wage }
        guard user.totalWeeklyWageBill - leaving + agreed + wage <= wageCeiling(for: user) else {
            return NegotiationReply(.rejected, "The board will not approve it: next season's wage bill would be too high.")
        }
        let demand = Double(preContractDemand(for: player, at: club))
        let floor = demand * termsFlexibility(player: player, buyer: user, seller: club, years: years)
        guard Double(wage) >= floor else {
            let counter = Self.roundedWage(Int(floor.rounded(.up)))
            return NegotiationReply(.countered, "\(player.fullName) turns down \(Player.formatCurrency(wage))/w. He would sign for \(Player.formatCurrency(counter))/w.", counter: counter)
        }
        extras.preContracts.append(PreContract(playerId: player.id, playerName: player.fullName, fromClubId: club.id,
                                               toClubId: user.id, wage: wage, years: max(1, min(8, years))))
        let message = "\(player.fullName) has signed a pre-contract. He joins us for free when his deal with \(club.name) ends this summer, on \(Player.formatCurrency(wage))/w for \(years) year\(years == 1 ? "" : "s")."
        addNews(headline: "\(player.fullName) to Join in the Summer", body: message, category: .transfer, sender: "Director of Football")
        return NegotiationReply(.completed, message)
    }

    /// Runs each summer after contracts tick down and before expired ones are cleared.
    func completePreContracts(date: String) {
        let due = extras.preContracts
        extras.preContracts = []
        for deal in due {
            guard let to = clubs.firstIndex(where: { $0.id == deal.toClubId }) else { continue }
            let from = clubs.firstIndex { $0.player(withId: deal.playerId) != nil }
            var arriving: Player?
            if let from {
                guard from != to, let current = clubs[from].player(withId: deal.playerId) else { continue }
                // A new deal signed since then, or a move, ends the agreement.
                if (current.contract?.yearsRemaining ?? 0) > 0 || current.isOnLoan {
                    if clubs[to].isUserClub {
                        addNews(headline: "\(deal.playerName) Deal Off",
                                body: "\(deal.playerName) signed a new contract before his old one ran out, so he will not be joining us.",
                                category: .transfer, sender: "Director of Football")
                    }
                    continue
                }
                arriving = clubs[from].removePlayer(withId: deal.playerId)
            } else if let i = freeAgents.firstIndex(where: { $0.id == deal.playerId }) {
                arriving = freeAgents.remove(at: i)
            }
            // He has retired.
            guard var player = arriving else { continue }
            let seller = from.map { clubs[$0] }
            player.contract = Contract(wage: deal.wage, yearsRemaining: deal.years, signingDate: date)
            player.settlingIn = settlingPeriod(for: player, from: seller, to: clubs[to])
            player.awaitingDebut = true
            player.squadNumber = nil
            player.transferStatus = nil
            clubs[to].addPlayer(player)
            transferHistory.append(TransferRecord(
                playerId: player.id, playerName: player.fullName,
                fromClubId: seller?.id ?? UUID(), fromClubName: seller?.name ?? "Free Agent",
                toClubId: clubs[to].id, toClubName: clubs[to].name, fee: 0, date: date))
            if clubs[to].isUserClub {
                addNews(headline: "\(player.fullName) Arrives",
                        body: "\(player.fullName) has joined on the free transfer agreed last season.",
                        category: .transfer, sender: "Director of Football")
            }
        }
    }

    // MARK: - Relegation clause

    /// Cuts the wages of every player with the clause at clubs that went down.
    func applyRelegationClauses(_ relegated: Set<UUID>) {
        for c in clubs.indices where relegated.contains(clubs[c].id) {
            var saved = 0, names = 0
            for p in clubs[c].players.indices where clubs[c].players[p].contract?.relegationCut == true {
                let wage = clubs[c].players[p].wage
                let cut = Int(Double(wage) * Contract.relegationWageCut)
                clubs[c].players[p].contract?.wage = wage - cut
                clubs[c].players[p].contract?.relegationCut = nil
                saved += cut
                names += 1
            }
            guard saved > 0 else { continue }
            clubs[c].finances.currentWageBill = clubs[c].totalWeeklyWageBill
            if clubs[c].isUserClub {
                addNews(headline: "Relegation Clauses Take Effect",
                        body: "\(names) player\(names == 1 ? " has" : "s have") taken the 30% wage cut in their contracts. It saves \(Player.formatCurrency(saved)) a week.",
                        category: .finance, sender: "Finance Director")
            }
        }
    }

    // MARK: - Buy-back clauses

    /// Offered on players of 23 and under.
    public func canAskBuyBack(for player: Player) -> Bool { gameMode == .manageClub && player.age <= 23 }

    /// What the clause costs on the fee today.
    static let buyBackDiscount = 0.1

    func buyBackFee(sale: Int, player: Player) -> Int { Self.roundedFee(max(sale * 3 / 2, player.value * 7 / 5)) }

    /// The user's clause on a player, while the club he was sold to still has him.
    public func buyBack(for playerId: UUID) -> BuyBackClause? {
        guard let uid = userClubId else { return nil }
        return extras.buyBacks.first { clause in
            clause.playerId == playerId && clause.holderId == uid && clause.until > season.currentDate
                && club(withId: clause.clubId)?.player(withId: playerId) != nil
        }
    }

    /// Triggers the clause: the fee is settled, and only his wages are left to
    /// agree. Returns a problem, or nil when talks with him are open.
    public func useBuyBack(playerId: UUID) -> String? {
        if let signingBan { return signingBan }
        guard let clause = buyBack(for: playerId), let user = userClub else { return "The clause no longer applies." }
        guard isTransferWindowOpen else { return "The transfer window is closed." }
        guard clause.fee <= user.finances.transferBudget else {
            return "The clause costs \(Player.formatCurrency(clause.fee)). Your transfer budget is \(Player.formatCurrency(user.finances.transferBudget))."
        }
        if let i = liveTalksIndex(for: playerId) {
            pendingTransferOffers[i].status = .withdrawn
            pendingTransferOffers[i].weeksUntilResponse = 0
        }
        extras.rivalBids.removeAll { $0.playerId == playerId }
        pendingTransferOffers.append(TransferOffer(
            playerId: playerId, fromClubId: clause.clubId, toClubId: user.id, fee: clause.fee, status: .personalTerms,
            askingPrice: clause.fee, isIncoming: false, createdDate: season.currentDate, weeksUntilResponse: 3))
        return nil
    }

    func clearOldBuyBacks() {
        let today = season.currentDate
        extras.buyBacks.removeAll { clause in
            clause.until <= today || club(withId: clause.clubId)?.player(withId: clause.playerId) == nil
        }
    }

    // MARK: - Unveiling

    /// How the fans take a signing, with the shirt money a big name brings in.
    public func unveilingReaction(for player: Player) -> (text: String, shirtSales: Int) {
        guard let club = userClub else { return ("", 0) }
        let others = club.players.filter { $0.id != player.id }.map { $0.overall }.sorted(by: >).prefix(11)
        let level = others.isEmpty ? Double(player.overall) : Double(others.reduce(0, +)) / Double(others.count)
        let gap = Double(player.overall) - level
        let sales = gap > 0 ? Int(Double(club.stadiumCapacity) * gap * 0.8) / 1_000 * 1_000 : 0
        switch gap {
        case 5...: return ("Thousands came to the stadium to see him. The fans cannot believe he is here.", sales)
        case 1..<5: return ("A good crowd turned out, and the fans think he makes the side better.", sales)
        case -4..<1:
            return (player.age <= 21 && player.potential >= Int(level) + 4
                ? "The fans have heard he could be special and want to see him play."
                : "The fans gave him a warm welcome and want to see what he can do.", sales)
        default:
            return (player.age <= 21 ? "Few fans know him yet. He is one for the future."
                : "Some fans asked why the club signed him. He has work to do to win them over.", sales)
        }
    }

    /// Shows him to the fans: his number, and the shirts sold on the day.
    public func unveil(playerId: UUID, number: Int?) {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }),
              let p = clubs[c].players.firstIndex(where: { $0.id == playerId }) else { return }
        if let number, !clubs[c].players.contains(where: { $0.squadNumber == number && $0.id != playerId }) {
            clubs[c].players[p].squadNumber = number
        }
        let sales = unveilingReaction(for: clubs[c].players[p]).shirtSales
        if sales > 0 {
            clubs[c].finances.balance += sales
            seasonLedger?.merchandise += sales
        }
    }
}
