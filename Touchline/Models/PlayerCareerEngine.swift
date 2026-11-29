//
//  PlayerCareerEngine.swift
//  Touchline
//
//  GameState logic for Player Career mode: creating the footballer,
//  weekly training and trust, match-day selection and key moments,
//  offers/transfers, season summaries and retirement.
//

import Foundation

extension GameState {

    // MARK: - Helpers

    public func isCareerPlayer(_ id: UUID) -> Bool {
        gameMode == .playerCareer && playerCareer?.playerId == id
    }

    public var careerPlayer: Player? {
        guard let cid = playerCareer?.playerId else { return nil }
        if let final = playerCareer?.finalPlayer, playerCareer?.retired == true { return final }
        for club in clubs {
            if let p = club.players.first(where: { $0.id == cid }) { return p }
        }
        return nil
    }

    public var careerClub: Club? {
        guard let cid = playerCareer?.playerId else { return nil }
        return clubs.first { $0.players.contains { $0.id == cid } } ?? userClub
    }

    public var careerSquadRole: CareerSquadRole {
        guard let p = careerPlayer, let club = careerClub else { return .prospect }
        let avg = club.startingXIAverageOverall
        let diff = Double(p.overall) - avg
        let trust = playerCareer?.trust ?? 45
        if diff >= 3 && trust >= 60 { return .keyPlayer }
        if diff >= -1 && trust >= 50 { return .firstTeam }
        if diff >= -4 || trust >= 45 { return .rotation }
        if diff >= -8 { return .substitute }
        if p.age <= 21 { return .prospect }
        return .surplus
    }

    public func careerSelection(for club: Club) -> CareerSelection {
        guard let p = careerPlayer else { return .unavailable }
        if let inj = p.injury { return .injured("\(inj.weeksRemaining)w") }
        if p.suspendedMatches > 0 { return .suspended(p.suspendedMatches) }
        if club.tactics.startingXI.contains(p.id) { return .starting(p.primaryPosition) }
        if club.tactics.substitutes.contains(p.id) { return .bench }
        return .notInSquad
    }

    // MARK: - Creation

    public func startPlayerCareer(draft: PlayerCareerDraft) {
        for i in clubs.indices { clubs[i].isUserClub = false }
        guard let cIdx = clubs.firstIndex(where: { $0.id == draft.clubId }) else { return }

        let base = draft.path == .academy ? 58 : 54
        let potential = draft.path == .academy ? Int.random(in: 82...92) : Int.random(in: 76...88)
        var attrs = PlayerAttributes(
            passing: base, shooting: base, dribbling: base, firstTouch: base, crossing: base,
            freeKicks: base - 4, penalties: base - 2, heading: base, longShots: base - 2,
            tackling: base, marking: base, pace: base + 4, stamina: base + 4, strength: base - 2,
            agility: base + 2, jumping: base, balance: base + 2, vision: base, composure: base - 2,
            decisions: base - 2, workRate: base + 4, aggression: base, leadership: base - 6,
            teamwork: base + 2, positioning: base, offTheBall: base, concentration: base - 2,
            reflexes: draft.position == .GK ? base + 4 : 15,
            handling: draft.position == .GK ? base + 2 : 15,
            gkPositioning: draft.position == .GK ? base + 2 : 15,
            oneOnOnes: draft.position == .GK ? base : 15,
            kicking: draft.position == .GK ? base : 15,
            commandOfArea: draft.position == .GK ? base : 15
        )
        for (key, offset) in draft.style.offsets {
            if let attr = CareerAttribute.named(key) {
                attrs[keyPath: attr.path] = max(15, min(95, attrs[keyPath: attr.path] + offset))
            }
        }

        let positions = [draft.position] + (draft.secondaryPosition.map { [$0] } ?? [])
        let wage = Player.calculateWage(overall: base, age: draft.age, tier: clubs[cIdx].leagueTier)
        let contract = Contract(wage: wage, yearsRemaining: 3)
        let player = Player(
            firstName: draft.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Alex" : draft.firstName,
            lastName: draft.lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Morgan" : draft.lastName,
            nationality: draft.nationality,
            age: draft.age,
            height: draft.height,
            weight: draft.weight,
            preferredFoot: draft.foot,
            positions: positions,
            attributes: attrs,
            potential: potential,
            contract: contract
        )

        clubs[cIdx].players.append(player)
        clubs[cIdx].isUserClub = true
        clubs[cIdx].ensureTacticalIntegrity()
        userClubId = clubs[cIdx].id

        gameMode = .playerCareer
        hasStartedCareer = true
        let agents = ["Liam Vance", "Elena Rossi", "Marcus Cole", "Claire Dubois"]
        playerCareer = PlayerCareerState(
            player: player,
            clubName: clubs[cIdx].name,
            season: season.year,
            agentName: agents.randomElement() ?? "Liam Vance",
            date: season.currentDate
        )
        addNews(
            headline: "\(player.fullName) Signs First Pro Deal at \(clubs[cIdx].name)",
            body: "The \(draft.age)-year-old \(draft.position.displayName) joins \(clubs[cIdx].name) with high hopes for the \(season.year) season.",
            category: .general,
            sender: clubs[cIdx].name
        )
        currentScreen = .dashboard
        try? SaveManager.shared.autoSave(gameState: self)
    }

