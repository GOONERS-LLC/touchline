//
//  ClubLegends.swift
//  Touchline
//
//  What a club does for the players who gave it their best years: a
//  testimonial, a send-off, a statue or a stand, and a job when the boots
//  are hung up. Some go on to manage against you.
//

import Foundation

/// One of the manager's players who has retired.
public struct RetiredPlayer: Codable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var position: String
    public var clubId: UUID
    public var leadership: Int
    /// How well he read the game: the better of decisions and composure.
    public var gameSense: Int
    public var overall: Int
    public var season: String
    /// What he does now, if anything.
    public var job: String?
    /// He has asked the club for a job.
    public var asked = false

    /// 2 to 5 stars as a member of staff.
    public var staffQuality: Int { max(2, min(5, (leadership + gameSense) / 30 - (overall >= 80 ? 0 : 1))) }
}

public struct ClubTribute: Codable, Hashable, Identifiable {
    public enum Kind: String, Codable { case statue, stand }
    public var id = UUID()
    public var kind: Kind
    public var playerId: UUID
    public var playerName: String
    public var clubId: UUID
    public var season: String
}

extension GameState {

    // MARK: - Testimonials

    /// Seasons and games at the manager's club, this season included.
    func service(of player: Player) -> (seasons: Int, games: Int) {
        guard let club = userClub else { return (0, 0) }
        let record = history.legends(for: club.id).first { $0.id == player.id }
        return ((record?.seasons ?? 0) + 1, (record?.appearances ?? 0) + player.seasonStats.appearances)
    }

    /// March and April: a long-serving veteran asks for his match.
    func offerTestimonial() {
        guard [3, 4].contains(currentMonth), let club = userClub else { return }
        let due = club.players.filter { player in
            guard player.age >= 31, !player.isOnLoan, !extras.testimonials.contains(player.id) else { return false }
            let time = service(of: player)
            return time.seasons >= 7 || time.games >= 220
        }
        guard extras.decisions.count < 3, let player = due.max(by: { service(of: $0).games < service(of: $1).games }) else { return }
        extras.testimonials.insert(player.id)
        let time = service(of: player)
        raise(CareerDecision(
            kind: .testimonial, title: "A Testimonial for \(player.fullName)",
            body: "\(player.fullName) has played \(time.games) games in \(time.seasons) seasons for \(club.name). A testimonial match would be a thank-you.",
            options: [
                DecisionOption(title: "Give him every penny", detail: "The whole squad's morale rises. Costs the club \(Player.formatCurrency(club.stadiumCapacity * 2))"),
                DecisionOption(title: "Share the takings", detail: "His morale rises and the club makes \(Player.formatCurrency(club.stadiumCapacity * 6))"),
                DecisionOption(title: "Not this year", detail: "He will be upset")
            ], playerIds: [player.id], fallback: 1))
    }

    func answerTestimonial(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard let id = card.playerIds.first, let player = clubs[c].player(withId: id) else { return "" }
        switch option {
        case 0:
            clubs[c].finances.balance -= clubs[c].stadiumCapacity * 2
            for p in clubs[c].players.indices { clubs[c].players[p].boostMorale() }
            return "The ground was full for \(player.fullName). He was in tears, and the whole squad saw how this club treats its own."
        case 1:
            let share = clubs[c].stadiumCapacity * 6
            clubs[c].finances.balance += share
            seasonLedger?.matchday += share
            cheer(id, c)
            return "A big crowd said thank you to \(player.fullName). The club's share was \(Player.formatCurrency(share))."
        default:
            upset(id, c)
            upset(id, c)
            return "\(player.fullName) had hoped for more after all these years."
        }
    }

    // MARK: - Retirement

    /// The manager's own player has hung up his boots.
    func rememberRetirement(_ player: Player, clubId: UUID) {
        guard gameMode == .manageClub, !extras.retired.contains(where: { $0.id == player.id }) else { return }
        let best = history.legends(for: clubId).first { $0.id == player.id }?.bestRating ?? player.overall
        extras.retired.append(RetiredPlayer(
            id: player.id, name: player.fullName, position: player.primaryPosition.abbreviation, clubId: clubId,
            leadership: player.attributes.leadership,
            gameSense: max(player.attributes.decisions, player.attributes.composure),
            overall: best, season: season.year))
        if extras.retired.count > 60 { extras.retired.removeFirst(extras.retired.count - 60) }
    }

