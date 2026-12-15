//
//  InternationalLife.swift
//  Touchline
//
//  What makes international football more than a fixture list: squads are
//  called up from the players in the game's clubs, qualifying decides who
//  goes to the World Cup and the EURO, every result moves the world ranking,
//  and a federation judges its coach by how the nation does.
//

import Foundation

// MARK: - Call-ups

extension GameState {

    static let nationalSquadSize = 26
    private static let squadPlaces: [(PositionCategory, Int)] = [(.goalkeeper, 3), (.defender, 9), (.midfielder, 8), (.forward, 6)]

    /// Months that start with a call-up: before each international window,
    /// the January tournaments and the summer ones.
    static let callUpMonths: Set<Int> = [1, 3, 6, 9, 10, 11]

    /// Every nation's players at clubs in the game, by normalised nation.
    private func clubPlayersByNation() -> [String: [Player]] {
        var keys: [String: String] = [:]
        var pool: [String: [Player]] = [:]
        let wanted = Set(nationalTeams.map { NationalTeam.normalisedNation($0.name) })
        for player in everyClubPlayer() {
            let key: String
            if let known = keys[player.nationality] { key = known } else {
                key = NationalTeam.normalisedNation(player.nationality)
                keys[player.nationality] = key
            }
            if wanted.contains(key) { pool[key, default: []].append(player) }
        }
        return pool
    }

    /// Everyone at a club, and the free agents.
    private func everyClubPlayer() -> [Player] {
        var everyone = freeAgents
        for club in clubs { everyone.append(contentsOf: club.players) }
        return everyone
    }

    private func playerIdsAtClubs() -> Set<UUID> {
        var ids = Set(freeAgents.map(\.id))
        for club in clubs { for player in club.players { ids.insert(player.id) } }
        return ids
    }

    private func nameKey(_ player: Player) -> String {
        player.fullName.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }

    /// Picks every national squad afresh from the players at clubs, plus the
    /// nation's own players at clubs outside the game. The user's squad keeps
    /// his choices: only injured, retired and unknown players leave it.
    func callUpNationalSquads() {
        guard Self.internationalFootballEnabled, !nationalTeams.isEmpty else { return }
        let pool = clubPlayersByNation()
        for t in nationalTeams.indices {
            let team = nationalTeams[t]
            if let known = Confederation.of(nation: team.name) { nationalTeams[t].confederation = known }
            let atClubs = pool[NationalTeam.normalisedNation(team.name)] ?? []
            let names = Set(atClubs.map { nameKey($0) })
            let clubIds = Set(atClubs.map(\.id))
            // Not at a club in the game: the same people as before. Someone
            // who was and no longer is has retired.
            let elsewhere = team.players.filter {
                !names.contains(nameKey($0)) && !clubIds.contains($0.id) && !extras.calledUpFromClubs.contains($0.id)
            }
            let candidates = (atClubs + elsewhere).filter { !$0.isInjured }
            var squad: [Player] = []
            if gameMode == .manageClub, team.id == managedNationalTeamId, extras.nationalSquadChosen {
                let chosen = Set(team.players.map(\.id))
                squad = candidates.filter { chosen.contains($0.id) }
            }
            for (category, places) in Self.squadPlaces {
                let have = Set(squad.map(\.id))
                let missing = places - squad.filter { $0.primaryPosition.category == category }.count
                guard missing > 0, squad.count < Self.nationalSquadSize else { continue }
                squad += candidates
                    .filter { $0.primaryPosition.category == category && !have.contains($0.id) }
                    .sorted { $0.overall > $1.overall }
                    .prefix(min(missing, Self.nationalSquadSize - squad.count))
            }
            // A small nation short of a position fills up with whoever is left.
            if squad.count < Self.nationalSquadSize {
                let have = Set(squad.map(\.id))
                squad += candidates.filter { !have.contains($0.id) }
                    .sorted { $0.overall > $1.overall }
                    .prefix(Self.nationalSquadSize - squad.count)
            }
            extras.calledUpFromClubs.formUnion(squad.lazy.filter { clubIds.contains($0.id) }.map(\.id))
            squad = topUp(squad, for: team)
            // Where a player spent the week does not matter here.
            for p in squad.indices { squad[p].suspendedMatches = 0; squad[p].matchFitness = max(90, squad[p].matchFitness) }
            nationalTeams[t].players = squad
        }
        // Forget players who have left the game altogether.
        var living = playerIdsAtClubs()
        for team in nationalTeams { living.formUnion(team.players.map(\.id)) }
        extras.calledUpFromClubs.formIntersection(living)
    }