    // MARK: - Matchday selection & live key moments

    func applyCareerSelection(_ club: inout Club) {
        guard let career = playerCareer, !career.retired,
              let pIdx = club.players.firstIndex(where: { $0.id == career.playerId }) else { return }
        let p = club.players[pIdx]
        guard p.injury == nil, p.suspendedMatches == 0 else { return }
        // High trust gives a better chance of starting or making the bench.
        if career.trust >= 70 && !club.tactics.startingXI.contains(p.id) {
            if let weakest = club.tactics.startingXI.last {
                club.tactics.startingXI.removeAll { $0 == weakest }
                club.tactics.startingXI.append(p.id)
                if !club.tactics.substitutes.contains(weakest) {
                    club.tactics.substitutes.append(weakest)
                }
            }
        } else if career.trust >= 40 && !club.tactics.startingXI.contains(p.id) && !club.tactics.substitutes.contains(p.id) {
            if club.tactics.substitutes.count >= 9 { club.tactics.substitutes.removeLast() }
            club.tactics.substitutes.append(p.id)
        }
        club.ensureTacticalIntegrity()
    }

    public func generateCareerKeyMoments(for player: Player) -> [CareerKeyMoment] {
        let count = Int.random(in: 2...3)
        var moments: [CareerKeyMoment] = []
        let minutes = (0..<count).map { _ in Int.random(in: 10...88) }.sorted()
        for min in minutes {
            switch player.primaryPosition.category {
            case .goalkeeper:
                moments.append(CareerKeyMoment(
                    minute: min,
                    situation: .keeperOneOnOne,
                    text: "A striker breaks through the back line — one-on-one with you!",
                    actions: [.rushOut, .stayOnLine, .narrowAngle]
                ))
            case .defender:
                moments.append(CareerKeyMoment(
                    minute: min,
                    situation: .defendOneOnOne,
                    text: "Their winger drives into the channel toward your box.",
                    actions: [.jockey, .slideTackle, .intercept]
                ))
            case .midfielder:
                let sit: CareerKeyMoment.Situation = Bool.random() ? .midfieldSpace : .edgeOfBox
                moments.append(CareerKeyMoment(
                    minute: min,
                    situation: sit,
                    text: sit == .midfieldSpace
                        ? "You pick up possession in space with runners ahead."
                        : "The ball drops to you twenty yards out.",
                    actions: sit == .midfieldSpace ? [.throughBall, .pass, .dribble] : [.longShot, .pass, .dribble]
                ))
            case .forward:
                let sit: CareerKeyMoment.Situation = Bool.random() ? .inTheBox : .wideArea
                moments.append(CareerKeyMoment(
                    minute: min,
                    situation: sit,
                    text: sit == .inTheBox
                        ? "A low cross reaches your feet inside the penalty area!"
                        : "You have the full-back isolated on the touchline.",
                    actions: sit == .inTheBox ? [.shoot, .dribble, .pass] : [.cutInside, .cross, .dribble]
                ))
            }
        }
        return moments
    }

