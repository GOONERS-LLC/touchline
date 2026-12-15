//
//  YouthLife.swift
//  Touchline
//
//  The academy and the players away from the first team: the Youth Cup,
//  international call-ups and caps, and monthly reports on players out on
//  loan.
//

import Foundation

/// A knockout for the academies of sixteen clubs in the manager's country.
public struct YouthCup: Codable, Hashable {
    public struct Tie: Codable, Hashable, Identifiable {
        public var id = UUID()
        public var homeId: UUID
        public var awayId: UUID
        public var homeGoals: Int
        public var awayGoals: Int
        public var winnerId: UUID
    }

    public struct Round: Codable, Hashable, Identifiable {
        public var name: String
        public var ties: [Tie]
        public var id: String { name }
    }

    public var season: String
    /// Clubs still in, in bracket order: 1st plays 2nd, 3rd plays 4th.
    public var alive: [UUID]
    public var rounds: [Round] = []
    public var winnerId: UUID?

    public var nextRound: String? {
        switch alive.count {
        case 16: return "Round of 16"
        case 8: return "Quarter-finals"
        case 4: return "Semi-finals"
        case 2: return "Final"
        default: return nil
        }
    }
}

extension GameState {

    // MARK: - Youth Cup

    /// The months a round is played in. The draw is made in October.
    static let youthCupMonths = [11, 1, 3, 4]

    /// How strong an academy side is: its eight best prospects.
    public func youthStrength(of club: Club) -> Double {
        let ratings = club.academyProspects.map { $0.overall }.sorted(by: >).prefix(8)
        guard !ratings.isEmpty else { return 35 + Double(club.youthAcademyLevel) * 2 }
        return Double(ratings.reduce(0, +)) / Double(ratings.count)
    }

    func advanceYouthCup() {
        let month = currentMonth
        guard let user = userClub else { return }
        if month == 10, extras.youthCup?.season != season.year {
            drawYouthCup(user)
        } else if let round = Self.youthCupMonths.firstIndex(of: month) {
            // One round a month however often this runs, and any missed
            // round is caught up.
            while let cup = extras.youthCup, cup.season == season.year, cup.winnerId == nil,
                  cup.nextRound != nil, cup.rounds.count <= round {
                playYouthRound()
            }
        }
    }

    private func drawYouthCup(_ user: Club) {
        let country = user.leagueTier.country
        let rivals = clubs.filter { !$0.isUserClub && $0.leagueTier.country == country }
            .sorted { ($0.youthAcademyLevel, $0.reputation) > ($1.youthAcademyLevel, $1.reputation) }
        let others = rivals.prefix(30).shuffled().prefix(15).map { $0.id }
        guard others.count == 15 else { return }
        let draw = ([user.id] + others).shuffled()
        extras.youthCup = YouthCup(season: season.year, alive: draw)
        let at = draw.firstIndex(of: user.id) ?? 0
        let opponent = draw[at % 2 == 0 ? at + 1 : at - 1]
        addNews(headline: "Youth Cup Draw",
                body: "Our academy plays \(clubName(for: opponent)) in the Round of 16 in November. The team is picked from the prospects in the academy, so anyone you promote cannot play.",
                category: .general, sender: "Head of Youth Development")
    }

    private func playYouthRound() {
        guard var cup = extras.youthCup, cup.winnerId == nil, let name = cup.nextRound else { return }
        var ties: [YouthCup.Tie] = []
        for i in stride(from: 0, to: cup.alive.count - 1, by: 2) {
            let home = cup.alive[i], away = cup.alive[i + 1]
            let a = club(withId: home).map { youthStrength(of: $0) } ?? 40
            let b = club(withId: away).map { youthStrength(of: $0) } ?? 40
            let score = Self.simulateNationalScore(home: a, away: b)
            let winner: UUID
            if score.0 != score.1 {
                winner = score.0 > score.1 ? home : away
            } else {
                winner = Double.random(in: 0..<1) < 0.5 + (a - b) / 60 ? home : away
            }
            ties.append(YouthCup.Tie(homeId: home, awayId: away, homeGoals: score.0, awayGoals: score.1, winnerId: winner))
        }
        cup.rounds.append(YouthCup.Round(name: name, ties: ties))
        cup.alive = ties.map { $0.winnerId }
        if cup.alive.count == 1 { cup.winnerId = cup.alive[0] }
        extras.youthCup = cup
        reportYouthRound(cup, name: name, ties: ties)
    }

    private func reportYouthRound(_ cup: YouthCup, name: String, ties: [YouthCup.Tie]) {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let mineId = clubs[c].id
        guard let tie = ties.first(where: { $0.homeId == mineId || $0.awayId == mineId }) else {
            if let winner = cup.winnerId {
                addNews(headline: "\(clubName(for: winner)) Win the Youth Cup",
                        body: "\(clubName(for: winner)) have the best young side in the country this season.",
                        category: .general, sender: "Head of Youth Development")
            }
            return
        }
        let atHome = tie.homeId == mineId
        let opponent = clubName(for: atHome ? tie.awayId : tie.homeId)
        let goals = atHome ? tie.homeGoals : tie.awayGoals
        let against = atHome ? tie.awayGoals : tie.homeGoals
        let won = tie.winnerId == mineId
        var body = "\(name): \(goals)-\(against) against \(opponent)"
        body += goals == against ? ", \(won ? "won" : "lost") on penalties." : "."
        // The best performer comes on a point for it.
        let growing = clubs[c].academyProspects.indices.filter {
            clubs[c].academyProspects[$0].overall < clubs[c].academyProspects[$0].potential
        }
        if won, let star = growing.randomElement() {
            clubs[c].academyProspects[star].improve(by: 1)
            body += " \(clubs[c].academyProspects[star].fullName) was our best player and has improved to \(clubs[c].academyProspects[star].overall)."
        }
        if cup.winnerId == mineId {
            extras.youthCupWins.append(season.year)
            for p in clubs[c].academyProspects.indices {
                clubs[c].academyProspects[p].potential = min(95, clubs[c].academyProspects[p].potential + 1)
            }
            manager.youthDevelopment = min(99, manager.youthDevelopment + 1)
            body += " We have won the Youth Cup! Every prospect's potential rises by 1, and so does your youth development."
            addNews(headline: "Youth Cup Winners!", body: body, category: .award, sender: "Head of Youth Development")
        } else {
            body += won ? " Next: the \((cup.nextRound ?? "next round").lowercased())." : " We are out."
            addNews(headline: won ? "Youth Cup: We Are Through" : "Youth Cup: Knocked Out", body: body,
                    category: .general, sender: "Head of Youth Development")
        }
    }

