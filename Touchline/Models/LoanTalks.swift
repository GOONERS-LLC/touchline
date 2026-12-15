//
//  LoanTalks.swift
//  Touchline
//
//  Negotiating to borrow a player. The offer has six parts: the share of
//  his wages you pay, a loan fee, the playing time you promise, whether his
//  club may recall him in January, a purchase clause and its fee. His club
//  weighs the whole package and either agrees, names its terms (which only
//  ever come down, and are always accepted if you offer them) or walks
//  away. The player has a say too: an established player will not drop
//  to a smaller club to sit on the bench.
//
//  Promises count. A promised starter who plays under 60% of the games (a
//  regular under 35%) can be recalled in January if the club kept that
//  right, and a club whose player was let down will not lend to you again
//  next season.
//

import Foundation

/// The playing time promised to a loanee.
public enum LoanRole: String, CaseIterable, Identifiable, Codable {
    case starter = "Starter"
    case regular = "Regular"
    case squad = "Squad player"
    public var id: String { rawValue }

    /// The share of his new club's matches he must play for the promise to hold.
    var requiredShare: Double {
        switch self {
        case .starter: return 0.6
        case .regular: return 0.35
        case .squad: return 0
        }
    }

    var detail: String {
        switch self {
        case .starter: return "Plays almost every week. Clubs lend young players most happily on this promise."
        case .regular: return "Plays most weeks, rotated now and then."
        case .squad: return "No promise. His club will want more money for it."
        }
    }
}

/// One loan offer from the user.
public struct LoanProposal: Equatable {
    public var wageShare: Int
    public var fee: Int
    public var role: LoanRole
    public var recallClause: Bool
    public var terms: LoanTerms
    public var purchaseFee: Int
}

/// The parent club's last terms in talks still going on.
struct LoanCounter: Equatable {
    var wageShare: Int
    var fee: Int
    var purchaseFee: Int?
    var rounds: Int
    var walkedAway: Bool = false
}

public enum LoanReply: Equatable {
    case agreed(String)
    /// Their terms: wage share, loan fee, and the purchase fee if a clause is in the offer.
    case counter(wageShare: Int, fee: Int, purchaseFee: Int?, message: String)
    case refused(String)
}

extension GameState {