    public func resolveCareerKeyAction(_ action: CareerKeyAction, moment: CareerKeyMoment) -> CareerKeyOutcome {
        guard let p = careerPlayer else {
            return CareerKeyOutcome(text: "Play continues.", ratingChange: 0, scored: false, conceded: false)
        }
        let attrs = p.attributes
        let skill: Int
        switch action {
        case .shoot: skill = (attrs.shooting + attrs.composure) / 2
        case .pass: skill = (attrs.passing + attrs.vision) / 2
        case .dribble: skill = (attrs.dribbling + attrs.agility + attrs.pace) / 3
        case .throughBall: skill = (attrs.vision + attrs.passing) / 2
        case .longShot: skill = attrs.longShots
        case .cross: skill = attrs.crossing
        case .cutInside: skill = (attrs.dribbling + attrs.shooting) / 2
        case .header: skill = (attrs.heading + attrs.jumping) / 2
        case .flickOn: skill = (attrs.heading + attrs.teamwork) / 2
        case .placeLeft, .placeRight, .chip: skill = (attrs.penalties + attrs.composure) / 2
        case .slideTackle: skill = attrs.tackling
        case .jockey: skill = (attrs.marking + attrs.concentration) / 2
        case .intercept: skill = (attrs.positioning + attrs.decisions) / 2
        case .rushOut: skill = (attrs.oneOnOnes + attrs.pace) / 2
        case .stayOnLine: skill = attrs.reflexes
        case .narrowAngle: skill = attrs.gkPositioning
        }

        let roll = Int.random(in: 1...100)
        let threshold = max(25, min(88, skill + (action == .throughBall || action == .longShot || action == .chip ? -8 : 6)))
        let success = roll <= threshold
        let isGoalAction: Set<CareerKeyAction> = [.shoot, .longShot, .cutInside, .header, .placeLeft, .placeRight, .chip]
        let isKeeperAction: Set<CareerKeyAction> = [.rushOut, .stayOnLine, .narrowAngle]

        let scored = success && isGoalAction.contains(action) && Double.random(in: 0..<1) < 0.48
        let conceded = !success && isKeeperAction.contains(action) && Double.random(in: 0..<1) < 0.45

        let text: String
        let delta: Double
        if scored {
            text = "\(moment.minute)' GOAL! You execute it cleanly and find the net!"
            delta = 0.9
        } else if success {
            text = "\(moment.minute)' Well played — \(action.label.lowercased()) comes off cleanly."
            delta = 0.35
        } else if conceded {
            text = "\(moment.minute)' Beaten! The forward slots it past you."
            delta = -0.6
        } else {
            text = "\(moment.minute)' Doesn't come off — possession turns over."
            delta = -0.25
        }

        playerCareer?.liveKeyMoments.append(text)
        playerCareer?.liveKeyMomentRating += delta
        return CareerKeyOutcome(text: text, ratingChange: delta, scored: scored, conceded: conceded)
    }

    func playerCareerAfterMatch(_ fixture: Fixture) {
        guard gameMode == .playerCareer, let res = fixture.result else { return }
        if playerCareer?.lastMatchFixtureId != fixture.id {
            recordCareerMatchResult(fixture: fixture, result: res)
        }
    }

    public func recordCareerMatchResult(fixture: Fixture, result: MatchResult) {
        guard var career = playerCareer, let club = careerClub,
              let pIdx = clubs.firstIndex(where: { $0.id == club.id })
                .flatMap({ ci in clubs[ci].players.firstIndex(where: { $0.id == career.playerId }).map { (ci, $0) } }) else { return }

        let (ci, pi) = pIdx
        let wasHome = fixture.homeClubId == club.id
        let gf = wasHome ? result.homeGoals : result.awayGoals
        let ga = wasHome ? result.awayGoals : result.homeGoals
        let oppId = fixture.opponentId(for: club.id)
        let oppName = oppId.flatMap { self.club(withId: $0)?.name } ?? "Opponent"

        let sel = careerSelection(for: clubs[ci])
        let started: Bool
        let onBench: Bool
        switch sel {
        case .starting: started = true; onBench = false
        case .bench: started = false; onBench = true
        default: started = false; onBench = false
        }

        let played = started || (onBench && Double.random(in: 0..<1) < 0.55)
        let minutes = started ? Int.random(in: 72...90) : (played ? Int.random(in: 12...30) : 0)
        let baseRating = played ? max(5.0, min(9.8, 6.4 + career.liveKeyMomentRating + Double.random(in: -0.4...0.5))) : 0.0
        let goals = played ? result.events.filter { $0.type == .goal && $0.playerId == clubs[ci].players[pi].id }.count : 0
        let motm = played && baseRating >= 8.2

        if played {
            clubs[ci].players[pi].seasonStats.appearances += 1
            clubs[ci].players[pi].seasonStats.minutesPlayed += minutes
            clubs[ci].players[pi].seasonStats.goals += goals
            if motm { clubs[ci].players[pi].seasonStats.manOfTheMatch += 1 }
            clubs[ci].players[pi].form.append(baseRating)
            if clubs[ci].players[pi].form.count > 5 { clubs[ci].players[pi].form.removeFirst() }
            career.weeksWithoutMinutes = 0
        } else {
            career.weeksWithoutMinutes += 1
        }

        let trustDelta = !played ? 0 : (baseRating >= 7.2 ? 3 : (baseRating < 5.8 ? -3 : 1))
        career.trust = max(5, min(99, career.trust + trustDelta))
        let verdict = !played ? "Left out of the action."
            : (baseRating >= 7.5 ? "The manager praised your display."
               : (baseRating >= 6.4 ? "A solid shift." : "The manager wanted more impact."))

        let log = CareerMatchLog(
            id: fixture.id,
            date: fixture.date,
            competition: fixture.competition,
            opponentName: oppName,
            wasHome: wasHome,
            goalsFor: gf,
            goalsAgainst: ga,
            played: played,
            started: started,
            onBench: onBench,
            minutes: minutes,
            rating: baseRating,
            goals: goals,
            assists: 0,
            yellow: false,
            red: false,
            motm: motm,
            keyMoments: career.liveKeyMoments,
            breakdown: played ? [
                CareerRatingPart(label: "Match impact", value: 6.4),
                CareerRatingPart(label: "Key moments", value: career.liveKeyMomentRating)
            ] : [],
            managerVerdict: verdict,
            trustChange: trustDelta
        )
        career.matchLog.append(log)
        career.lastMatchFixtureId = fixture.id
        career.liveKeyMoments = []
        career.liveKeyMomentRating = 0
        playerCareer = career
    }