    // MARK: - Call-ups

    /// At each international break: who is away with his country, at senior
    /// and under-21 level. A squad is 23 strong.
    func announceCallUps() {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let places: [PositionCategory: Int] = [.goalkeeper: 3, .defender: 8, .midfielder: 7, .forward: 5]
        let mine = clubs[c].players.filter { !$0.isInjured && $0.rushedReturn == nil }
        let nations = Set(mine.map { $0.nationality })
        func key(_ p: Player) -> String { p.nationality + p.primaryPosition.category.rawValue }
        var senior: [String: [Int]] = [:]
        var under21: [String: [Int]] = [:]
        for club in clubs {
            for player in club.players where nations.contains(player.nationality) && !player.isInjured {
                senior[key(player), default: []].append(player.overall)
                if player.age <= 21 { under21[key(player), default: []].append(player.overall) }
            }
        }
        // A nation in the game has a squad of its own: be in it or stay home.
        var called = Set<UUID>(), inTheGame = Set<String>()
        for team in nationalTeams {
            inTheGame.insert(NationalTeam.normalisedNation(team.name))
            called.formUnion(team.players.map(\.id))
        }
        var away: [String] = []
        var young: [String] = []
        var first: [String] = []
        for player in mine {
            guard let p = clubs[c].players.firstIndex(where: { $0.id == player.id }) else { continue }
            let wanted = places[player.primaryPosition.category] ?? 5
            let better = (senior[key(player)] ?? []).filter { $0 > player.overall }.count
            let picked = inTheGame.contains(NationalTeam.normalisedNation(player.nationality)) ? called.contains(player.id) : better < wanted
            if picked {
                if (player.caps ?? 0) == 0 {
                    first.append(player.fullName)
                    clubs[c].players[p].boostMorale()
                }
                let games = better < (wanted + 1) / 2 ? 2 : 1
                clubs[c].players[p].caps = (player.caps ?? 0) + games
                clubs[c].players[p].consumeFitness(amount: Double(games) * 3)
                clubs[c].players[p].sharpness = min(100, player.sharpness + Double(games) * 3)
                away.append("\(player.fullName) (\(player.nationality))")
            } else if player.age <= 21, (under21[key(player)] ?? []).filter({ $0 > player.overall }).count < wanted {
                if (player.youthCaps ?? 0) == 0 { clubs[c].players[p].boostMorale() }
                clubs[c].players[p].youthCaps = (player.youthCaps ?? 0) + 2
                clubs[c].players[p].sharpness = min(100, player.sharpness + 5)
                young.append("\(player.fullName) (\(player.nationality))")
            }
        }
        guard !away.isEmpty || !young.isEmpty else { return }
        var lines: [String] = []
        if !away.isEmpty { lines.append("Called up: \(away.joined(separator: ", ")). They come back a little tired but sharper.") }
        if !young.isEmpty { lines.append("With the under-21s: \(young.joined(separator: ", ")).") }
        if !first.isEmpty { lines.append("First call-up with you: \(first.joined(separator: ", ")).") }
        let count = away.count + young.count
        addNews(headline: "\(count) Player\(count == 1 ? "" : "s") Away With Their Countries", body: lines.joined(separator: " "),
                category: .general, sender: "Club Secretary")
    }

    // MARK: - Loan reports

    func reportOnLoans() {
        guard let uid = userClubId else { return }
        var lines: [String] = []
        for club in clubs where !club.isUserClub {
            for player in club.players where player.loan?.parentClubId == uid {
                let stats = player.seasonStats
                let apps = max(0, stats.appearances - (player.loan?.appsAtStart ?? 0))
                let recent = player.form.suffix(4)
                var verdict = ""
                if player.isInjured {
                    verdict = " Injured at the moment."
                } else if apps == 0 {
                    verdict = " He has not played. Think about recalling him."
                } else if !recent.isEmpty {
                    let average = recent.reduce(0, +) / Double(recent.count)
                    verdict = average >= 7.2 ? " Playing very well." : average >= 6.6 ? " Doing a steady job." : " Finding it hard."
                }
                let output = player.primaryPosition == .GK ? "\(stats.cleanSheets) clean sheets" : "\(stats.goals) goals, \(stats.assists) assists"
                lines.append("\(player.fullName) at \(club.name): \(apps) games on loan, \(output) this season, rated \(player.overall).\(verdict)")
            }
        }
        guard !lines.isEmpty else { return }
        addNews(headline: "Loan Report", body: lines.joined(separator: "\n"), category: .general, sender: "Head of Loans")
    }
}
