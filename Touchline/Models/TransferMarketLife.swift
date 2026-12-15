//
//  TransferMarketLife.swift
//  Touchline
//
//  Scouting trips, rumours in the papers, and rival clubs who step in when a
//  fee has been agreed.
//

import Foundation

/// A scout away watching a country's leagues.
public struct ScoutTrip: Codable, Hashable, Identifiable {
    public var id = UUID()
    public var country: LeagueCountry
    public var category: PositionCategory?
    public var scoutName: String
    public var quality: Int
    public var weeksLeft: Int
}

/// The names he came back with.
public struct ScoutReport: Codable, Hashable, Identifiable {
    public var id = UUID()
    public var country: LeagueCountry
    public var scoutName: String
    public var date: String
    public var playerIds: [UUID]
}

/// A story linking one of the manager's players with another club.
public struct TransferRumour: Codable, Hashable {
    public var playerId: UUID
    public var clubId: UUID
    /// True stories end in a bid.
    public var isTrue: Bool
    public var weeksToBid: Int
    /// The manager let it be known he would sell.
    public var encouraged = false
}

/// Another club's offer, made as the manager was about to agree a fee.
public struct RivalBid: Codable, Hashable {
    public var playerId: UUID
    public var sellerId: UUID
    public var clubId: UUID
    public var fee: Int
    public var wage: Int
    public var weeksLeft = 1
}

extension GameState {

    // MARK: - Scouting trips

    /// Countries with clubs in this career.
    public var scoutableCountries: [LeagueCountry] {
        let present = Set(clubs.map { $0.leagueTier.country })
        return LeagueCountry.allCases.filter { present.contains($0) }
    }

    public var scoutingTripCost: Int {
        switch userClub?.leagueTier.level ?? 4 {
        case 1: return 40_000
        case 2: return 20_000
        case 3: return 8_000
        default: return 3_000
        }
    }

    public func scoutingWeeks(for country: LeagueCountry) -> Int {
        let quality = userClub?.bestScout?.quality ?? 1
        let base = country == userClub?.leagueTier.country ? 4 : 6
        return max(2, base - quality / 2)
    }