    // MARK: - Weekly tick, training & offers

    func playerCareerWeekly() {
        guard gameMode == .playerCareer, var career = playerCareer, !career.retired else { return }
        guard let ci = clubs.firstIndex(where: { $0.players.contains { $0.id == career.playerId } }),
              let pi = clubs[ci].players.firstIndex(where: { $0.id == career.playerId }) else { return }

        // Training development
        let focus = career.trainingFocus
        let intensity = career.trainingIntensity
        var gainedLabels: [String] = []
        if focus == .recovery {
            clubs[ci].players[pi].matchFitness = min(100, clubs[ci].players[pi].matchFitness + 8)
            career.lastTrainingReport = "Rested and recovered match fitness."
        } else {
            let ageFactor = clubs[ci].players[pi].age <= 21 ? 1.25 : (clubs[ci].players[pi].age <= 26 ? 1.0 : 0.55)
            let coachFactor = 0.85 + Double(clubs[ci].reputation) / 200.0
            for key in focus.attributeKeys {
                let current = career.trainingProgress[key] ?? 0
                let add = 0.18 * intensity.growth * ageFactor * coachFactor
                var next = current + add
                if next >= 1.0, let attr = CareerAttribute.named(key) {
                    next -= 1.0
                    let val = clubs[ci].players[pi].attributes[keyPath: attr.path]
                    if val < 99 && clubs[ci].players[pi].overall < clubs[ci].players[pi].potential {
                        clubs[ci].players[pi].attributes[keyPath: attr.path] = val + 1
                        career.seasonGains[key, default: 0] += 1
                        gainedLabels.append(attr.label)
                    }
                }
                career.trainingProgress[key] = next
            }
            let pos = clubs[ci].players[pi].primaryPosition
            clubs[ci].players[pi].overall = clubs[ci].players[pi].attributes.calculateOverall(for: pos)
            clubs[ci].players[pi].matchFitness = max(45, min(100, clubs[ci].players[pi].matchFitness + intensity.fitnessChange))
            if Double.random(in: 0..<1) < intensity.injuryRisk && clubs[ci].players[pi].injury == nil {
                clubs[ci].players[pi].injury = Injury(type: .muscleStrain, weeksRemaining: Int.random(in: 1...3))
                addNews(headline: "\(clubs[ci].players[pi].fullName) Picked Up a Knock",
                        body: "A training-ground strain will keep you out for a short spell.",
                        category: .injury, sender: clubs[ci].name)
            }
            career.lastTrainingReport = gainedLabels.isEmpty
                ? "Worked on \(focus.displayName) (\(intensity.displayName))."
                : "Improved: \(gainedLabels.joined(separator: ", "))."
        }
        career.lastTrainingDate = season.currentDate

        // Occasional transfer / loan / renewal offers
        career.offers.removeAll { $0.expires < season.currentDate }
        if career.offers.count < 3 && Double.random(in: 0..<1) < (career.transferRequested || career.loanRequested ? 0.35 : 0.08) {
            let player = clubs[ci].players[pi]
            let candidates = clubs.filter { $0.id != clubs[ci].id && abs($0.reputation - clubs[ci].reputation) <= 15 }
            if let suitor = candidates.randomElement() {
                let isLoan = career.loanRequested || (player.age <= 20 && Double.random(in: 0..<1) < 0.5)
                let offer = CareerOffer(
                    kind: isLoan ? .loan : .transfer,
                    clubId: suitor.id,
                    clubName: suitor.name,
                    leagueName: suitor.leagueTier.displayName,
                    fee: isLoan ? 0 : player.value,
                    wage: max(player.wage, Player.calculateWage(overall: player.overall, age: player.age, tier: suitor.leagueTier)),
                    years: isLoan ? 1 : 3,
                    role: player.overall >= Int(suitor.startingXIAverageOverall) ? .firstTeam : .rotation,
                    expires: TournamentDates.add(season.currentDate, days: 21),
                    note: isLoan ? "Guaranteed match minutes." : "Ready to bring you into the first-team squad."
                )
                career.offers.append(offer)
            }
        }
        playerCareer = career
    }

