//
//  ManagerCareer.swift
//  Touchline
//
//  The manager's own story: records against every club and manager, monthly
//  awards, coaching badges, challenge careers and Ironman mode.
//

import Foundation

public struct HeadToHead: Codable, Hashable {
    public var won = 0
    public var drawn = 0
    public var lost = 0
    public var scored = 0
    public var conceded = 0
    public var played: Int { won + drawn + lost }
    public var summary: String { "\(won) won, \(drawn) drawn, \(lost) lost" }

    mutating func add(_ goals: Int, _ against: Int) {
        scored += goals
        conceded += against
        if goals > against { won += 1 } else if goals < against { lost += 1 } else { drawn += 1 }
    }
}

public struct MonthlyAward: Codable, Hashable, Identifiable {
    public var id = UUID()
    /// "2028-10"
    public var month: String
    public var league: String
    public var managerName: String
    public var managerClub: String
    public var playerName: String
    public var playerClub: String
    public var yoursManager: Bool
    public var yoursPlayer: Bool
}

public struct CoachingCourse: Codable, Hashable {
    public var attribute: CoachingAttribute
    public var weeksLeft: Int
}

/// The four badges, in the order they are earned.
public enum CoachingBadge: Int, CaseIterable, Identifiable {
    case c, b, a, pro
    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .c: return "C Licence"
        case .b: return "B Licence"
        case .a: return "A Licence"
        case .pro: return "Pro Licence"
        }
    }

    public var weeks: Int {
        switch self {
        case .c: return 6
        case .b: return 10
        case .a: return 16
        case .pro: return 24
        }
    }

    /// Points added to the attribute chosen for the course.
    public var gain: Int { rawValue + 2 }

    /// Paid by the club; dearer at a bigger one.
    public func cost(level: Int) -> Int {
        let base: Int
        switch self {
        case .c: base = 5_000
        case .b: base = 15_000
        case .a: base = 40_000
        case .pro: base = 90_000
        }
        return base * (level <= 1 ? 4 : level == 2 ? 2 : 1)
    }
}

public enum CareerChallenge: String, Codable, CaseIterable, Identifiable {
    case greatEscape, homeGrown
    public var id: String { rawValue }
    public var title: String { self == .greatEscape ? "The Great Escape" : "Home-Grown" }
    public var rules: String {
        switch self {
        case .greatEscape: return "Your club starts the season bottom on minus 12 points. Stay up."
        case .homeGrown: return "No signings and no loans in: new players may only come from your academy. Win your league or go up."
        }
    }
}

public struct ChallengeState: Codable, Hashable {
    public enum Result: String, Codable { case running, won, lost }
    public var challenge: CareerChallenge
    public var clubId: UUID
    public var result: Result = .running
    public var note = ""
}

extension GameState {

    // MARK: - Head to head

    /// After each competitive match. Touches only clubs and extras: the season
    /// is being written while this runs.
    func recordHeadToHead(opponent: Club, goals: Int, against: Int) {
        guard gameMode == .manageClub else { return }
        extras.againstClubs[opponent.id.uuidString, default: HeadToHead()].add(goals, against)
        let name = opponent.manager
        guard !name.isEmpty, name != "Caretaker Manager" else { return }
        extras.againstManagers[name, default: HeadToHead()].add(goals, against)
    }

    public func record(against club: Club) -> HeadToHead? { extras.againstClubs[club.id.uuidString] }
    public func record(againstManager name: String) -> HeadToHead? { extras.againstManagers[name] }

    // MARK: - Monthly awards

    /// For the month just finished, in the manager's own league.
    func giveMonthlyAwards() {
        guard let league = currentLeague, let user = userClub else { return }
        let parts = season.currentDate.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return }
        let month = parts[1] == 1 ? String(format: "%04d-12", parts[0] - 1) : String(format: "%04d-%02d", parts[0], parts[1] - 1)
        guard !extras.monthlyAwards.contains(where: { $0.month == month }) else { return }

