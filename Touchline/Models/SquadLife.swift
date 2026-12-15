//
//  SquadLife.swift
//  Touchline
//
//  Life inside the squad: the training week, older players looking after
//  younger ones, nicknames, and the rows and late nights that need a word
//  from the manager. Also the one weekly hook every newer feature hangs on.
//

import Foundation

/// What a weekday's training is spent on.
public enum TrainingDay: String, Codable, CaseIterable, Identifiable {
    case rest, fitness, matchPractice, skills
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .rest: return "Rest"
        case .fitness: return "Fitness work"
        case .matchPractice: return "Match practice"
        case .skills: return "Skills"
        }
    }

    public var detail: String {
        switch self {
        case .rest: return "Fitness +2, sharpness -1"
        case .fitness: return "Fitness +1"
        case .matchPractice: return "Sharpness +2, fitness -1"
        case .skills: return "Sharpness +0.5, fitness -0.5. Players of 26 and under may improve at the end of the month"
        }
    }

    var fitness: Double {
        switch self {
        case .rest: return 2
        case .fitness: return 1
        case .matchPractice: return -1
        case .skills: return -0.5
        }
    }

    var sharpness: Double {
        switch self {
        case .rest: return -1
        case .fitness: return 0
        case .matchPractice: return 2
        case .skills: return 0.5
        }
    }
}

public struct MentorPair: Codable, Hashable, Identifiable {
    public var mentorId: UUID
    public var pupilId: UUID
    public var id: UUID { pupilId }
}

extension GameState {

    // MARK: - The weekly hook

    /// Runs once for every week of the career (cup nights are skipped, as they
    /// are for wages). `days` is the gap to the next match day.
    func runCareerLifeWeek(days: Int) {
        guard gameMode == .manageClub else { return }
        advanceCourse()
        guard userClub != nil else { return }
        ageDecisions()
        advanceScouting()
        advanceRivalBids()
        advanceRumours()
        clearOldBuyBacks()
        ensureSquadNumbers()
        applyTrainingWeek()
        payTributeIncome()
        maybeAskForShirt()
        maybeCallMeeting()
        maybeStartFight()
        maybeCauseScandal()
        // The clubs stop for an international window.
        if days >= 9 {
            announceCallUps()
            maybeOfferCharityMatch()
        }
    }

    /// Runs when the calendar turns to a new month.
    func runCareerLifeMonth() {
        guard gameMode == .manageClub, userClub != nil else { return }
        giveMonthlyAwards()
        workWithMentors()
        rewardSkillDays()
        giveNickname()
        reportOnLoans()
        advanceYouthCup()
        offerTestimonial()
    }

    // MARK: - The training week

    /// What the chosen week does to fitness and sharpness.
    public var trainingWeekEffect: (fitness: Double, sharpness: Double) {
        var fitness = 0.0, sharpness = 0.0
        for day in extras.trainingWeek {
            fitness += day.fitness
            sharpness += day.sharpness
        }
        return (fitness, sharpness)
    }

    static let usualTrainingWeek: [TrainingDay] = [.rest, .fitness, .matchPractice, .skills, .rest]

    public func setTrainingDay(_ index: Int, to day: TrainingDay) {
        if extras.trainingWeek.count != 5 { extras.trainingWeek = Self.usualTrainingWeek }
        guard extras.trainingWeek.indices.contains(index) else { return }
        extras.trainingWeek[index] = day
    }

    private func applyTrainingWeek() {
        guard extras.trainingWeek.count == 5, let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let effect = trainingWeekEffect
        extras.skillDays += extras.trainingWeek.filter { $0 == .skills }.count
        for p in clubs[c].players.indices where clubs[c].players[p].injury == nil {
            let fitness = clubs[c].players[p].matchFitness
            // Training alone never runs anyone into the ground.
            clubs[c].players[p].matchFitness = min(100, max(min(fitness, 60), fitness + effect.fitness))
            clubs[c].players[p].sharpness = min(100, max(0, clubs[c].players[p].sharpness + effect.sharpness))
        }
    }