    /// New players for a nation with too few: names made from its own, a
    /// little below the rest of the squad. Eighteen with two goalkeepers is
    /// the least a side can play a tournament with.
    private func topUp(_ squad: [Player], for team: NationalTeam) -> [Player] {
        var squad = squad
        let source = squad.isEmpty ? team.players : squad
        guard !source.isEmpty else { return team.players }
        let level = source.reduce(0) { $0 + $1.overall } / source.count
        func newcomer(_ position: Position) -> Player {
            DataLoader.buildPlayer(from: RawPlayerData(
                firstName: source.randomElement()?.firstName ?? "", lastName: source.randomElement()?.lastName ?? "",
                nationality: source[0].nationality, age: Int.random(in: 19...24), positions: [position.rawValue],
                overall: max(40, level - Int.random(in: 2...6)), potential: max(45, level + Int.random(in: 0...5)),
                preferredFoot: nil), tier: .eng1)
        }
        while squad.filter({ $0.primaryPosition == .GK }).count < 2 { squad.append(newcomer(.GK)) }
        let spine: [Position] = [.CB, .CM, .ST, .LB, .RB, .CDM, .LW, .RW, .CAM]
        var next = 0
        while squad.count < 18 { squad.append(newcomer(spine[next % spine.count])); next += 1 }
        return squad
    }

    /// Each summer, players at clubs outside the game grow a year older:
    /// they improve, decline and retire like everyone else.
    func ageNationalPlayersAbroad() {
        let atClubs = playerIdsAtClubs()
        for t in nationalTeams.indices {
            for p in nationalTeams[t].players.indices where !atClubs.contains(nationalTeams[t].players[p].id) {
                nationalTeams[t].players[p].age += 1
                nationalTeams[t].players[p].applySeasonalDevelopment(appearances: 28)
            }
            nationalTeams[t].players.removeAll { player in
                !atClubs.contains(player.id) && (player.age >= 39 || (player.age >= 35 && Double.random(in: 0..<1) < 0.45))
            }
        }
    }

    /// Everyone the user could call up for his nation, best first.
    public var nationalCandidates: [Player] {
        guard let team = managedNationalTeam else { return [] }
        let key = NationalTeam.normalisedNation(team.name)
        var nations: [String: Bool] = [:]
        var found: [Player] = []
        for player in everyClubPlayer() {
            let same: Bool
            if let known = nations[player.nationality] { same = known } else {
                same = NationalTeam.normalisedNation(player.nationality) == key
                nations[player.nationality] = same
            }
            if same { found.append(player) }
        }
        let ids = Set(found.map(\.id))
        let names = Set(found.map { nameKey($0) })
        found += team.players.filter { !ids.contains($0.id) && !names.contains(nameKey($0)) }
        return found.sorted { $0.overall > $1.overall }
    }

    /// Saves the user's own call-up.
    public func chooseNationalSquad(_ players: [Player]) {
        guard let id = managedNationalTeamId, let t = nationalTeams.firstIndex(where: { $0.id == id }) else { return }
        let atClubs = playerIdsAtClubs()
        extras.calledUpFromClubs.formUnion(players.map(\.id).filter { atClubs.contains($0) })
        extras.nationalSquadChosen = true
        nationalTeams[t].players = players
    }

    /// A cap for everyone who started for the user's nation. (Players of his
    /// own club get theirs at each international break, with everyone else.)
    func giveCaps(to starters: [UUID]) {
        let starters = Set(starters)
        for c in clubs.indices where !clubs[c].isUserClub {
            for p in clubs[c].players.indices where starters.contains(clubs[c].players[p].id) {
                clubs[c].players[p].caps = (clubs[c].players[p].caps ?? 0) + 1
            }
        }
        for t in nationalTeams.indices {
            for p in nationalTeams[t].players.indices where starters.contains(nationalTeams[t].players[p].id) {
                nationalTeams[t].players[p].caps = (nationalTeams[t].players[p].caps ?? 0) + 1
            }
        }
    }
}