        var table: [UUID: LeagueStanding] = [:]
        for fixture in season.fixtures where fixture.isPlayed && fixture.competition == league.name && fixture.date.hasPrefix(month) {
            guard let result = fixture.result else { continue }
            let sides = [(fixture.homeClubId, result.homeGoals, result.awayGoals), (fixture.awayClubId, result.awayGoals, result.homeGoals)]
            for (id, scored, conceded) in sides {
                var row = table[id] ?? LeagueStanding(clubId: id)
                row.played += 1
                row.points += scored > conceded ? 3 : scored == conceded ? 1 : 0
                row.goalDifference += scored - conceded
                table[id] = row
            }
        }
        let contenders = clubs.filter { (table[$0.id]?.played ?? 0) >= 2 }
        guard contenders.count >= 4 else { return }

        // Points first, then goals, with a little extra for a small club.
        let level = Double(contenders.reduce(0) { $0 + $1.reputation }) / Double(contenders.count)
        func managerScore(_ club: Club) -> Double {
            guard let row = table[club.id] else { return 0 }
            let games = Double(row.played)
            return Double(row.points) / games + Double(row.goalDifference) / games * 0.15
                + (level - Double(club.reputation)) * 0.008 + games * 0.03
        }
        guard let best = contenders.max(by: { managerScore($0) < managerScore($1) }) else { return }

        // The best average rating over the month, with a nod to the winners.
        var found: (player: Player, club: Club, score: Double)?
        for club in contenders {
            guard let row = table[club.id] else { continue }
            let games = min(5, row.played)
            let bonus = Double(row.points) / Double(row.played) * 0.1
            for player in club.players where !player.isInjured && player.form.count >= games {
                let recent = player.form.suffix(games)
                let score = recent.reduce(0, +) / Double(games) + bonus
                if score > (found?.score ?? 0) { found = (player, club, score) }
            }
        }
        guard let star = found else { return }

        let mine = best.id == user.id
        let minePlayer = star.club.id == user.id
        extras.monthlyAwards.insert(MonthlyAward(
            month: month, league: league.name, managerName: best.manager, managerClub: best.name,
            playerName: star.player.fullName, playerClub: star.club.name, yoursManager: mine, yoursPlayer: minePlayer), at: 0)
        if extras.monthlyAwards.count > 40 { extras.monthlyAwards.removeLast() }
        if mine {
            manager.reputation = min(100, manager.reputation + 1)
            jobSecurity.boardConfidence = min(100, jobSecurity.boardConfidence + 3)
        }
        if minePlayer, let c = clubs.firstIndex(where: { $0.isUserClub }) { cheer(star.player.id, c) }

