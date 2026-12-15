//
//  UITestHarness.swift
//  Touchline
//
//  Test-only start states for the automated crash tests that run in CI.
//  Nothing here runs unless the app is launched with one of these arguments:
//
//    -uitest-matchday   a fresh manager career, already on match day
//    -uitest-owner      a fresh owner career, already on match day
//    -uitest-season     a manager career with half a season simulated
//    -uitest-soak       three whole seasons, checked and saved, behind the splash
//

import Foundation

enum UITestHarness {
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-uitest-") }
    }

    /// Three seasons of a manager career, including every summer and a Club
    /// World Cup, with England's national team alongside. Stops the app
    /// with a message if the world breaks a rule on the way. Nil unless asked
    /// for; it takes a minute or more, so it runs while the splash is up.
    static func makeSoakedWorld() -> GameState? {
        guard ProcessInfo.processInfo.arguments.contains("-uitest-soak") else { return nil }
        let state = GameState.makeFreshWorld()
        state.gameMode = .manageClub
        // A strong side, so the manager keeps his job.
        guard let club = state.clubs.filter({ $0.leagueTier == .eng1 }).max(by: { $0.reputation < $1.reputation }),
              state.takeOverExistingClub(clubId: club.id) != nil else { stop("SOAK: no club") }
        state.beginCareer(challenge: nil, ironman: false)
        for i in 0..<5 { state.setTrainingDay(i, to: TrainingDay.allCases[i % 4]) }
        checkFields(state)
        state.takeOverNationalTeam(id: state.nationalTeams.first { $0.name == "England" }?.id ?? "england")
        guard state.managedNationalTeam != nil else { stop("SOAK: no national team") }
        var summers = 0
        for _ in 0..<600 where summers < 3 && state.userClub != nil {
            for _ in 0..<12 where state.dueInternationalMatch != nil {
                guard let report = state.playInternationalMatch() else { break }
                NSLog("SOAK international %@ %@ %@", report.date, report.tournament, report.scoreLine)
            }
            if state.isEndOfSeason {
                checkChampions(state)
                state.startNewSeason()
                summers += 1
                checkCalendar(state)
                checkFields(state)
                NSLog("SOAK summer %d, squad %d, club %@", summers, state.userClub?.players.count ?? 0, state.userClub?.name ?? "none")
                check(state, "summer \(summers)")
                continue
            }
            state.continueToMatchDay()
            if let mentor = state.possibleMentors.first, let pupil = state.possiblePupils.first {
                state.startMentoring(mentor: mentor.id, pupil: pupil.id)
            }
            agreePreContract(state)
            // Every other card is answered; the rest settle themselves.
            if let card = state.openDecisions.first, Bool.random() { state.answer(card.id, option: Int.random(in: card.options.indices)) }
            guard state.selectTodaysUserFixture(), let fixture = state.activeMatchFixture else { continue }
            _ = state.simulateFixture(id: fixture.id)
            log(state, fixture.id)
            state.finishMatchweekAfterUserMatch()
            state.closeFinishedMatch()
            check(state, fixture.date)
            // The test is about the world, not about keeping the job.
            if state.userClub != nil { state.jobSecurity.boardConfidence = max(70, state.jobSecurity.boardConfidence) }
        }
        guard summers == 3 || state.userClub == nil else { stop("SOAK: stuck on \(state.season.currentDate)") }
        // The save must come back as it went in.
        do {
            let data = try JSONEncoder().encode(state)
            NSLog("SOAK save %d MB, %d clubs", data.count / 1_000_000, state.clubs.count)
            let loaded = try JSONDecoder().decode(GameState.self, from: data)
            guard loaded.clubs.count == state.clubs.count, loaded.extras.badges == state.extras.badges,
                  loaded.userClub?.players.map(\.clubGames) == state.userClub?.players.map(\.clubGames) else { stop("SOAK: the save changed") }
            loaded.loadCareer(from: try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(state)))
            check(loaded, "after loading")
        } catch { stop("SOAK: save failed, \(error)") }
        state.currentScreen = state.userClub == nil ? .jobOffers : .dashboard
        return state
    }

    /// One line per match in the system log, so a run can be judged.
    private static func log(_ state: GameState, _ id: UUID) {
        guard let fixture = state.season.fixtures.first(where: { $0.id == id }), let result = fixture.result,
              let uid = state.userClubId, let club = state.userClub else { return }
        let home = fixture.homeClubId == uid
        let other = state.club(withId: home ? fixture.awayClubId : fixture.homeClubId)
        let mine = home ? result.homeGoals : result.awayGoals, theirs = home ? result.awayGoals : result.homeGoals
        NSLog("SOAK %@ %@ %@ %d-%d us %.1f them %.1f board %d fit %.0f", fixture.date, fixture.competition, home ? "H" : "A", mine, theirs,
              club.startingXIAverageOverall, other?.startingXIAverageOverall ?? 0, Int(state.jobSecurity.boardConfidence),
              club.startingXIPlayers.map(\.matchFitness).reduce(0, +) / Double(max(1, club.startingXIPlayers.count)))
    }

    private static func agreePreContract(_ state: GameState) {
        guard state.currentMonth == 3, state.extras.preContracts.isEmpty else { return }
        for club in state.clubs where !club.isUserClub && club.leagueTier.country == .england {
            for player in club.players where state.canPreContract(player, at: club) {
                let reply = state.offerPreContract(playerId: player.id, wage: state.preContractDemand(for: player, at: club), years: 3)
                if reply.kind == .completed { return }
            }
        }
    }

    /// A new season opens on a Saturday, and Europe shares out home games.
    private static func checkCalendar(_ state: GameState) {
        let year = state.season.year.prefix(4)
        let opening = SeasonCalendar.openingDay(year: Int(year) ?? 0)
        guard let day = GameState.dayFormatter.date(from: opening), Calendar.current.component(.weekday, from: day) == 7,
              state.season.fixtures.contains(where: { $0.date == TournamentDates.add(opening, days: 7) }) else {
            stop("SOAK the season does not open on a Saturday: \(opening)")
        }
        for competition in state.europeanCompetitions {
            var home: [UUID: Int] = [:], games: [UUID: Int] = [:]
            for tie in competition.fixtures where tie.stage == "League Phase" {
                home[tie.homeClubId, default: 0] += 1
                games[tie.homeClubId, default: 0] += 1
                games[tie.awayClubId, default: 0] += 1
            }
            for (club, played) in games where abs(2 * home[club, default: 0] - played) > 1 {
                stop("SOAK \(competition.competition.displayName): \(home[club, default: 0]) home games of \(played)")
            }
        }
    }

    /// Every cup has its full field, from the right continent, and every
    /// nation can put out a side.
    private static func checkFields(_ state: GameState) {
        var entered = Set<UUID>()
        for cup in EuropeanCompetition.allCases {
            guard let entry = state.europeanCompetitions.first(where: { $0.competition == cup }) else { stop("SOAK no \(cup.displayName)") }
            let ids = entry.participantClubIds
            let spare = state.clubs.filter { $0.leagueTier.isTopFlight && cup.admits($0.leagueTier.country) }.count - ids.count
            NSLog("SOAK %@ %@: %d clubs, %d others on the continent", state.season.year, cup.displayName, ids.count, spare)
            guard ids.count == cup.leaguePhaseCount, Set(ids).count == ids.count, entered.isDisjoint(with: ids) else {
                stop("SOAK \(cup.displayName) has \(ids.count) clubs")
            }
            entered.formUnion(ids)
            for id in ids {
                guard let club = state.club(withId: id), cup.admits(club.leagueTier.country) else { stop("SOAK a stranger in \(cup.displayName)") }
            }
        }
        if state.isClubWorldCupSeason, !state.domesticCups.contains(where: { $0.kind == .clubWorldCup }) { stop("SOAK no Club World Cup") }
        for team in state.nationalTeams {
            let keepers = team.players.filter { $0.primaryPosition == .GK }.count
            if team.players.count < 18 || keepers < 2 { stop("SOAK \(team.name): \(team.players.count) players, \(keepers) goalkeepers") }
        }
        let best = state.nationalTeams.sorted { ($0.fifaRanking ?? 999) < ($1.fifaRanking ?? 999) }.prefix(12)
        NSLog("SOAK ranking %@", best.map { "\($0.name) \(Int($0.strength))" }.joined(separator: ", "))
        // Qualifying decides the World Cup.
        if let cup = state.internationalTournaments.first(where: { $0.kind == .worldCup && $0.stage != .complete }),
           let field = state.qualifiedField(for: .worldCup, seasonStarting: state.seasonStartYear) {
            guard Set(field.map(\.id)) == Set(cup.participantIds), field.count == 48 else { stop("SOAK qualifying was ignored") }
            NSLog("SOAK World Cup field: %@", field.map(\.name).joined(separator: ", "))
        } else if state.seasonStartYear == 2029 { stop("SOAK no World Cup from qualifying") }
    }

    /// Nothing is left without a winner when a season ends.
    private static func checkChampions(_ state: GameState) {
        for cup in state.europeanCompetitions {
            guard let champion = cup.championClubId else { stop("SOAK \(state.season.year): nobody won the \(cup.competition.displayName)") }
            NSLog("SOAK %@ %@: %@", state.season.year, cup.competition.displayName, state.club(withId: champion)?.name ?? "?")
        }
        for cup in state.domesticCups where cup.championClubId == nil { stop("SOAK \(state.season.year): nobody won the \(cup.name)") }
        if let cup = state.domesticCups.first(where: { $0.kind == .clubWorldCup }) {
            NSLog("SOAK %@ %@: %@", state.season.year, cup.name, cup.championClubId.flatMap { state.club(withId: $0)?.name } ?? "?")
        }
        let empty = state.leagues.filter { $0.clubIds.count < 8 }
        if let league = empty.first { stop("SOAK \(league.name) has \(league.clubIds.count) clubs") }
    }

    private static func stop(_ message: String) -> Never {
        NSLog("%@", message)
        fatalError(message)
    }

    private static func check(_ state: GameState, _ when: String) {
        guard let club = state.userClub else { return }
        if club.players.count < 11 { stop("SOAK \(when): \(club.players.count) players") }
        for id in [club.tactics.penaltyTaker, club.tactics.freeKickTaker, club.tactics.cornerTaker] {
            if let id, club.player(withId: id)?.primaryPosition == .GK { stop("SOAK \(when): a goalkeeper takes set pieces") }
        }
        let numbers = club.players.compactMap(\.squadNumber)
        if Set(numbers).count != numbers.count { print("SOAK \(when): shared shirt numbers") }
        if club.players.contains(where: { ($0.clubGames?.values.max() ?? 0) > 200 }) { stop("SOAK \(when): too many club games") }
        if state.clubs.contains(where: { c in c.players.contains { $0.overall > 99 || $0.overall < 1 } }) {
            stop("SOAK \(when): a rating out of range")
        }
    }

    /// Builds the requested start state, or nil for a normal launch.
    static func makeState() -> GameState? {
        let args = ProcessInfo.processInfo.arguments
        let owner = args.contains("-uitest-owner")
        guard args.contains("-uitest-matchday") || owner || args.contains("-uitest-season") else { return nil }

        let state = GameState.makeFreshWorld()
        state.gameMode = owner ? .createClub : .manageClub
        if owner {
            // Exactly what the owner's club-creation screen does.
            guard let replaced = state.clubs.first(where: { $0.leagueTier == .eng4 }) else { return state }
            state.owner = OwnerProfile(name: "Test Owner", vision: ClubVision.allCases.first!)
            guard state.createCustomClub(name: "Harbour Town", shortName: "HBT", stadium: "Quayside Park",
                                         stadiumCapacity: 5000, city: "Harbour", primaryColor: "#2F5BEA",
                                         secondaryColor: "#FFB020", replaceClubId: replaced.id) != nil else { return state }
        } else {
            // A mid-table Premier League side: a full squad and a busy fixture list.
            let candidates = state.clubs.filter { $0.leagueTier == .eng1 }.sorted { $0.reputation < $1.reputation }
            guard let club = candidates.dropFirst(candidates.count / 2).first ?? state.clubs.first,
                  state.takeOverExistingClub(clubId: club.id) != nil else { return state }
        }

        // Fast playback; stop at half-time so the break is exercised too.
        state.matchSettings.speed = .veryFast
        state.matchSettings.stopAtHalfTime = true
        state.matchSettings.animateCalendar = false
        // An injury stop would put "Resume" where the test expects the break.
        state.matchSettings.stopForInjuries = false

        if args.contains("-uitest-season") {
            // Play nineteen rounds through the same code the buttons use.
            for _ in 0..<19 {
                state.continueToMatchDay()
                guard state.selectTodaysUserFixture(), let fixture = state.activeMatchFixture else { break }
                _ = state.simulateFixture(id: fixture.id)
                log(state, fixture.id)
                state.finishMatchweekAfterUserMatch()
                // A sacked manager has no match to play, which is not what
                // this start state is for.
                if state.userClub != nil { state.jobSecurity.boardConfidence = max(70, state.jobSecurity.boardConfidence) }
                state.closeFinishedMatch()
            }
        }

        // Stop on the next match day so the dashboard offers "Play vs".
        var guardCount = 0
        while state.todaysUserFixture == nil && !state.isEndOfSeason && guardCount < 5 {
            state.continueToMatchDay()
            guardCount += 1
        }
        state.currentScreen = .dashboard
        return state
    }
}