    /// Sends the club's best scout. Returns why he cannot go, or nil once he has left.
    public func sendScout(to country: LeagueCountry, category: PositionCategory?) -> String? {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return "You do not manage a club." }
        guard let scout = clubs[c].bestScout else { return "You have no scout. Hire one under Youth Academy." }
        guard extras.scoutTrips.isEmpty else { return "\(scout.name) is already away." }
        guard clubs[c].finances.balance >= scoutingTripCost else { return "The club cannot afford the trip." }
        clubs[c].finances.balance -= scoutingTripCost
        extras.scoutTrips.append(ScoutTrip(country: country, category: category, scoutName: scout.name,
                                           quality: scout.quality, weeksLeft: scoutingWeeks(for: country)))
        return nil
    }

    func advanceScouting() {
        for i in extras.scoutTrips.indices { extras.scoutTrips[i].weeksLeft -= 1 }
        let back = extras.scoutTrips.filter { $0.weeksLeft <= 0 }
        extras.scoutTrips.removeAll { $0.weeksLeft <= 0 }
        for trip in back { reportBack(trip) }
    }

    private func reportBack(_ trip: ScoutTrip) {
        guard let user = userClub else { return }
        let level = user.startingXIAverageOverall
        let budget = Double(max(250_000, user.finances.transferBudget))
        var found: [(player: Player, score: Double)] = []
        for club in clubs where !club.isUserClub && club.leagueTier.country == trip.country
            && rivalry(between: club.id, and: user.id) == nil {
            for player in club.players where !player.isOnLoan {
                if let wanted = trip.category, player.primaryPosition.category != wanted { continue }
                let ready = Double(player.overall) >= level - 3
                let promising = player.age <= 21 && Double(player.potential) >= level + 2
                guard ready || promising else { continue }
                let price = Double(sellingValuation(for: player, at: club, buyerReputation: user.reputation))
                guard price <= budget * 1.2, refusalToJoin(player: player, buyer: user, seller: club) == nil else { continue }
                // A better scout is surer of what he has seen.
                let doubt = Double(6 - max(1, min(5, trip.quality)))
                let growth = player.age <= 23 ? Double(player.potential - player.overall) * 0.7 : 0
                found.append((player, Double(player.overall) + growth - price / budget * 3 + Double.random(in: -doubt...doubt)))
            }
        }
        let names = found.sorted { $0.score > $1.score }.prefix(3 + trip.quality).map { $0.player }
        let report = ScoutReport(country: trip.country, scoutName: trip.scoutName, date: season.currentDate, playerIds: names.map { $0.id })
        extras.scoutReports.insert(report, at: 0)
        if extras.scoutReports.count > 8 { extras.scoutReports.removeLast(extras.scoutReports.count - 8) }
        extras.watchedPlayers.formUnion(names.map { $0.id })
        let body = names.isEmpty
            ? "\(trip.scoutName) found nobody in \(trip.country.displayName) who would improve us and fit the budget."
            : "\(trip.scoutName) is back from \(trip.country.displayName) with \(names.count) name\(names.count == 1 ? "" : "s"): "
                + names.map { "\($0.fullName) (\($0.primaryPosition.abbreviation), \($0.age), rated \($0.overall))" }.joined(separator: ", ")
                + ". We now know exactly how good they can become. The list is under Transfers, Scouting."
        addNews(headline: "Scouting Report: \(trip.country.displayName)", body: body, category: .transfer, sender: "Chief Scout")
    }

    // MARK: - Rumours

    func advanceRumours() {
        guard let user = userClub else { return }
        // Stories about players who have left are dead.
        extras.rumours.removeAll { user.player(withId: $0.playerId) == nil }
        if isTransferWindowOpen {
            for i in extras.rumours.indices { extras.rumours[i].weeksToBid -= 1 }
            let due = extras.rumours.filter { $0.weeksToBid <= 0 }
            extras.rumours.removeAll { $0.weeksToBid <= 0 }
            for story in due where story.isTrue { bidFromRumour(story) }
        }

        guard extras.rumours.count < 3, Double.random(in: 0..<1) < (isTransferWindowOpen ? 0.2 : 0.08),
              !extras.decisions.contains(where: { $0.kind == .rumour }) else { return }
        let level = user.startingXIAverageOverall
        let known = Set(extras.rumours.map { $0.playerId })
        let wanted = user.players.filter {
            !$0.isOnLoan && !known.contains($0.id) && $0.settlingIn == nil
                && (Double($0.overall) >= level || ($0.age <= 21 && Double($0.potential) >= level + 5))
        }
        guard let player = wanted.randomElement() else { return }
        let suitors = clubs.filter {
            !$0.isUserClub && $0.reputation > user.reputation && $0.finances.transferBudget >= player.value
                && rivalry(between: $0.id, and: user.id) == nil
                && Double(player.overall) >= $0.startingXIAverageOverall - 5
        }
        guard let suitor = suitors.randomElement() else { return }
        extras.rumours.append(TransferRumour(playerId: player.id, clubId: suitor.id, isTrue: Bool.random(),
                                             weeksToBid: Int.random(in: 1...3)))
        raise(CareerDecision(
            kind: .rumour,
            title: "\(suitor.name) Linked With \(player.fullName)",
            body: "The papers say \(suitor.name) want \(player.fullName). There may be nothing in it. What do you tell him?",
            options: [
                DecisionOption(title: "You are going nowhere", detail: "Likely to reassure him, less so if he is unhappy"),
                DecisionOption(title: "Every player has a price", detail: "Unsettles him, but raises any bid by about 15%"),
                DecisionOption(title: "Say nothing", detail: "Some players shrug it off, others worry")
            ],
            playerIds: [player.id], clubId: suitor.id, fallback: 2))
    }

    private func bidFromRumour(_ story: TransferRumour) {
        guard let user = userClub, let player = user.player(withId: story.playerId), !player.isOnLoan,
              player.transferStatus != .notForSale, user.players.count > 16,
              let buyer = club(withId: story.clubId),
              !pendingTransferOffers.contains(where: { $0.playerId == player.id && $0.isLive }) else { return }
        var bid = Double(sellingValuation(for: player, at: user, buyerReputation: buyer.reputation)) * Double.random(in: 0.9...1.1)
        if story.encouraged { bid *= 1.15 }
        let fee = min(Self.roundedFee(Int(bid)), buyer.finances.transferBudget)
        guard fee >= player.value / 2 else { return }
        let offer = TransferOffer(
            playerId: player.id, fromClubId: user.id, toClubId: buyer.id, fee: fee, status: .pending,
            offeredWage: max(player.wage, fee / 250), contractYears: 4, askingPrice: fee,
            isIncoming: true, createdDate: season.currentDate, weeksUntilResponse: 3)
        pendingTransferOffers.append(offer)
        addNews(headline: "\(buyer.name) Bid for \(player.fullName)",
                body: "The papers were right. \(buyer.name) have offered \(Player.formatCurrency(fee)) for \(player.fullName). Accept the offer, reject it, or negotiate.",
                category: .transfer, sender: buyer.name, transferOfferId: offer.id)
    }

    // MARK: - Hijacked deals

    /// Called when a bid is judged. Nil lets the talks carry on as usual; a
    /// reply means another club is in the way.
    func rivalBidReply(offer: inout TransferOffer, player: Player, seller: Club, value: Double, agreed: Bool) -> NegotiationReply? {
        if let bid = extras.rivalBids.first(where: { $0.playerId == player.id }), let rival = club(withId: bid.clubId) {
            if value >= Double(bid.fee) || offer.fee >= bid.fee {
                extras.rivalBids.removeAll { $0.playerId == player.id }
                // Beating the rival is always enough for the seller.
                offer.counterFee = offer.fee
                return nil
            }
            offer.status = .counterOffer
            offer.counterFee = bid.fee
            return NegotiationReply(.countered, "\(rival.name) have offered \(Player.formatCurrency(bid.fee)) and \(seller.name) will take it unless you match it this week.", counter: bid.fee)
        }
        guard agreed, gameMode == .manageClub, !extras.contestedOffers.contains(offer.id) else { return nil }
        // One chance per set of talks.
        extras.contestedOffers.insert(offer.id)
        guard Double.random(in: 0..<1) < 0.18 else { return nil }
        let fee = Self.roundedFee(Int(max(value, Double(offer.fee)) * Double.random(in: 1.05...1.18)))
        let wage = max(player.wage, player.value / 250)
        let rivals = clubs.filter {
            !$0.isUserClub && $0.id != seller.id && $0.finances.transferBudget >= fee && $0.players.count < 30
                && $0.totalWeeklyWageBill + wage <= wageCeiling(for: $0)
                && Double(player.overall) >= $0.startingXIAverageOverall - 4
                && refusalToJoin(player: player, buyer: $0, seller: seller) == nil
                && rivalry(between: $0.id, and: seller.id) == nil
        }
        guard let rival = rivals.randomElement() else { return nil }
        extras.rivalBids.append(RivalBid(playerId: player.id, sellerId: seller.id, clubId: rival.id, fee: fee, wage: wage))
        offer.status = .counterOffer
        offer.counterFee = fee
        return NegotiationReply(.countered, "\(rival.name) have stepped in with \(Player.formatCurrency(fee)) for \(player.fullName). \(seller.name) will sell to them unless you match it this week.", counter: fee)
    }

    /// Rival bids the manager did not match go through.
    func advanceRivalBids() {
        for i in extras.rivalBids.indices { extras.rivalBids[i].weeksLeft -= 1 }
        let due = extras.rivalBids.filter { $0.weeksLeft <= 0 }
        extras.rivalBids.removeAll { $0.weeksLeft <= 0 }
        for bid in due where isTransferWindowOpen {
            guard let buyer = clubs.firstIndex(where: { $0.id == bid.clubId }),
                  let seller = clubs.firstIndex(where: { $0.id == bid.sellerId }),
                  let player = clubs[seller].player(withId: bid.playerId),
                  completeSigning(player: player, buyerIdx: buyer, sellerIdx: seller, fee: bid.fee, wage: bid.wage, years: 4) else { continue }
            if let i = liveTalksIndex(for: bid.playerId) {
                pendingTransferOffers[i].status = .withdrawn
                pendingTransferOffers[i].weeksUntilResponse = 0
            }
            clubs[buyer].ensureTacticalIntegrity()
            clubs[seller].ensureTacticalIntegrity()
            addNews(headline: "\(clubs[buyer].name) Beat Us to \(player.fullName)",
                    body: "\(player.fullName) has joined \(clubs[buyer].name) from \(clubs[seller].name) for \(Player.formatCurrency(bid.fee)), the deal you decided not to match.",
                    category: .transfer, sender: "Director of Football")
        }
        // Finished talks no longer need remembering.
        let live = Set(pendingTransferOffers.map { $0.id })
        extras.contestedOffers.formIntersection(live)
    }
}