        let headline = mine ? "You Are Manager of the Month!"
            : minePlayer ? "\(star.player.fullName) Is Player of the Month!"
            : "\(league.name) Awards for \(Self.monthName(month))"
        var body = "Manager of the Month for \(Self.monthName(month)): \(best.manager) (\(best.name)), \(table[best.id]?.points ?? 0) points from \(table[best.id]?.played ?? 0) games."
        body += " Player of the Month: \(star.player.fullName) (\(star.club.name))."
        if mine { body += " Your reputation goes up." }
        if minePlayer { body += " \(star.player.lastName)'s morale goes up." }
        addNews(headline: headline, body: body, category: .award, sender: league.name)
    }

    /// "2028-10" as "October".
    public static func monthName(_ month: String) -> String {
        let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        guard let n = Int(month.suffix(2)), (1...12).contains(n) else { return month }
        return names[n - 1]
    }

    // MARK: - Coaching badges

    public var nextBadge: CoachingBadge? { CoachingBadge(rawValue: extras.badges) }
    public var nextBadgeCost: Int { nextBadge?.cost(level: userClub?.leagueTier.level ?? 4) ?? 0 }

    /// Returns a problem, or nil once the course has begun.
    public func startCourse(_ attribute: CoachingAttribute) -> String? {
        guard let badge = nextBadge else { return "You have every badge." }
        guard extras.course == nil else { return "You are already on a course." }
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return "You need a club to pay for the course." }
        guard clubs[c].finances.balance >= nextBadgeCost else { return "The club cannot afford the course." }
        clubs[c].finances.balance -= nextBadgeCost
        extras.course = CoachingCourse(attribute: attribute, weeksLeft: badge.weeks)
        return nil
    }

    func advanceCourse() {
        guard var course = extras.course, let badge = nextBadge else { return }
        course.weeksLeft -= 1
        guard course.weeksLeft <= 0 else {
            extras.course = course
            return
        }
        extras.course = nil
        extras.badges += 1
        switch course.attribute {
        case .tactical: manager.tactical = min(99, manager.tactical + badge.gain)
        case .attacking: manager.attacking = min(99, manager.attacking + badge.gain)
        case .defending: manager.defending = min(99, manager.defending + badge.gain)
        case .youthDevelopment: manager.youthDevelopment = min(99, manager.youthDevelopment + badge.gain)
        }
        manager.reputation = min(100, manager.reputation + 1)
        addNews(headline: "You Have Your \(badge.title)",
                body: "The course is done. Your \(course.attribute.displayName.lowercased()) rises by \(badge.gain), and your reputation by 1.",
                category: .award, sender: "Coaching Association")
    }

    // MARK: - Challenges

    /// Set when the career begins, at the club just taken over.
    public func beginCareer(challenge: CareerChallenge?, ironman: Bool) {
        extras = CareerExtras()
        extras.clubGamesSeeded = true
        extras.ironman = ironman
        ensureSquadNumbers()
        guard let challenge, let uid = userClubId else { return }
        extras.challenge = ChallengeState(challenge: challenge, clubId: uid)
        if challenge == .greatEscape { pointsDeductions[uid] = 12 }
        addNews(headline: "Challenge: \(challenge.title)", body: challenge.rules, category: .board, sender: "The Board")
    }

    var runningChallenge: CareerChallenge? {
        guard let state = extras.challenge, state.result == .running, state.clubId == userClubId else { return nil }
        return state.challenge
    }

    /// Why the manager may not bring anyone in, or nil.
    var signingBan: String? {
        runningChallenge == .homeGrown ? "Home-Grown challenge: new players may only come from your academy." : nil
    }

    /// At the end of the season, once promotion and relegation are settled.
    func judgeChallenge(position: Int?, promoted: Bool, relegated: Bool) {
        guard let challenge = runningChallenge else { return }
        switch challenge {
        case .greatEscape:
            finishChallenge(won: !relegated, relegated ? "Your club went down." : "You kept your club up from minus 12 points.")
        case .homeGrown where position == 1:
            finishChallenge(won: true, "Champions without a single signing.")
        case .homeGrown where promoted:
            finishChallenge(won: true, "Promoted without a single signing.")
        case .homeGrown:
            break
        }
    }

    /// The manager leaves, by choice or not: the challenge ends, and nothing
    /// that belonged to the old job follows him to the next one.
    func leaveClubBehind() {
        if extras.challenge?.result == .running { finishChallenge(won: false, "You left the club.") }
        extras.decisions = []
        extras.rumours = []
        extras.rivalBids = []
        extras.scoutTrips = []
        extras.mentoring = []
        extras.buyBackWanted = []
        extras.youthCup = nil
        extras.marking = nil
        extras.mindGame = nil
        extras.meetingHeld = false
        extras.skillDays = 0
    }

    private func finishChallenge(won: Bool, _ note: String) {
        guard let title = extras.challenge?.challenge.title else { return }
        extras.challenge?.result = won ? .won : .lost
        extras.challenge?.note = note
        if won { manager.reputation = min(100, manager.reputation + 5) }
        addNews(headline: won ? "Challenge Complete: \(title)" : "Challenge Failed: \(title)",
                body: note + (won ? " Your reputation rises by 5." : " The career goes on."),
                category: .award, sender: "The Board")
    }

    // MARK: - Ironman

    /// Marks a live match as begun, so closing the app cannot undo it.
    func noteKickOff(_ fixtureId: UUID) {
        guard extras.ironman else { return }
        extras.matchUnderway = fixtureId
        try? SaveManager.shared.autoSave(gameState: self, urgent: true)
    }

    /// On loading: a match that was left part way is played by the assistant,
    /// from the start, with the same eleven.
    public func settleAbandonedMatch() {
        guard let id = extras.matchUnderway else { return }
        extras.matchUnderway = nil
        guard extras.ironman, let fixture = season.fixtures.first(where: { $0.id == id }), !fixture.isPlayed else { return }
        simulateFixture(id: id)
        activeMatchFixtureId = nil
        addNews(headline: "You Left Before Full Time",
                body: "Ironman: a match that has kicked off counts. Your assistant took charge, and the result stands.",
                category: .result, sender: "Assistant Manager")
    }
}