// MARK: - Qualifying

extension GameState {

    /// The nations that earned a place in a finals tournament: group winners
    /// first, then runners-up, then the best of the rest, until it is full.
    /// Nil when no qualifying was played for it (the first World Cup of an
    /// old save), which leaves the field to the world ranking.
    func qualifiedField(for kind: InternationalTournament.Kind, seasonStarting startYear: Int) -> [NationalTeam]? {
        guard let order = qualifyingOrder(for: kind, seasonStarting: startYear), order.count >= kind.teamCount else { return nil }
        return order.prefix(kind.teamCount).compactMap { nationalTeam(withId: $0) }
    }

    private func qualifyingOrder(for kind: InternationalTournament.Kind, seasonStarting startYear: Int) -> [String]? {
        guard let qualifying = InternationalTournament.Kind.allCases.first(where: { $0.qualifiesFor == kind }),
              let played = internationalTournaments.last(where: { $0.kind == qualifying && $0.edition == startYear - 1 }),
              played.fixtures.contains(where: { $0.isPlayed }) else { return nil }
        var ranked: [(place: Int, row: InternationalTournament.GroupRow)] = []
        for group in played.groupNames {
            for (place, row) in played.table(forGroup: group).enumerated() { ranked.append((place, row)) }
        }
        // Groups have three or four nations, so points count per match.
        func average(_ row: InternationalTournament.GroupRow) -> Double { Double(row.points) / Double(max(1, row.played)) }
        return ranked.sorted { a, b in
            if a.place != b.place { return a.place < b.place }
            if average(a.row) != average(b.row) { return average(a.row) > average(b.row) }
            if a.row.goalDifference != b.row.goalDifference { return a.row.goalDifference > b.row.goalDifference }
            return a.row.teamId < b.row.teamId
        }.map(\.row.teamId)
    }

    /// Says who made it, and tells the user how his nation did.
    func announceQualification(for kind: InternationalTournament.Kind, edition: Int, field: [NationalTeam]) {
        let best = nationalTeams.filter { kind.confederation == nil || $0.confederation == kind.confederation }
            .sorted { ($0.fifaRanking ?? 999) < ($1.fifaRanking ?? 999) }.prefix(16)
        let ids = Set(field.map(\.id))
        let missing = best.filter { !ids.contains($0.id) }.map(\.name)
        addNews(headline: "\(field.count) Nations Qualify for the \(kind.displayName) \(edition)",
                body: missing.isEmpty ? "All the favourites came through qualifying."
                    : "The biggest names to miss out: \(missing.joined(separator: ", ")).",
                category: .general, sender: NewsItem.newsDesk)
        guard gameMode == .manageClub, let mine = managedNationalTeam,
              kind.confederation == nil || mine.confederation == kind.confederation else { return }
        let expected = (best.firstIndex { $0.id == mine.id } ?? 99) < kind.teamCount / 2
        if ids.contains(mine.id) {
            judgeNationalCoach(change: expected ? 8 : 25, reason: "\(mine.name) qualified for the \(kind.displayName).")
        } else {
            judgeNationalCoach(change: expected ? -45 : -15, reason: "\(mine.name) missed out on the \(kind.displayName).")
        }
    }
}

// MARK: - The federation's verdict

extension GameState {

    /// How far a nation of this ranking is expected to go, as rounds won.
    private func expectedRounds(of team: NationalTeam, in tournament: InternationalTournament.State) -> Int {
        let ranks = tournament.participantIds.compactMap { nationalTeam(withId: $0) }
            .sorted { $0.strength > $1.strength }
        let place = (ranks.firstIndex { $0.id == team.id } ?? ranks.count) + 1
        switch place {
        case ...2: return 4      // the semi-finals
        case ...4: return 3
        case ...8: return 2
        case ...16: return 1
        default: return 0
        }
    }