    /// Each summer, after the retirements: the send-offs, the old players who
    /// want to come back, and the ones who become managers elsewhere.
    func runLegendsSummer() {
        guard gameMode == .manageClub else { return }
        extras.trouble = [:]
        if let uid = userClubId {
            sayGoodbye(uid)
            offerReturn(uid)
        }
        appointOldPlayers()
    }

    private func sayGoodbye(_ uid: UUID) {
        let book = history.legends(for: uid)
        let gone = Set(extras.retired.filter { $0.clubId == uid && $0.season == season.year }.map { $0.id })
        let great = book.filter { gone.contains($0.id) && $0.appearances >= 100 }
            .sorted { $0.appearances > $1.appearances }
        for legend in great {
            let output = legend.position == "GK" ? "" : ", \(legend.goals) goals and \(legend.assists) assists"
            addNews(headline: "Farewell, \(legend.name)",
                    body: "\(legend.name) has retired after \(legend.appearances) games\(output) in \(legend.seasons) seasons for us. The players gave him a guard of honour, and the whole ground stood for him.",
                    category: .award, sender: clubName(for: uid))
        }
        guard let legend = great.first, canHonour(legend, with: .stand) || canHonour(legend, with: .statue) else { return }
        let statue = Player.formatCurrency(weeklyTributeIncome(.statue))
        let stand = Player.formatCurrency(weeklyTributeIncome(.stand))
        raise(CareerDecision(
            kind: .tribute, title: "How to Honour \(legend.name)",
            body: "\(legend.name) has retired after \(legend.appearances) games for us. The fans want the club to do something.",
            options: [
                DecisionOption(title: "Build a statue", detail: "Costs \(Player.formatCurrency(statueCost)). Visitors bring in about \(statue) a week"),
                DecisionOption(title: "Name a stand after him", detail: "Free, up to four stands. Brings in about \(stand) a week"),
                DecisionOption(title: "The guard of honour was enough", detail: "Nothing changes. You can still do it later under Club, Legends")
            ], playerIds: [legend.id], weeksLeft: 4, fallback: 2))
    }

    func answerTribute(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard option < 2, let id = card.playerIds.first,
              let legend = history.legends(for: clubs[c].id).first(where: { $0.id == id }) else { return "" }
        return honour(legend, with: option == 0 ? .statue : .stand)
    }

    // MARK: - Statues and stands

    public var statueCost: Int { (userClub?.stadiumCapacity ?? 10_000) * 8 }

    public func weeklyTributeIncome(_ kind: ClubTribute.Kind) -> Int {
        let seats = Double(userClub?.stadiumCapacity ?? 0)
        return max(50, Int(seats * (kind == .statue ? 0.2 : 0.08))) / 10 * 10
    }

    public var clubTributes: [ClubTribute] { extras.tributes.filter { $0.clubId == userClubId } }

    /// Former players with 100 games or more; each can have one tribute.
    public func canHonour(_ legend: LegendRecord, with kind: ClubTribute.Kind) -> Bool {
        guard gameMode == .manageClub, let club = userClub, legend.appearances >= 100, club.player(withId: legend.id) == nil,
              !clubTributes.contains(where: { $0.playerId == legend.id }) else { return false }
        return kind == .statue ? club.finances.balance >= statueCost : clubTributes.filter { $0.kind == .stand }.count < 4
    }