    /// Each skills day in the month is worth a 0.8% chance of a point.
    private func rewardSkillDays() {
        let days = extras.skillDays
        extras.skillDays = 0
        guard days > 0, let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        var names: [String] = []
        for p in clubs[c].players.indices {
            let player = clubs[c].players[p]
            guard player.age <= 26, player.injury == nil, player.potential > player.overall,
                  Double.random(in: 0..<1) < Double(days) * 0.008 else { continue }
            clubs[c].players[p].improve(by: 1)
            names.append(player.fullName)
        }
        guard !names.isEmpty else { return }
        addNews(headline: "Skills Sessions Pay Off",
                body: "\(days) skills day\(days == 1 ? "" : "s") on the training ground this month. Improved: \(names.joined(separator: ", ")).",
                category: .general, sender: "First-Team Coach")
    }

    // MARK: - Mentoring

    public static let mentorLimit = 3

    public var possibleMentors: [Player] {
        let busy = Set(extras.mentoring.map { $0.mentorId })
        return (userClub?.players ?? []).filter { $0.age >= 28 && !busy.contains($0.id) }
            .sorted { $0.attributes.leadership > $1.attributes.leadership }
    }

    public var possiblePupils: [Player] {
        let busy = Set(extras.mentoring.map { $0.pupilId })
        return (userClub?.players ?? []).filter { $0.age <= 21 && !$0.isOnLoan && !busy.contains($0.id) }
            .sorted { $0.potential > $1.potential }
    }

    /// What a youngster would pick up from him.
    public func mentorEffect(of mentor: Player) -> String {
        switch mentor.personality {
        case .hothead: return "passes on his temper as well as his experience"
        case .leader: return "teaches leadership"
        case .professional: return "teaches hard work and teamwork"
        case .bigGamePlayer: return "teaches calm in big matches"
        case .nervous: return "has little to teach"
        case .balanced: return mentor.attributes.leadership >= 65 ? "teaches good habits" : "has a little to teach"
        }
    }

    public func startMentoring(mentor: UUID, pupil: UUID) {
        guard extras.mentoring.count < Self.mentorLimit,
              !extras.mentoring.contains(where: { $0.mentorId == mentor || $0.pupilId == pupil }) else { return }
        extras.mentoring.append(MentorPair(mentorId: mentor, pupilId: pupil))
    }

    public func stopMentoring(pupil: UUID) { extras.mentoring.removeAll { $0.pupilId == pupil } }

    /// Once a month the youngster's character moves towards his mentor's, and
    /// a good mentor may bring on his game as well.
    private func workWithMentors() {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let ids = Set(clubs[c].players.map { $0.id })
        extras.mentoring.removeAll { !ids.contains($0.mentorId) || !ids.contains($0.pupilId) }
        func nearer(_ value: Int, _ target: Int) -> Int { target > value ? min(target, value + 2) : value }
        var lines: [String] = []
        for pair in extras.mentoring {
            guard let mentor = clubs[c].player(withId: pair.mentorId),
                  let p = clubs[c].players.firstIndex(where: { $0.id == pair.pupilId }) else { continue }
            var player = clubs[c].players[p]
            let before = player.personality
            let from = mentor.attributes
            player.attributes.leadership = nearer(player.attributes.leadership, from.leadership)
            player.attributes.workRate = nearer(player.attributes.workRate, from.workRate)
            player.attributes.teamwork = nearer(player.attributes.teamwork, from.teamwork)
            player.attributes.composure = nearer(player.attributes.composure, from.composure)
            if mentor.personality == .hothead {
                player.attributes.aggression = nearer(player.attributes.aggression, from.aggression)
            }
            let chance = from.leadership >= 75 ? 0.2 : 0.1
            if player.injury == nil, player.potential > player.overall, Double.random(in: 0..<1) < chance {
                player.improve(by: 1)
                lines.append("\(player.fullName) has improved to \(player.overall) with \(mentor.fullName)'s help.")
            }
            if player.personality != before {
                lines.append("\(player.fullName)'s character has changed: \(player.personality.rawValue). \(player.personality.effect)")
            }
            clubs[c].players[p] = player
        }
        let grown = extras.mentoring.filter { pair in (clubs[c].player(withId: pair.pupilId)?.age ?? 0) >= 23 }
        for pair in grown {
            extras.mentoring.removeAll { $0.pupilId == pair.pupilId }
            lines.append("\(clubs[c].player(withId: pair.pupilId)?.fullName ?? "A player") no longer needs a mentor.")
        }
        guard !lines.isEmpty else { return }
        addNews(headline: "Mentoring Report", body: lines.joined(separator: " "), category: .general, sender: "Assistant Manager")
    }