    @discardableResult
    public func acceptCareerOffer(_ id: UUID) -> String {
        guard var career = playerCareer,
              let offer = career.offers.first(where: { $0.id == id }),
              let oldCi = clubs.firstIndex(where: { $0.players.contains { $0.id == career.playerId } }),
              let oldPi = clubs[oldCi].players.firstIndex(where: { $0.id == career.playerId }),
              let newCi = clubs.firstIndex(where: { $0.id == offer.clubId }) else { return "Offer no longer available." }

        var player = clubs[oldCi].players.remove(at: oldPi)
        clubs[oldCi].isUserClub = false
        player.contract = Contract(wage: offer.wage, yearsRemaining: offer.years)
        clubs[newCi].players.append(player)
        clubs[newCi].isUserClub = true
        clubs[newCi].ensureTacticalIntegrity()
        userClubId = clubs[newCi].id

        career.offers.removeAll()
        career.transferRequested = false
        career.loanRequested = false
        career.trust = 50
        if !career.clubsPlayedFor.contains(clubs[newCi].name) {
            career.clubsPlayedFor.append(clubs[newCi].name)
        }
        career.careerMoves.append("\(season.year): \(offer.title)")
        playerCareer = career
        try? SaveManager.shared.autoSave(gameState: self)
        return "Signed for \(clubs[newCi].name)!"
    }

    public func declineCareerOffer(_ id: UUID) {
        playerCareer?.offers.removeAll { $0.id == id }
    }

    // MARK: - Season end & retirement

    func playerCareerBeforeNewSeason() {
        guard gameMode == .playerCareer, var career = playerCareer, !career.retired,
              let p = careerPlayer, let club = careerClub else { return }
        if career.seasonEndRecorded != season.year {
            let played = career.matchLog.filter { $0.played }
            let avg = played.isEmpty ? 0 : played.map(\.rating).reduce(0, +) / Double(played.count)
            let line = CareerSeasonLine(
                season: season.year,
                club: club.name,
                league: club.leagueTier.displayName,
                age: p.age,
                appearances: p.seasonStats.appearances,
                starts: career.matchLog.filter { $0.started }.count,
                goals: p.seasonStats.goals,
                assists: p.seasonStats.assists,
                averageRating: avg,
                motm: p.seasonStats.manOfTheMatch,
                cleanSheets: p.seasonStats.cleanSheets,
                overall: p.overall,
                potential: p.potential,
                caps: career.seasonCaps,
                onLoan: false,
                role: careerSquadRole.rawValue,
                awards: []
            )
            career.seasons.append(line)
            career.seasonEndRecorded = season.year
        }
        if career.retirementAnnounced || p.age >= 38 {
            career.retired = true
            career.retiredSeason = season.year
            career.finalPlayer = p
        }
        playerCareer = career
    }

    func playerCareerAfterNewSeason() {
        guard gameMode == .playerCareer, var career = playerCareer, !career.retired,
              let p = careerPlayer else { return }
        career.matchLog = []
        career.seasonGains = [:]
        career.seasonCaps = 0
        career.seasonStartOverall = p.overall
        career.seasonStartAttributes = p.attributes
        career.seasonStartPotential = p.potential
        playerCareer = career
    }
}