    @discardableResult
    public func honour(_ legend: LegendRecord, with kind: ClubTribute.Kind) -> String {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return "" }
        guard canHonour(legend, with: kind) else {
            return kind == .statue ? "The club cannot pay for a statue now." : "All four stands already carry a name."
        }
        if kind == .statue { clubs[c].finances.balance -= statueCost }
        extras.tributes.append(ClubTribute(kind: kind, playerId: legend.id, playerName: legend.name, clubId: clubs[c].id, season: season.year))
        return kind == .statue
            ? "A statue of \(legend.name) now stands outside \(clubs[c].stadium)."
            : "\(clubs[c].stadium) now has a \(legend.name) Stand."
    }

    func payTributeIncome() {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let income = clubTributes.reduce(0) { $0 + weeklyTributeIncome($1.kind) }
        guard income > 0 else { return }
        clubs[c].finances.balance += income
        seasonLedger?.merchandise += income
    }

    // MARK: - Coming back

    private func offerReturn(_ uid: UUID) {
        let willing = extras.retired.filter {
            $0.clubId == uid && $0.job == nil && !$0.asked && $0.leadership + $0.gameSense >= 130
        }
        guard extras.decisions.count < 3,
              let old = willing.max(by: { $0.leadership + $0.gameSense < $1.leadership + $1.gameSense }),
              let i = extras.retired.firstIndex(where: { $0.id == old.id }) else { return }
        extras.retired[i].asked = true
        raise(CareerDecision(
            kind: .returningPlayer, title: "\(old.name) Wants to Come Back",
            body: "\(old.name) has retired from playing and would like a job at the club. He would be a \(old.staffQuality)-star member of staff on \(Player.formatCurrency(returningWage(old.staffQuality))) a week.",
            options: [
                DecisionOption(title: "Make him a coach", detail: staffNote(.coach)),
                DecisionOption(title: "Make him a scout", detail: staffNote(.scout)),
                DecisionOption(title: "Wish him well", detail: "He may become a manager elsewhere")
            ], playerIds: [old.id], weeksLeft: 4, fallback: 2))
    }

    private func returningWage(_ stars: Int) -> Int { 300 + stars * 500 }

    private func staffNote(_ role: StaffRole) -> String {
        let team = (userClub?.staff ?? []).filter { $0.role == role }
        guard team.count >= Club.staffLimit(role), let weakest = team.min(by: { $0.quality < $1.quality }) else {
            return "Joins your \(role == .coach ? "coaching" : "scouting") staff for no fee"
        }
        return "Replaces \(weakest.name), \(weakest.quality) star\(weakest.quality == 1 ? "" : "s")"
    }

    func answerReturn(_ card: CareerDecision, _ option: Int, _ c: Int) -> String {
        guard option < 2, let id = card.playerIds.first, let i = extras.retired.firstIndex(where: { $0.id == id }) else { return "" }
        let role: StaffRole = option == 0 ? .coach : .scout
        let title = option == 0 ? "coach" : "scout"
        let old = extras.retired[i]
        let team = clubs[c].staff.filter { $0.role == role }
        if team.count >= Club.staffLimit(role), let weakest = team.min(by: { $0.quality < $1.quality }) {
            _ = clubs[c].releaseStaff(withId: weakest.id)
        }
        clubs[c].staff.append(StaffMember(name: old.name, role: role, quality: old.staffQuality, wage: returningWage(old.staffQuality)))
        clubs[c].finances.currentWageBill = clubs[c].totalWeeklyWageBill
        extras.retired[i].job = "\(title.capitalized) at \(clubs[c].name)"
        return "\(old.name) is back at \(clubs[c].name) as a \(title). The fans are delighted."
    }

    /// A natural leader who has no job may be given a club of his own, and
    /// then he manages against you.
    private func appointOldPlayers() {
        for i in extras.retired.indices {
            let old = extras.retired[i]
            let waiting = extras.decisions.contains { $0.kind == .returningPlayer && $0.playerIds.first == old.id }
            guard old.job == nil, !waiting, old.season != season.year, old.leadership >= 65,
                  Double.random(in: 0..<1) < 0.3 else { continue }
            let home = club(withId: old.clubId)
            let taken = Set(extras.retired.map { $0.name })
            let openings = clubs.indices.filter { c in
                let other = clubs[c]
                return !other.isUserClub && other.leagueTier.country == home?.leagueTier.country
                    && other.reputation <= (home?.reputation ?? 60) + 5 && !taken.contains(other.manager)
            }
            guard let c = openings.randomElement() else { continue }
            clubs[c].manager = old.name
            extras.retired[i].job = "Manager of \(clubs[c].name)"
            addNews(headline: "\(old.name) Becomes a Manager",
                    body: "Your former player \(old.name) is the new manager of \(clubs[c].name).",
                    category: .general, sender: NewsItem.newsDesk)
        }
    }

    // MARK: - All-time eleven

    /// The best eleven the club has had since the manager arrived: a keeper,
    /// four defenders, three midfielders and three forwards.
    public func allTimeEleven() -> [LegendRecord] {
        guard let club = userClub else { return [] }
        let book = history.legends(for: club.id).filter { $0.appearances >= 10 }
        func score(_ l: LegendRecord) -> Double {
            Double(l.bestRating) + min(15, Double(l.appearances) / 20) + min(8, Double(l.goals) / 20)
        }
        func category(_ l: LegendRecord) -> PositionCategory? {
            Position.allCases.first { $0.abbreviation == l.position }?.category
        }
        let shape: [(PositionCategory, Int)] = [(.goalkeeper, 1), (.defender, 4), (.midfielder, 3), (.forward, 3)]
        var eleven: [LegendRecord] = []
        for (wanted, count) in shape {
            eleven += book.filter { category($0) == wanted }.sorted { score($0) > score($1) }.prefix(count)
        }
        return eleven
    }
}