    private static func rounds(_ stage: String) -> Int {
        switch stage {
        case "Winners": return 6
        case "Runners-up", "Final": return 5
        case "Third Place", "Semi-Final": return 4
        case "Quarter-Final": return 3
        case "Round of 16": return 2
        case "Round of 32": return 1
        default: return 0
        }
    }

    /// Called when a finals tournament the user's nation played in is over.
    func judgeFinals(_ tournament: InternationalTournament.State) {
        guard gameMode == .manageClub, tournament.kind.isFinals, let team = managedNationalTeam,
              tournament.participantIds.contains(team.id) else { return }
        let stage = tournament.furthestStage(of: team.id)
        let difference = Self.rounds(stage) - expectedRounds(of: team, in: tournament)
        let outcome = stage == "Winners" ? "\(team.name) won the \(tournament.title)."
            : "\(team.name) reached this stage of the \(tournament.title): \(stage.lowercased())."
        judgeNationalCoach(change: stage == "Winners" ? 40 : difference >= 0 ? 8 + difference * 8 : difference * 14, reason: outcome)
        if stage == "Winners" { manager.reputation = min(100, manager.reputation + 8) }
    }

    /// Moves the federation's trust, and parts company when it runs out.
    func judgeNationalCoach(change: Int, reason: String) {
        guard let team = managedNationalTeam else { return }
        extras.federationTrust = max(0, min(100, extras.federationTrust + change))
        let trust = extras.federationTrust
        if trust < 20 {
            addNews(headline: "\(team.name) Part Company With You",
                    body: "\(reason) The federation has lost faith and is looking for a new head coach. Your club job is not affected.",
                    category: .board, sender: "\(team.name) Federation")
            manager.reputation = max(1, manager.reputation - 3)
            resignNationalTeam()
        } else if abs(change) >= 8 {
            addNews(headline: change > 0 ? "\(team.name) Federation Pleased" : "\(team.name) Federation Disappointed",
                    body: "\(reason) The federation's trust in you is now \(trust) out of 100." + (trust < 35 ? " Another poor result could cost you the job." : ""),
                    category: .board, sender: "\(team.name) Federation")
        }
    }
}

// MARK: - World ranking

extension GameState {

    /// Ranking points: set from the ranking the first time, about where FIFA's
    /// own table stands (1,880 for the leaders, 1,480 for 50th).
    private func seedRankingPoints() {
        guard nationalTeams.contains(where: { $0.rankingPoints == nil }) else { return }
        for t in nationalTeams.indices where nationalTeams[t].rankingPoints == nil {
            let rank = Double(nationalTeams[t].fifaRanking ?? 110)
            nationalTeams[t].rankingPoints = 1_880 - 400 * pow((rank - 1) / 49, 0.8)
        }
    }

    /// FIFA's formula: points move by the weight of the match times how far
    /// the result beat the expectation. Then the table is renumbered.
    func updateRankings(after matches: [(fixture: InternationalTournament.Fixture, weight: Double)]) {
        guard !matches.isEmpty else { return }
        seedRankingPoints()
        var index: [String: Int] = [:]
        for (t, team) in nationalTeams.enumerated() { index[team.id] = t }
        for (fixture, weight) in matches {
            guard let h = index[fixture.homeTeamId], let a = index[fixture.awayTeamId] else { continue }
            let home = nationalTeams[h].rankingPoints ?? 1_300, away = nationalTeams[a].rankingPoints ?? 1_300
            let expected = 1 / (pow(10, (away - home) / 600) + 1)
            let result = fixture.homeGoals == fixture.awayGoals ? 0.5 : (fixture.homeGoals > fixture.awayGoals ? 1.0 : 0.0)
            let change = weight * (result - expected)
            nationalTeams[h].rankingPoints = home + change
            nationalTeams[a].rankingPoints = away - change
        }
        let order = nationalTeams.indices.sorted {
            let l = nationalTeams[$0].rankingPoints ?? 0, r = nationalTeams[$1].rankingPoints ?? 0
            return l != r ? l > r : nationalTeams[$0].id < nationalTeams[$1].id
        }
        for (place, t) in order.enumerated() { nationalTeams[t].fifaRanking = place + 1 }
    }
}
