//
//  Preseason.swift
//  Touchline
//
//  A pre-season like the real thing, sized to the club. Everyone plays a
//  friendly at a small local club. Big clubs go on a summer tour abroad
//  against other big names for large appearance fees, and host their own
//  home trophy match. Everyone else plays an invitational cup: four clubs,
//  two games each, a mini table, and prize money for the winners.
//

import Foundation

extension GameState {

    static let preseasonFriendly = "Pre-Season Friendly"
    static let preseasonTourPrefix = "Pre-Season Tour: "
    static let preseasonCupPrefix = "Pre-Season Cup: "
    static let preseasonTrophySuffix = " Trophy"

    /// Whether a competition name is a pre-season match of any kind.
    static func isPreseason(_ competition: String) -> Bool {
        competition == preseasonFriendly || competition.hasPrefix(preseasonTourPrefix)
            || competition.hasPrefix(preseasonCupPrefix) || competition.hasPrefix("Pre-Season Trophy: ")
    }

    /// Builds the summer programme for the manager's club.
    func schedulePreseason(year: Int) {
        guard gameMode == .manageClub, let user = userClub else { return }
        let others = clubs.filter { !$0.isUserClub }
        guard others.count >= 6 else { return }
        let country = user.leagueTier.country
        let big = user.reputation >= 78
        var used: Set<UUID> = [user.id]
        func date(_ day: Int) -> String { String(format: "%d-08-%02d", year, day) }
        func pick(_ pool: [Club]) -> Club? {
            guard let c = pool.first(where: { !used.contains($0.id) }) else { return nil }
            used.insert(c.id)
            return c
        }
        var lines: [String] = []

        // 1. A friendly at a small local club.
        let local = others.filter { $0.leagueTier.country == country && $0.reputation < user.reputation - 10 }
            .sorted { $0.reputation > $1.reputation }
        if let host = pick(local) ?? pick(others.sorted { $0.reputation < $1.reputation }) {
            season.fixtures.append(Fixture(homeClubId: host.id, awayClubId: user.id, matchWeek: 0,
                                           date: date(1), competition: Self.preseasonFriendly))
            lines.append("1 August: away at \(host.name), a friendly at their ground.")
        }

        if big {
            // 2. A summer tour abroad against other big names.
            let tour = ["USA Tour", "Asia Tour", "Australia Tour", "Middle East Tour"][abs(user.name.hashValueStable &+ year) % 4]
            let rivals = others.filter { $0.leagueTier.country != country && $0.reputation >= 72 }
                .sorted { abs($0.reputation - user.reputation) < abs($1.reputation - user.reputation) }
            for day in [3, 5] {
                guard let opponent = pick(rivals) else { break }
                season.fixtures.append(Fixture(homeClubId: user.id, awayClubId: opponent.id, matchWeek: 0,
                                               date: date(day), competition: Self.preseasonTourPrefix + tour))
                lines.append("\(day) August: \(opponent.name) on the \(tour).")
            }
            // 3. The club's own home trophy against a famous guest.
            if let guest = pick(rivals) {
                season.fixtures.append(Fixture(homeClubId: user.id, awayClubId: guest.id, matchWeek: 0,
                                               date: date(7), competition: "Pre-Season Trophy: \(user.name)\(Self.preseasonTrophySuffix)"))
                lines.append("7 August: the \(user.name) Trophy at home to \(guest.name).")
            }
        } else {
            // 2. An invitational cup: four clubs, two games each.
            let names = ["Summer Invitational", "Coastal Cup", "Alpine Cup", "Lakeside Trophy", "Capital Invitational"]
            let cupName = Self.preseasonCupPrefix + names[abs(user.name.hashValueStable &+ year) % names.count]
            let similar = others.sorted { abs($0.reputation - user.reputation) < abs($1.reputation - user.reputation) }
            if let a = pick(similar), let b = pick(similar), let c = pick(similar) {
                season.fixtures.append(Fixture(homeClubId: user.id, awayClubId: a.id, matchWeek: 0, date: date(4), competition: cupName))
                season.fixtures.append(Fixture(homeClubId: b.id, awayClubId: c.id, matchWeek: 0, date: date(4), competition: cupName))
                season.fixtures.append(Fixture(homeClubId: user.id, awayClubId: b.id, matchWeek: 0, date: date(6), competition: cupName))
                season.fixtures.append(Fixture(homeClubId: a.id, awayClubId: c.id, matchWeek: 0, date: date(6), competition: cupName))
                lines.append("4 and 6 August: the \(cupName.dropFirst(Self.preseasonCupPrefix.count)) with \(a.name), \(b.name) and \(c.name). The winners take the prize money.")
            }
        }

        addNews(headline: "Pre-Season Schedule Set",
                body: lines.joined(separator: " ") + " Appearance fees and prize money go straight into the club's accounts.",
                category: .general, sender: "First-Team Coach")
    }