    // MARK: - Nicknames

    /// One a month at most, for a player whose form has earned it.
    private func giveNickname() {
        guard let c = clubs.firstIndex(where: { $0.isUserClub }) else { return }
        let due = clubs[c].players.filter { player in
            guard player.nickname == nil, !player.isOnLoan else { return false }
            let recent = player.form.suffix(5)
            let hot = recent.count == 5 && recent.reduce(0, +) / 5 >= 7.7
            return hot || player.seasonStats.goals >= 15 || (player.primaryPosition == .GK && player.seasonStats.cleanSheets >= 12)
        }
        guard let player = due.max(by: { $0.overall < $1.overall }),
              let p = clubs[c].players.firstIndex(where: { $0.id == player.id }) else { return }
        let names: [String]
        switch player.primaryPosition.category {
        case .goalkeeper: names = ["The Wall", "The Cat", "Safe Hands", "The Octopus", "Lockdown"]
        case .defender: names = ["The Rock", "The General", "Iron Man", "The Gatekeeper", "The Surgeon"]
        case .midfielder: names = ["The Maestro", "The Engine", "The Professor", "The Metronome", "The Magician"]
        case .forward: names = ["The Hunter", "Hotshot", "The Finisher", "Lightning", "The Fox", "Goal Machine"]
        }
        let taken = Set(clubs[c].players.compactMap { $0.nickname })
        guard let nickname = names.filter({ !taken.contains($0) }).randomElement() else { return }
        clubs[c].players[p].nickname = nickname
        clubs[c].players[p].boostMorale()
        addNews(headline: "Fans Call \(player.lastName) \"\(nickname)\"",
                body: "\(player.fullName)'s form has earned him a nickname in the stands: \"\(nickname)\". His morale is up.",
                category: .general, sender: "Supporters' Club")
    }

    // MARK: - Things that go wrong

    private func maybeCallMeeting() {
        let run = jobSecurity.gamesWithoutWin
        if run == 0 { extras.meetingHeld = false }
        guard run >= 4, !extras.meetingHeld, let club = userClub else { return }
        extras.meetingHeld = true
        let captain = strongCaptain(club)
        raise(CareerDecision(
            kind: .teamMeeting, title: "Team Meeting",
            body: "\(run) matches without a win. The squad is waiting for you in the dressing room.",
            options: [
                DecisionOption(title: "Stay calm and listen", detail: "Lifts the morale of unhappy players"),
                DecisionOption(title: "Demand better", detail: "Leaders and professionals respond; nervous and hot-headed players take it badly"),
                DecisionOption(title: "Let the captain speak",
                               detail: captain.map { "\($0.fullName) is a strong leader and should lift everyone" }
                                   ?? "You have no strong captain. Little will change")
            ], fallback: 0))
    }