    /// Weeks left in the season, for what a wage share costs in total.
    var loanWeeksLeft: Int {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        guard let now = f.date(from: season.currentDate) else { return 30 }
        var parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: now)
        let year = (parts.month ?? 1) >= 6 ? (parts.year ?? 2026) + 1 : (parts.year ?? 2026)
        parts = DateComponents(year: year, month: 5, day: 31)
        guard let end = Calendar(identifier: .gregorian).date(from: parts) else { return 30 }
        return max(4, Int(end.timeIntervalSince(now) / 604_800))
    }

    /// The purchase fee his club asks for in a clause.
    public func askedPurchaseFee(for player: Player, terms: LoanTerms) -> Int? {
        loanPurchaseFee(for: player, terms: terms)
    }

    /// The loan fee his club would ask for, before the rest of the package.
    public func askedLoanFee(for player: Player) -> Int { loanFee(for: player) }

    /// Talks still open with this player's club, if any.
    func loanCounter(for playerId: UUID) -> LoanCounter? { loanCounters[playerId] }

    /// The club's answer to an offer to borrow a player.
    public func proposeLoan(playerId: UUID, _ offer: LoanProposal) -> LoanReply {
        if let signingBan { return .refused(signingBan) }
        guard isTransferWindowOpen else { return .refused("Loans can only be agreed while a transfer window is open.") }
        guard let userIdx = clubs.firstIndex(where: { $0.isUserClub }),
              let parentIdx = clubs.firstIndex(where: { !$0.isUserClub && $0.player(withId: playerId) != nil }),
              let player = clubs[parentIdx].player(withId: playerId) else {
            return .refused("That player is not available.")
        }
        let parent = clubs[parentIdx]
        let borrower = clubs[userIdx]
        let p = player.lastName
        if player.isOnLoan { return .refused("\(player.fullName) is already out on loan.") }
        if let derby = rivalry(between: parent.id, and: borrower.id) {
            return .refused("\(parent.name) will not lend a player to their \(derby.name) rivals.")
        }
        if let banned = loanBans[parent.id], banned == season.year || nextSeasonYear(after: banned) == season.year {
            return .refused("\(parent.name) have not forgotten how their last loanee was treated. They will not lend to you this season.")
        }
        guard parent.players.count > 20 else {
            return .refused("\(parent.name) cannot spare anyone; their squad is too thin.")
        }
        guard isLoanable(player, at: parent) else {
            return .refused("\(parent.name) see \(player.fullName) as part of their first team and will not lend him.")
        }
        if loanCounters[playerId]?.walkedAway == true {
            return .refused("\(parent.name) have ended the talks. They will not discuss \(p) again in this window.")
        }

        // Is the promise believable? A starter must be good enough to start.
        let fitsIn = wouldStart(player, at: borrower) || Double(player.overall) >= borrower.startingXIAverageOverall - 1
        if offer.role == .starter && !fitsIn {
            return .refused("\(parent.name) don't believe you. \(p) would not walk into your side, whatever you promise.")
        }
        if Double(player.overall) < borrower.startingXIAverageOverall - 6 && offer.role != .squad {
            return .refused("\(parent.name) think \(p) would struggle to get games at your level.")
        }
        // Young players are lent to play.
        if player.age <= 21 && offer.role == .squad {
            return .refused("\(parent.name) lend young players so they play. Without a promise of games there is no deal.")
        }
        // The player's own view: an established player won't step down to sit on the bench.
        let gap = parent.reputation - borrower.reputation
        if player.age >= 24 && gap > 15 && offer.role != .starter {
            return .refused("\(p) has no interest in leaving \(parent.name) for a smaller club unless he is promised a starting place.")
        }

        // What the club wants: a wage share and a fee, moved by the rest of the package.
        var share = minimumWageShare(for: player)
        switch offer.role {
        case .starter: share -= 15
        case .regular: share -= 5
        case .squad: share += 20
        }
        if !offer.recallClause { share += 10 }
        var askedPurchase: Int? = nil
        if offer.terms != .plain, let asked = loanPurchaseFee(for: player, terms: offer.terms) {
            askedPurchase = asked
            // A club that may sell him at its price lends him for less.
            if offer.purchaseFee >= asked { share -= offer.terms == .obligation ? 20 : 5 }
        }
        // A bigger club's name in the shop window helps a little.
        if borrower.reputation > parent.reputation { share -= 5 }
        share = max(25, min(100, share))
        var fee = loanFee(for: player)
        if offer.role == .squad { fee = fee * 3 / 2 }

        // Everything in money: each wage point is a share of his wages for
        // the rest of the season.
        let weeks = loanWeeksLeft
        let perPoint = max(1, player.wage * weeks / 100)
        let wanted = share * perPoint + fee
        let offered = min(100, max(0, offer.wageShare)) * perPoint + max(0, offer.fee)
        let purchaseShort = askedPurchase.map { offer.purchaseFee < $0 } ?? false

        // Offering what they last asked for is always accepted.
        let last = loanCounters[playerId]
        let meetsCounter = last.map { offer.wageShare >= $0.wageShare && offer.fee >= $0.fee
            && (($0.purchaseFee).map { offer.purchaseFee >= $0 } ?? true) } ?? false
        let enough = (offered >= wanted && offer.wageShare >= max(20, share - 30) && !purchaseShort) || meetsCounter

        // The money has to exist.
        if offer.fee > borrower.finances.transferBudget {
            return .refused("The \(Player.formatCurrency(offer.fee)) loan fee is beyond your transfer budget.")
        }
        let weekly = player.wage * min(100, max(0, offer.wageShare)) / 100
        if borrower.totalWeeklyWageBill + weekly > wageCeiling(for: borrower) {
            return .refused("Paying \(offer.wageShare)% of his wages (\(Player.formatCurrency(weekly))/w) would take the wage bill far beyond the board's recommendation.")
        }
        if offer.terms == .obligation, offer.purchaseFee > borrower.finances.balance + borrower.finances.transferBudget {
            return .refused("You could not afford the \(Player.formatCurrency(offer.purchaseFee)) obligation to buy him.")
        }

        if enough {
            let purchase = offer.terms == .plain ? nil : offer.purchaseFee
            guard moveOnLoan(playerId: playerId, fromIdx: parentIdx, toIdx: userIdx,
                             wageShare: min(100, max(0, offer.wageShare)), fee: max(0, offer.fee),
                             buyOption: offer.terms == .option ? purchase : nil,
                             obligation: offer.terms == .obligation ? purchase : nil) else {
                return .refused("The deal fell through.")
            }
            if let i = clubs[userIdx].players.firstIndex(where: { $0.id == playerId }) {
                clubs[userIdx].players[i].loan?.promisedRole = offer.role.rawValue
                clubs[userIdx].players[i].loan?.recallClause = offer.recallClause
                clubs[userIdx].players[i].loan?.appsAtStart = clubs[userIdx].players[i].seasonStats.appearances
            }
            loanCounters[playerId] = nil
            var clauses: [String] = ["You pay \(offer.wageShare)% of his wages"]
            if offer.fee > 0 { clauses.append("a \(Player.formatCurrency(offer.fee)) loan fee") }
            clauses.append("he is promised the role of \(offer.role.rawValue.lowercased())")
            if offer.recallClause { clauses.append("\(parent.name) may recall him in January if he isn't playing") }
            if let purchase {
                clauses.append(offer.terms == .option
                    ? "you may sign him for \(Player.formatCurrency(purchase))"
                    : "you must sign him for \(Player.formatCurrency(purchase)) when the loan ends")
            }
            addNews(headline: "\(player.fullName) Arrives on Loan",
                    body: "\(player.fullName) joins from \(parent.name) on loan until the end of the season. " + clauses.joined(separator: "; ") + ".",
                    category: .transfer, sender: "Director of Football")
            return .agreed("Deal done. \(player.fullName) joins on loan: \(clauses.joined(separator: "; ")).")
        }

        // Too far apart, or too many rounds: they walk away.
        let rounds = (last?.rounds ?? 0) + 1
        let insulting = Double(offered) < Double(wanted) * 0.45
        if insulting && rounds == 1 {
            loanCounters[playerId] = LoanCounter(wageShare: share, fee: fee, purchaseFee: askedPurchase, rounds: rounds)
            return .refused("\(parent.name) laugh that one off. Come back with something serious, or they will stop listening.")
        }
        if insulting || rounds > 4 {
            loanCounters[playerId] = LoanCounter(wageShare: share, fee: fee, purchaseFee: askedPurchase, rounds: rounds, walkedAway: true)
            return .refused(rounds > 4
                ? "\(parent.name) have had enough of the back and forth. Talks over \(p) are finished for this window."
                : "\(parent.name) find the offer insulting and end the talks.")
        }

        // Their terms: a wage share and fee that make up the gap, never
        // higher than last time.
        var counterShare = min(100, max(offer.wageShare, share))
        let missing = max(0, wanted - counterShare * perPoint)
        var counterFee = max(offer.fee, (missing + 9_999) / 10_000 * 10_000)
        var counterPurchase = askedPurchase
        if let last {
            counterShare = min(counterShare, last.wageShare)
            counterFee = min(counterFee, last.fee)
            if let lp = last.purchaseFee, let cp = counterPurchase { counterPurchase = min(cp, lp) }
        }
        loanCounters[playerId] = LoanCounter(wageShare: counterShare, fee: counterFee, purchaseFee: counterPurchase, rounds: rounds)

        var reasons: [String] = []
        if offer.wageShare < share { reasons.append("they want you to cover more of his wages") }
        if purchaseShort, let asked = askedPurchase {
            reasons.append("\(Player.formatCurrency(asked)) is the lowest they would sell him for")
        }
        if !offer.recallClause && offer.role != .starter { reasons.append("without a recall clause they want more reassurance") }
        if offer.role == .squad { reasons.append("with no promise of games he costs more") }
        let joined = reasons.joined(separator: ", ")
        let why = joined.isEmpty ? "" : " " + joined.prefix(1).uppercased() + String(joined.dropFirst()) + "."
        let purchaseText = counterPurchase.map { offer.terms == .option ? ", an option to buy at \(Player.formatCurrency($0))" : ", an obligation to buy at \(Player.formatCurrency($0))" } ?? ""
        let message = "\(parent.name) would lend \(p) for \(counterShare)% of his wages"
            + (counterFee > 0 ? " and a \(Player.formatCurrency(counterFee)) loan fee" : " with no loan fee")
            + purchaseText + "." + why
            + (rounds >= 3 ? " Their patience is running out." : "")
        return .counter(wageShare: counterShare, fee: counterFee, purchaseFee: counterPurchase, message: message)
    }

    // MARK: - Promises

    /// His appearances and his new club's matches since the loan began.
    func loanPlayingTime(of player: Player, at club: Club) -> (apps: Int, matches: Int)? {
        guard let loan = player.loan else { return nil }
        let apps = player.seasonStats.appearances - (loan.appsAtStart ?? 0)
        let matches = season.fixtures.filter {
            $0.isPlayed && $0.date >= loan.startDate && ($0.homeClubId == club.id || $0.awayClubId == club.id)
        }.count
        return (max(0, apps), matches)
    }

    /// Whether a playing-time promise has been broken (needs 6 matches to judge).
    func loanPromiseBroken(_ player: Player, at club: Club) -> Bool {
        guard let raw = player.loan?.promisedRole, let role = LoanRole(rawValue: raw), role != .squad,
              let time = loanPlayingTime(of: player, at: club), time.matches >= 6 else { return false }
        return Double(time.apps) < Double(time.matches) * role.requiredShare
    }

    /// January: clubs with a recall clause take back players the user
    /// promised games and didn't play. Run weekly while the window is open.
    func recallBrokenPromiseLoans() {
        guard isTransferWindowOpen, season.currentDate.dropFirst(5).hasPrefix("01"),
              let userIdx = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let broken = clubs[userIdx].players.filter {
            $0.loan?.recallClause == true && loanPromiseBroken($0, at: clubs[userIdx])
        }
        for player in broken {
            guard let loan = player.loan,
                  let parentIdx = clubs.firstIndex(where: { $0.id == loan.parentClubId }),
                  var moved = clubs[userIdx].removePlayer(withId: player.id) else { continue }
            let time = loanPlayingTime(of: player, at: clubs[userIdx])
            moved.loan = nil
            clubs[parentIdx].addPlayer(moved)
            clubs[userIdx].ensureTacticalIntegrity()
            clubs[userIdx].finances.currentWageBill = clubs[userIdx].totalWeeklyWageBill
            addNews(headline: "\(clubs[parentIdx].name) Recall \(player.fullName)",
                    body: "You promised \(player.fullName) he would be a \(loan.promisedRole?.lowercased() ?? "regular"), but he has played \(time?.apps ?? 0) of \(time?.matches ?? 0) matches. \(clubs[parentIdx].name) have used their recall clause and taken him back.",
                    category: .transfer, sender: clubs[parentIdx].name)
        }
    }

    /// Summer: a club whose loanee was let down won't lend to the user next
    /// season. Call before the loanees go home.
    func judgeLoanPromises() {
        guard let userIdx = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        for player in clubs[userIdx].players where loanPromiseBroken(player, at: clubs[userIdx]) {
            guard let loan = player.loan else { continue }
            loanBans[loan.parentClubId] = season.year
            let time = loanPlayingTime(of: player, at: clubs[userIdx])
            addNews(headline: "\(loan.parentClubName) Unhappy Over \(player.lastName)",
                    body: "\(player.fullName) was promised games and played \(time?.apps ?? 0) of \(time?.matches ?? 0). \(loan.parentClubName) will not lend you a player next season.",
                    category: .transfer, sender: loan.parentClubName)
        }
    }
}