    /// Money for a pre-season match the manager's club has just played.
    func payPreseasonMoney(_ fixture: Fixture) {
        guard Self.isPreseason(fixture.competition), let uid = userClubId,
              let idx = clubs.firstIndex(where: { $0.id == uid }), let result = fixture.result else { return }
        let rep = Double(clubs[idx].reputation)
        let scale = max(0.05, pow(rep / 80, 3))
        var fee: Int
        if fixture.competition.hasPrefix(Self.preseasonTourPrefix) {
            fee = Int(4_000_000 * scale)
        } else if fixture.competition.hasPrefix("Pre-Season Trophy: ") {
            fee = Int(2_500_000 * scale)
            if result.outcomeLetter(for: uid) == "W" {
                lines(news: "\(clubs[idx].name) Win Their Own Trophy",
                      body: "The \(fixture.competition.dropFirst("Pre-Season Trophy: ".count)) stays at home after a win in front of a full house.")
            }
        } else if fixture.competition.hasPrefix(Self.preseasonCupPrefix) {
            fee = Int(400_000 * scale)
        } else {
            fee = Int(60_000 * scale)
        }
        fee = max(fee, 10_000)
        clubs[idx].finances.balance += fee
        seasonLedger?.commercial += fee
        settlePreseasonCup(fixture.competition)
    }

    /// When every game of an invitational cup is played: the mini table,
    /// and prize money for the manager's club.
    func settlePreseasonCup(_ competition: String) {
        guard competition.hasPrefix(Self.preseasonCupPrefix), let uid = userClubId,
              let idx = clubs.firstIndex(where: { $0.id == uid }) else { return }
        let games = season.fixtures.filter { $0.competition == competition }
        guard !games.isEmpty, games.allSatisfy(\.isPlayed) else { return }
        let cupName = String(competition.dropFirst(Self.preseasonCupPrefix.count))
        // Settled once only.
        guard !news.contains(where: { $0.headline.hasPrefix(cupName) && $0.date.hasPrefix(String(season.currentDate.prefix(4))) }) else { return }
        // Mini table: points, then goal difference, then goals.
        var points: [UUID: (pts: Int, gd: Int, gf: Int)] = [:]
        for g in games {
            guard let r = g.result else { continue }
            let h = r.playedHomeGoals, a = r.playedAwayGoals
            var home = points[g.homeClubId] ?? (pts: 0, gd: 0, gf: 0)
            var away = points[g.awayClubId] ?? (pts: 0, gd: 0, gf: 0)
            home.gd += h - a; home.gf += h
            away.gd += a - h; away.gf += a
            if h > a { home.pts += 3 } else if a > h { away.pts += 3 } else { home.pts += 1; away.pts += 1 }
            points[g.homeClubId] = home
            points[g.awayClubId] = away
        }
        let table = points.sorted {
            if $0.value.pts != $1.value.pts { return $0.value.pts > $1.value.pts }
            if $0.value.gd != $1.value.gd { return $0.value.gd > $1.value.gd }
            return $0.value.gf > $1.value.gf
        }
        guard let place = table.firstIndex(where: { $0.key == uid }) else { return }
        let cup = String(competition.dropFirst(Self.preseasonCupPrefix.count))
        let scale = max(0.05, pow(Double(clubs[idx].reputation) / 80, 3))
        let prize = place == 0 ? Int(1_500_000 * scale) : place == 1 ? Int(600_000 * scale) : Int(250_000 * scale)
        clubs[idx].finances.balance += max(prize, 10_000)
        seasonLedger?.commercial += max(prize, 10_000)
        let standings = table.enumerated().map { "\($0.offset + 1). \(clubName(for: $0.element.key)) \($0.element.value.pts) pts" }
            .joined(separator: ", ")
        if place == 0 {
            lines(news: "\(cup) Winners!",
                  body: "\(clubs[idx].name) win the \(cup) and \(Player.formatCurrency(max(prize, 10_000))) in prize money. Final table: \(standings).")
        } else {
            lines(news: "\(cup): \(place + 1)\(place == 1 ? "nd" : place == 2 ? "rd" : "th") Place",
                  body: "\(clubs[idx].name) finish \(place + 1)\(place == 1 ? "nd" : place == 2 ? "rd" : "th") and take \(Player.formatCurrency(max(prize, 10_000))). Final table: \(standings).")
        }
    }

    /// Daily in August: settles any invitational whose last game was
    /// between the other clubs.
    func settlePendingPreseasonCups() {
        guard currentMonth == 8 else { return }
        let cups = Set(season.fixtures.lazy.filter { $0.matchWeek == 0 && $0.competition.hasPrefix(Self.preseasonCupPrefix) }.map(\.competition))
        for cup in cups { settlePreseasonCup(cup) }
    }

    private func lines(news headline: String, body: String) {
        addNews(headline: headline, body: body, category: .general, sender: NewsItem.newsDesk)
    }
}