    private func maybeStartFight() {
        guard let club = userClub, Double.random(in: 0..<1) < 0.015,
              !extras.decisions.contains(where: { $0.kind == .fight }) else { return }
        // A hothead or a furious player starts it.
        let starters = club.players.filter { !$0.isInjured && ($0.personality == .hothead || $0.morale == .furious) }
        guard let first = starters.randomElement(),
              let second = club.players.filter({ $0.id != first.id && !$0.isInjured && $0.personality != .professional }).randomElement()
        else { return }
        raise(CareerDecision(
            kind: .fight, title: "Training Ground Fight",
            body: "\(first.fullName) and \(second.fullName) had to be pulled apart this morning. Each says the other started it.",
            options: [
                DecisionOption(title: "Back \(first.lastName)", detail: "His morale goes up, \(second.lastName)'s goes down"),
                DecisionOption(title: "Back \(second.lastName)", detail: "His morale goes up, \(first.lastName)'s goes down"),
                DecisionOption(title: "Fine them both", detail: "A week's wages each. Both are upset unless a strong captain steps in")
            ], playerIds: [first.id, second.id], fallback: 2))
    }

    private func maybeCauseScandal() {
        guard let club = userClub, !extras.decisions.contains(where: { $0.kind == .scandal }) else { return }
        for player in club.players.shuffled() where !player.isInjured && player.age <= 29
            && player.personality != .professional && player.personality != .leader {
            // Those let off before are the likeliest.
            let chance: Double
            switch extras.trouble[player.id] {
            case 0: chance = 0
            case 1: chance = 0.006
            case 3: chance = 0.02
            default: chance = 0.0007
            }
            guard Double.random(in: 0..<1) < chance else { continue }
            raise(CareerDecision(
                kind: .scandal, title: "Late Night for \(player.fullName)",
                body: "The papers have photos of \(player.fullName) leaving a nightclub at four in the morning, two days before a match.",
                options: [
                    DecisionOption(title: "Fine him two weeks' wages",
                                   detail: "\(Player.formatCurrency(player.wage * 2)) to the club. He is upset, but will not do it again this season"),
                    DecisionOption(title: "Give him a warning", detail: "No cost. He may do it again"),
                    DecisionOption(title: "Let it go", detail: "He is grateful, but model professionals are not, and he will probably do it again")
                ], playerIds: [player.id], fallback: 1))
            return
        }
    }

    // MARK: - Charity match

    private func maybeOfferCharityMatch() {
        guard extras.charitySeason != season.year, Double.random(in: 0..<1) < 0.4, let club = userClub else { return }
        extras.charitySeason = season.year
        raise(CareerDecision(
            kind: .charityMatch, title: "Charity Match",
            body: "A children's hospital has asked \(club.name) to play a charity match during the international break.",
            options: [
                DecisionOption(title: "Play the first team", detail: "Your reputation and the board's confidence rise. The eleven lose 8 fitness and gain 8 sharpness"),
                DecisionOption(title: "Play the youngsters", detail: "Players of 21 and under gain 15 sharpness and better morale"),
                DecisionOption(title: "Say no this year", detail: "Everyone rests. Nothing else changes")
            ], fallback: 2))
    }

    func answerCharity(_ option: Int, _ c: Int) -> String {
        let gate = clubs[c].stadiumCapacity * 8
        switch option {
        case 0:
            let eleven = Set(clubs[c].tactics.startingXI)
            for p in clubs[c].players.indices where eleven.contains(clubs[c].players[p].id) && !clubs[c].players[p].isInjured {
                clubs[c].players[p].consumeFitness(amount: 8)
                clubs[c].players[p].sharpness = min(100, clubs[c].players[p].sharpness + 8)
            }
            manager.reputation = min(100, manager.reputation + 1)
            jobSecurity.boardConfidence = min(100, jobSecurity.boardConfidence + 3)
            return "A full house raised \(Player.formatCurrency(gate)) for the hospital. The board and the fans were proud of the club."
        case 1:
            var played = 0
            for p in clubs[c].players.indices where clubs[c].players[p].age <= 21 && !clubs[c].players[p].isInjured {
                clubs[c].players[p].sharpness = min(100, clubs[c].players[p].sharpness + 15)
                clubs[c].players[p].boostMorale()
                played += 1
            }
            return "\(played) youngster\(played == 1 ? "" : "s") enjoyed the game, and it raised \(Player.formatCurrency(gate / 2)) for the hospital."
        default:
            return "The club sent a donation, and the squad rested."
        }
    }
}