extension GameState {
    /// "2026-27" becomes "2027-28".
    func nextSeasonYear(after year: String) -> String {
        guard let start = Int(year.prefix(4)) else { return year }
        return "\(start + 1)-\(String(format: "%02d", (start + 2) % 100))"
    }
}

// MARK: - Lending your players

extension GameState {

    /// What a club asking to borrow one of the user's players offered: the
    /// share of his wages they would pay.
    func loanRequestShare(_ offer: TransferOffer, wage: Int) -> Int {
        wage > 0 ? min(100, (offer.offeredWage ?? wage) * 100 / wage) : 100
    }

    /// The user's terms for lending a player to a club that asked for him.
    /// The borrowing club agrees, names its best terms (which only go up
    /// towards yours, and are always accepted) or pulls out.
    public func respondToLoanRequest(offerId: UUID, _ demand: LoanProposal) -> LoanReply {
        guard let oIdx = pendingTransferOffers.firstIndex(where: { $0.id == offerId }) else {
            return .refused("That request has gone.")
        }
        let offer = pendingTransferOffers[oIdx]
        guard offer.isIncoming, offer.isLoan, offer.isLive else { return .refused("That request is no longer open.") }
        guard isTransferWindowOpen else { return .refused("Loans can only be agreed while a transfer window is open.") }
        guard let userIdx = clubs.firstIndex(where: { $0.isUserClub }),
              let hostIdx = clubs.firstIndex(where: { $0.id == offer.toClubId }),
              let player = clubs[userIdx].player(withId: offer.playerId), !player.isOnLoan else {
            return .refused("That player is not available.")
        }
        guard clubs[userIdx].players.count > 16 else {
            return .refused("You need at least 17 players to lend one out.")
        }
        let host = clubs[hostIdx]
        let p = player.lastName
        if loanCounters[offerId]?.walkedAway == true {
            return .refused("\(host.name) have pulled out of the talks for \(p).")
        }

        // What they can pay: the wage room they have, and a fee from their budget.
        let room = max(0, host.finances.wageBudget - host.totalWeeklyWageBill)
        var maxShare = player.wage > 0 ? min(100, room * 100 / player.wage) : 100
        maxShare = max(maxShare, loanRequestShare(offer, wage: player.wage))
        let feeCap = max(0, min(host.finances.transferBudget, player.value / 8) / 10_000 * 10_000)
        let starts = wouldStart(player, at: host)

        // The promise they can make.
        if demand.role == .starter && !starts {
            return .refused("\(host.name) can't promise \(p) a starting place: he would not walk into their side. They could make him a regular.")
        }
        // Every clause has a price.
        var share = maxShare
        if demand.recallClause { share -= 5 }
        if demand.role == .starter { share -= 5 }
        var askPurchase: Int? = nil
        switch demand.terms {
        case .plain: break
        case .option:
            let most = player.value * 13 / 10 / 50_000 * 50_000
            if demand.purchaseFee <= most { share += 5 } else { askPurchase = most }
        case .obligation:
            let most = player.value * 105 / 100 / 50_000 * 50_000
            let canAfford = host.finances.balance + host.finances.transferBudget >= demand.purchaseFee
            let wantsHim = Double(player.overall) >= host.startingXIAverageOverall - 2
            if !wantsHim {
                return .refused("\(host.name) like \(p), but not enough to commit to buying him. Try an option to buy, or no clause.")
            }
            if !canAfford || demand.purchaseFee > most { askPurchase = min(most, host.finances.balance + host.finances.transferBudget) / 50_000 * 50_000 }
            else { share += 10 }
        }
        share = max(0, min(100, share))

        let perPoint = max(1, player.wage * loanWeeksLeft / 100)
        let theyCan = share * perPoint + feeCap
        let youWant = min(100, max(0, demand.wageShare)) * perPoint + max(0, demand.fee)
        let last = loanCounters[offerId]
        let meetsCounter = last.map { demand.wageShare <= $0.wageShare && demand.fee <= $0.fee
            && (($0.purchaseFee).map { demand.purchaseFee <= $0 } ?? true) } ?? false
        let fits = demand.wageShare <= share && demand.fee <= feeCap && askPurchase == nil

        if fits || meetsCounter {
            guard moveOnLoan(playerId: player.id, fromIdx: userIdx, toIdx: hostIdx,
                             wageShare: min(100, max(0, demand.wageShare)), fee: max(0, demand.fee),
                             buyOption: demand.terms == .option ? demand.purchaseFee : nil,
                             obligation: demand.terms == .obligation ? demand.purchaseFee : nil) else {
                return .refused("The deal fell through.")
            }
            if let i = clubs[hostIdx].players.firstIndex(where: { $0.id == player.id }) {
                clubs[hostIdx].players[i].loan?.promisedRole = demand.role.rawValue
                clubs[hostIdx].players[i].loan?.recallClause = demand.recallClause
                clubs[hostIdx].players[i].loan?.appsAtStart = clubs[hostIdx].players[i].seasonStats.appearances
            }
            pendingTransferOffers[oIdx].status = .completed
            pendingTransferOffers[oIdx].weeksUntilResponse = 0
            markOfferMailRead(offerId: offerId)
            loanCounters[offerId] = nil
            var clauses = ["\(host.name) pay \(demand.wageShare)% of his wages"]
            if demand.fee > 0 { clauses.append("a \(Player.formatCurrency(demand.fee)) loan fee") }
            clauses.append("he goes as a \(demand.role.rawValue.lowercased())")
            clauses.append(demand.recallClause ? "you may recall him in a window" : "you can only recall him if they break their promise")
            if demand.terms == .option { clauses.append("they may sign him for \(Player.formatCurrency(demand.purchaseFee))") }
            if demand.terms == .obligation { clauses.append("they must sign him for \(Player.formatCurrency(demand.purchaseFee)) when the loan ends") }
            addNews(headline: "\(player.fullName) Joins \(host.name) on Loan",
                    body: "\(player.fullName) will play for \(host.name) until the end of the season. " + clauses.joined(separator: "; ") + ".",
                    category: .transfer, sender: "Head of Loans")
            return .agreed("Deal done. \(player.fullName) joins \(host.name) on loan: \(clauses.joined(separator: "; ")).")
        }

        let rounds = (last?.rounds ?? 0) + 1
        if rounds > 4 || (rounds >= 2 && Double(youWant) > Double(theyCan) * 2.2) {
            loanCounters[offerId] = LoanCounter(wageShare: share, fee: feeCap, purchaseFee: askPurchase, rounds: rounds, walkedAway: true)
            pendingTransferOffers[oIdx].status = .withdrawn
            pendingTransferOffers[oIdx].weeksUntilResponse = 0
            markOfferMailRead(offerId: offerId)
            return .refused("\(host.name) have pulled out. They will look for someone else.")
        }

        // Their best terms, never lower than last time.
        var counterShare = min(share, max(0, demand.wageShare))
        var counterFee = min(feeCap, max(0, demand.fee)) / 10_000 * 10_000
        var counterPurchase = askPurchase
        if let last {
            counterShare = max(counterShare, last.wageShare)
            counterFee = max(counterFee, last.fee)
            if let lp = last.purchaseFee, let cp = counterPurchase { counterPurchase = max(cp, lp) }
        }
        loanCounters[offerId] = LoanCounter(wageShare: counterShare, fee: counterFee, purchaseFee: counterPurchase, rounds: rounds)

        var reasons: [String] = []
        if demand.wageShare > share { reasons.append("\(counterShare)% of his wages is all their budget allows") }
        if demand.fee > feeCap { reasons.append(feeCap == 0 ? "they have no money for a loan fee" : "they can't go above \(Player.formatCurrency(feeCap)) as a fee") }
        if let askPurchase { reasons.append("\(Player.formatCurrency(askPurchase)) is the most they would commit to buy him for") }
        let joined = reasons.joined(separator: "; ")
        let message = "\(host.name) offer \(counterShare)% of his wages"
            + (counterFee > 0 ? " and a \(Player.formatCurrency(counterFee)) loan fee" : " and no loan fee")
            + (counterPurchase.map { ", with the clause at \(Player.formatCurrency($0))" } ?? "")
            + "." + (joined.isEmpty ? "" : " " + joined.prefix(1).uppercased() + String(joined.dropFirst()) + ".")
            + (rounds >= 3 ? " They won't wait much longer." : "")
        return .counter(wageShare: counterShare, fee: counterFee, purchaseFee: counterPurchase, message: message)
    }
}
