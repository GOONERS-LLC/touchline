//
//  Club.swift
//  Touchline
//
//  Created for Touchline - iOS Football Manager Game.
//  Club model encompassing squad personnel, tactical instructions, club finances,
//  staff management, facility upgrades, and historical season results.
//

import Foundation

// MARK: - Club Model

public struct Club: Codable, Identifiable, Hashable {
    public let id: UUID
    public var name: String
    public var shortName: String          // Standard 3-letter abbreviation (e.g., "ARS", "MUN")
    public var stadium: String
    public var stadiumCapacity: Int
    public var city: String
    public var primaryColor: String        // Hex code (e.g., "#EF0107")
    public var secondaryColor: String      // Hex code (e.g., "#FFFFFF")
    public var leagueTier: LeagueTier
    public var reputation: Int             // Scale 1 - 100
    public var isUserClub: Bool
    
    public var players: [Player]
    public var manager: String

    // Youth Academy Prospects (aged 15-18, develop before promotion to the senior squad)
    public var academyProspects: [Player]
    
    // Financial Standing
    public var finances: ClubFinances
    
    // Coaching & Scouting Staff
    public var staff: [StaffMember]
    
    // Club Infrastructure Levels (1 - 5)
    public var trainingFacilityLevel: Int
    public var youthAcademyLevel: Int
    public var medicalFacilityLevel: Int
    
    // Strategic & In-Match Setup
    public var tactics: Tactics
    
    // Completed Match Logs
    public var seasonResults: [MatchResult]

    /// Save-format marker for one-off repairs on load. Version 1: wage
    /// budgets already carry the 35% headroom over the wage bill.
    var financesVersion: Int = Club.currentFinancesVersion
    static let currentFinancesVersion = 3
    
    // MARK: - Initializer
    
    public init(
        id: UUID = UUID(),
        name: String,
        shortName: String,
        stadium: String,
        stadiumCapacity: Int,
        city: String,
        primaryColor: String,
        secondaryColor: String,
        leagueTier: LeagueTier,
        reputation: Int,
        isUserClub: Bool = false,
        players: [Player] = [],
        manager: String = "Manager",
        academyProspects: [Player] = [],
        finances: ClubFinances? = nil,
        staff: [StaffMember] = [],
        trainingFacilityLevel: Int = 2,
        youthAcademyLevel: Int = 2,
        medicalFacilityLevel: Int = 2,
        tactics: Tactics? = nil,
        seasonResults: [MatchResult] = []
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.stadium = stadium
        self.stadiumCapacity = stadiumCapacity
        self.city = city
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor
        self.leagueTier = leagueTier
        self.reputation = reputation
        self.isUserClub = isUserClub
        self.players = players
        self.manager = manager
        self.academyProspects = academyProspects
        
        let initialFinances = finances ?? ClubFinances.defaultFor(
            tier: leagueTier,
            reputation: reputation,
            capacity: stadiumCapacity
        )
        self.finances = initialFinances
        
        self.staff = staff.isEmpty ? StaffMember.defaultStaffFor(tier: leagueTier) : staff
        self.trainingFacilityLevel = trainingFacilityLevel
        self.youthAcademyLevel = youthAcademyLevel
        self.medicalFacilityLevel = medicalFacilityLevel
        self.tactics = tactics ?? Tactics.defaultTactics
        self.seasonResults = seasonResults
        
        // Synchronize initial wage bill & pick lineup if players are provided
        self.finances.currentWageBill = self.totalWeeklyWageBill
        if !players.isEmpty && self.tactics.startingXI.isEmpty {
            self.autoPickStartingXI()
        }
    }
    
    // MARK: - Squad Query Helpers
    
    /// Players currently assigned to the starting XI in order.
    public var startingXIPlayers: [Player] {
        return tactics.startingXI.compactMap { id in
            players.first { $0.id == id }
        }
    }
    
    /// Players assigned to the bench.
    public var substitutePlayers: [Player] {
        return tactics.substitutes.compactMap { id in
            players.first { $0.id == id }
        }
    }
    
    /// Players unassigned to starting XI or substitutes.
    public var reservePlayers: [Player] {
        let matchdayIds = Set(tactics.startingXI + tactics.substitutes)
        return players.filter { !matchdayIds.contains($0.id) }
    }
    
    /// Available players without injuries or active suspensions.
    public var availablePlayers: [Player] {
        return players.filter { $0.isAvailable }
    }
    
    public var injuredPlayers: [Player] {
        return players.filter { $0.isInjured }
    }
    
    public var suspendedPlayers: [Player] {
        return players.filter { $0.isSuspended }
    }
    
    public var squadSize: Int {
        return players.count
    }
    
    /// Total weekly wage obligation (all players + coaching staff).
    public var totalWeeklyWageBill: Int {
        return totalPlayerWageBill + totalStaffWageBill
    }
    
    public var totalPlayerWageBill: Int {
        return players.reduce(0) { $0 + $1.payrollWage }
    }
    
    public var totalStaffWageBill: Int {
        return staff.reduce(0) { $0 + $1.wage }
    }
    
    /// Mean overall rating across the entire registered squad.
    public var squadAverageOverall: Double {
        guard !players.isEmpty else { return 50.0 }
        let total = players.reduce(0) { $0 + $1.overall }
        return Double(total) / Double(players.count)
    }
    
    /// Mean overall rating of the starting 11 players.
    public var startingXIAverageOverall: Double {
        let xi = startingXIPlayers
        guard !xi.isEmpty else { return squadAverageOverall }
        let total = xi.reduce(0) { $0 + $1.overall }
        return Double(total) / Double(xi.count)
    }
    
    // MARK: - Player Access & Mutation
    
    public func player(withId id: UUID) -> Player? {
        return players.first { $0.id == id }
    }
    
    public mutating func updatePlayer(_ updated: Player) {
        if let idx = players.firstIndex(where: { $0.id == updated.id }) {
            players[idx] = updated
            finances.currentWageBill = totalWeeklyWageBill
        }
    }
    
    /// Clubs budget around the wages they already pay. A starting wage budget
    /// below the existing bill left a club unable to sign anyone (78 of 688
    /// clubs, including all of League Two). Budgets now leave about 35%
    /// headroom above the bill, so there is real room to sign and renew.
    public mutating func ensureWageHeadroom() {
        finances.currentWageBill = totalWeeklyWageBill
        let minimum = Int(Double(totalWeeklyWageBill) * 1.12)
        if finances.wageBudget < minimum {
            finances.wageBudget = minimum
        }
    }

    public mutating func addPlayer(_ newPlayer: Player) {
        if !players.contains(where: { $0.id == newPlayer.id }) {
            players.append(newPlayer)
            finances.currentWageBill = totalWeeklyWageBill
        }
    }
    
    // MARK: - Youth Academy

    public mutating func addProspect(_ prospect: Player) {
        if !academyProspects.contains(where: { $0.id == prospect.id }) {
            academyProspects.append(prospect)
        }
    }

    @discardableResult
    public mutating func promoteProspect(withId id: UUID) -> Player? {
        guard let idx = academyProspects.firstIndex(where: { $0.id == id }) else { return nil }
        var promoted = academyProspects.remove(at: idx)
        promoted.awaitingDebut = true
        addPlayer(promoted)
        return promoted
    }

    @discardableResult
    public mutating func releaseProspect(withId id: UUID) -> Player? {
        guard let idx = academyProspects.firstIndex(where: { $0.id == id }) else { return nil }
        return academyProspects.remove(at: idx)
    }

    // MARK: - Staff & Facilities Management

    /// Best scout on the books, if any.
    public var bestScout: StaffMember? {
        staff.filter { $0.role == .scout }.max { $0.quality < $1.quality }
    }

    /// Cost to hire a scout of the given quality (1-5 stars).
    public static func scoutHiringFee(quality: Int) -> Int {
        return 250_000 + max(0, quality - 1) * 350_000
    }

    /// Cost to upgrade the youth academy one level.
    /// Real build costs: a category-one academy (the top level) costs a
    /// Premier League club £40m to £60m; a lower-league club's basic one a
    /// few million. Each level costs more than the one before.
    public var academyUpgradeCost: Int {
        Self.levelCost(youthAcademyLevel, [6_000_000, 15_000_000, 32_000_000, 60_000_000])
    }

    /// Cost to upgrade the training ground one level. Modern first-team
    /// training centres cost £50m (Liverpool's AXA, Tottenham's) to £200m
    /// (Manchester City's campus).
    public var trainingUpgradeCost: Int {
        Self.levelCost(trainingFacilityLevel, [10_000_000, 25_000_000, 55_000_000, 110_000_000])
    }

    public var medicalUpgradeCost: Int {
        Self.levelCost(medicalFacilityLevel, [3_000_000, 8_000_000, 18_000_000, 35_000_000])
    }

    /// The default new stand: about 15% more seats.
    public var defaultExpansionSeats: Int {
        max(1_500, Int(Double(stadiumCapacity) * 0.15))
    }

    /// The most seats one build can add: 60% of the ground (at least 2,000),
    /// up to a 120,000 limit.
    public var maxExpansionSeats: Int {
        max(0, min(120_000 - stadiumCapacity, max(2_000, Int(Double(stadiumCapacity) * 0.6))))
    }

    /// A new stand: £2m of groundwork plus about £10,000 a seat in the top
    /// flight (£6,500 lower down), as for modern stands.
    public func expansionCost(seats: Int) -> Int {
        let perSeat = leagueTier.level == 1 ? 10_000 : 6_500
        return 2_000_000 + max(0, seats) * perSeat
    }

    public var stadiumExpansionCost: Int { expansionCost(seats: defaultExpansionSeats) }

    /// The cost to go from `level` to the next one.
    private static func levelCost(_ level: Int, _ ladder: [Int]) -> Int {
        ladder[max(0, min(ladder.count - 1, level - 1))]
    }

    /// Weekly running costs of the training ground, academy and medical
    /// centre above the most basic level (which the general running costs
    /// already cover): coaches, pitches, boarding and upkeep. A top
    /// academy costs about £12m a season to run.
    public var weeklyFacilityUpkeep: Int {
        let training = [0, 10_000, 40_000, 100_000, 200_000]
        let academy = [0, 10_000, 45_000, 110_000, 230_000]
        let medical = [0, 4_000, 15_000, 35_000, 70_000]
        func at(_ list: [Int], _ level: Int) -> Int { list[max(0, min(list.count - 1, level - 1))] }
        return at(training, trainingFacilityLevel) + at(academy, youthAcademyLevel) + at(medical, medicalFacilityLevel)
    }

    /// Owner-only appointment. The fee represents search, signing and contract
    /// costs; ongoing wages are rolled into the club wage bill.
    @discardableResult
    public mutating func hireStaff(role: StaffRole, quality: Int) -> StaffMember? {
        let stars = max(1, min(5, quality))
        let fee = 180_000 + (stars * stars * 140_000)
        guard finances.balance >= fee else { return nil }
        finances.balance -= fee
        let staffer = StaffMember(
            name: Self.randomStaffName(role: role),
            role: role,
            quality: stars,
            wage: 500 + stars * 850
        )
        staff.append(staffer)
        finances.currentWageBill = totalWeeklyWageBill
        return staffer
    }

    /// Hires a new scout, paying from the treasury. Returns the new staff member
    /// (or nil if the club cannot afford it).
    @discardableResult
    public mutating func hireScout(quality: Int) -> StaffMember? {
        let fee = Club.scoutHiringFee(quality: quality)
        guard finances.transferBudget >= fee else { return nil }
        finances.transferBudget -= fee
        let scout = StaffMember(
            name: Club.randomScoutName(),
            role: .scout,
            quality: max(1, min(5, quality)),
            wage: 1_500 + quality * 900
        )
        staff.append(scout)
        finances.currentWageBill = totalWeeklyWageBill
        return scout
    }

    /// Releases a member of staff, returning whether they were found.
    @discardableResult
    public mutating func releaseStaff(withId id: UUID) -> Bool {
        guard let idx = staff.firstIndex(where: { $0.id == id }) else { return false }
        staff.remove(at: idx)
        finances.currentWageBill = totalWeeklyWageBill
        return true
    }

    /// Upgrades the youth academy a level if affordable.
    @discardableResult
    public mutating func upgradeYouthAcademy() -> Bool {
        guard youthAcademyLevel < 5, finances.balance >= academyUpgradeCost else { return false }
        finances.balance -= academyUpgradeCost
        finances.transferBudget = min(finances.transferBudget, max(0, finances.balance))
        youthAcademyLevel += 1
        return true
    }

    /// Upgrades the training ground a level if affordable.
    @discardableResult
    public mutating func upgradeTrainingGround() -> Bool {
        guard trainingFacilityLevel < 5, finances.balance >= trainingUpgradeCost else { return false }
        finances.balance -= trainingUpgradeCost
        finances.transferBudget = min(finances.transferBudget, max(0, finances.balance))
        trainingFacilityLevel += 1
        return true
    }

    @discardableResult
    public mutating func upgradeMedicalFacilities() -> Bool {
        guard medicalFacilityLevel < 5, finances.balance >= medicalUpgradeCost else { return false }
        finances.balance -= medicalUpgradeCost
        medicalFacilityLevel += 1
        return true
    }

    @discardableResult
    public mutating func expandStadium(seats: Int? = nil) -> Bool {
        let added = max(0, min(maxExpansionSeats, seats ?? defaultExpansionSeats))
        let cost = expansionCost(seats: added)
        guard added > 0, finances.balance >= cost else { return false }
        finances.balance -= cost
        let previous = max(1, stadiumCapacity)
        finances.transferBudget = min(finances.transferBudget, max(0, finances.balance))
        stadiumCapacity += added
        finances.stadiumCapacity = stadiumCapacity
        // More seats sell proportionally more tickets and hospitality.
        finances.matchdayIncome = Int(Double(finances.matchdayIncome) * Double(stadiumCapacity) / Double(previous))
        return true
    }

    private static func randomScoutName() -> String {
        let first = ["Alan", "Brian", "Colin", "Derek", "Graham", "Ian", "Keith", "Malcolm", "Nigel", "Roy"]
        let last = ["Carr", "Doyle", "Ellis", "Hughes", "Kerr", "Lynch", "Nolan", "Pearce", "Quinn", "Ward"]
        return "\(first.randomElement() ?? "Alan") \(last.randomElement() ?? "Carr")"
    }

    static func randomStaffName(role: StaffRole, country: LeagueCountry? = nil) -> String {
        // Mostly local names, with the odd hire from abroad.
        let pools = [NamePools.england, NamePools.spain, NamePools.italy, NamePools.germany,
                     NamePools.france, NamePools.portugal, NamePools.netherlands, NamePools.scotland]
        let pool: NamePool
        if let country, Double.random(in: 0..<1) < 0.75 {
            pool = NamePools.pool(for: country)
        } else {
            pool = pools.randomElement() ?? NamePools.england
        }
        let name = pool.randomName()
        return "\(name.first) \(name.last)"
    }

    /// Older saves gave every club the same five real-world staff. Gives them
    /// fresh names and a spread of ability.
    public mutating func replaceLegacyStaff() {
        let legacy: Set<String> = ["John Terry", "Michael Carrick", "Steve Walsh", "Gary Lewin", "Neil Bath"]
        guard staff.contains(where: { legacy.contains($0.name) }) else { return }
        for idx in staff.indices where legacy.contains(staff[idx].name) {
            staff[idx].name = Club.randomStaffName(role: staff[idx].role, country: leagueTier.country)
            staff[idx].quality = max(1, min(5, staff[idx].quality + Int.random(in: -1...1)))
        }
    }

    // MARK: Staff market

    /// Number of people a club can employ in a role.
    public static func staffLimit(_ role: StaffRole) -> Int {
        switch role {
        case .coach, .scout: return 3
        default: return 1
        }
    }

    /// People available for a role this month. The list is stable for four
    /// weeks and pitched at the club's level: a fourth-tier side rarely
    /// attracts a five-star coach.
    public func staffCandidates(role: StaffRole, seasonYear: String, week: Int) -> [StaffCandidate] {
        let seedText = "\(id.uuidString)-\(role.rawValue)-\(seasonYear)-\(week / 4)"
        var rng = SeededGenerator(seed: UInt64(seedText.hashValueStable))
        let level = leagueTier.level
        let range: ClosedRange<Int>
        switch level {
        case 1: range = 2...5
        case 2: range = 2...4
        case 3: range = 1...4
        default: range = 1...3
        }
        let baseWage: Int
        switch level {
        case 1: baseWage = 4_000
        case 2: baseWage = 1_800
        case 3: baseWage = 900
        case 4: baseWage = 500
        default: baseWage = 300
        }
        let specialties = StaffCandidate.specialties(for: role)
        let pool = NamePools.pool(for: leagueTier.country)
        let abroad = [NamePools.spain, NamePools.italy, NamePools.germany, NamePools.france, NamePools.portugal, NamePools.netherlands]
        var result: [StaffCandidate] = []
        for index in 0..<5 {
            let names = (rng.next() % 4 == 0) ? abroad[Int(rng.next() % UInt64(abroad.count))] : pool
            let first = names.firstNames[Int(rng.next() % UInt64(names.firstNames.count))]
            let last = names.lastNames[Int(rng.next() % UInt64(names.lastNames.count))]
            var stars = range.lowerBound + Int(rng.next() % UInt64(range.count))
            // A rare stand-out who wants to step up.
            if rng.next() % 12 == 0 { stars = min(5, range.upperBound + 1) }
            let spread = 0.85 + Double(rng.next() % 30) / 100.0
            let wage = Int(Double(baseWage) * (0.5 + Double(stars) * 0.35) * spread)
            let age = 29 + Int(rng.next() % 35)
            let specialty = specialties[Int(rng.next() % UInt64(specialties.count))]
            result.append(StaffCandidate(
                id: "\(seedText)-\(index)",
                name: "\(first) \(last)",
                role: role,
                quality: stars,
                wage: max(150, wage / 10 * 10),
                fee: max(2_000, wage * 20 / 1_000 * 1_000),
                age: age,
                specialty: specialty
            ))
        }
        return result.sorted { $0.quality > $1.quality }
    }

    /// Hires a candidate. In a one-person role they replace whoever holds
    /// it. Returns a message for the UI.
    public mutating func hire(_ candidate: StaffCandidate) -> String {
        if staff.contains(where: { $0.name == candidate.name && $0.role == candidate.role }) {
            return "\(candidate.name) already works here."
        }
        let current = staff.filter { $0.role == candidate.role }
        let limit = Club.staffLimit(candidate.role)
        if limit > 1 && current.count >= limit {
            return "You already employ \(limit) people in this role. Release one first."
        }
        guard finances.balance >= candidate.fee else {
            return "The club cannot afford the \(Player.formatCurrency(candidate.fee)) fee."
        }
        finances.balance -= candidate.fee
        var replaced: String? = nil
        if limit == 1, let outgoing = current.first {
            staff.removeAll { $0.id == outgoing.id }
            replaced = outgoing.name
        }
        staff.append(StaffMember(name: candidate.name, role: candidate.role, quality: candidate.quality, wage: candidate.wage))
        finances.currentWageBill = totalWeeklyWageBill
        if let replaced {
            return "\(candidate.name) replaces \(replaced) as \(candidate.role.displayName)."
        }
        return "\(candidate.name) joins as \(candidate.role.displayName)."
    }

    @discardableResult
    public mutating func removePlayer(withId id: UUID) -> Player? {
        guard let idx = players.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = players.remove(at: idx)
        
        tactics.startingXI.removeAll { $0 == id }
        tactics.substitutes.removeAll { $0 == id }
        if tactics.captain == id { tactics.captain = nil }
        if tactics.viceCaptain == id { tactics.viceCaptain = nil }
        if tactics.regularCaptain == id { tactics.regularCaptain = nil }
        if tactics.cornerTaker == id { tactics.cornerTaker = nil }
        if tactics.freeKickTaker == id { tactics.freeKickTaker = nil }
        if tactics.penaltyTaker == id { tactics.penaltyTaker = nil }
        
        finances.currentWageBill = totalWeeklyWageBill
        return removed
    }
    
    // MARK: - Lineup & Tactical Intelligence
    
    /// Automatically selects the optimal 11 starters and bench players matching the current formation preset.
    public mutating func autoPickStartingXI() {
        // Work from strongest to weakest so an exact positional match always
        // selects the best available player for that role.  The old behaviour
        // selected the first player in the data file, which made an auto-picked
        // side depend on import order rather than football ability.
        var pool = availablePlayers.sorted { lhs, rhs in
            if lhs.overall != rhs.overall { return lhs.overall > rhs.overall }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        
        let requiredPositions = tactics.formation.defaultPositions

        // 1. Match players to positions across the whole eleven at once: the
        // best (player, position) pairing first, then the next best among
        // the rest, and so on. Filling the positions one by one in order
        // used to put a centre-back at left-back (he was the best player
        // left for that slot) and leave the real left-back out. A player is
        // rated in a position by the match engine, so playing out of
        // position costs what it costs on the pitch; tired legs cost too.
        func value(_ p: Player, _ slot: Position) -> Double {
            if slot == .GK {
                return p.primaryPosition == .GK ? Double(p.overall) + 100
                    : (p.positions.contains(.GK) ? Double(p.overall) + 50 : -1000)
            }
            if p.primaryPosition == .GK { return -1000 }
            // Fitness and form count as well as ability: a player short of
            // match fitness or out of form loses out to a fresh, in-form one
            // of similar quality.
            // Only real tiredness counts: a star at 80% fitness still starts.
            let fitness = p.matchFitness
            let tired = fitness >= 80 ? 0 : fitness >= 65 ? (80 - fitness) / 3 : 5 + (65 - fitness) / 1.5
            let recent = p.form.isEmpty ? 6.6 : p.form.reduce(0, +) / Double(p.form.count)
            let formBonus = max(-2, min(2, (recent - 6.6) * 2))
            // A small nudge towards players in their own position.
            let natural = p.primaryPosition == slot ? 1.5 : (p.canPlay(slot) ? 0.75 : 0)
            return MatchEngine.rating(of: p, in: slot) - tired + formBonus + natural
        }
        // The best eleven as a whole: the assignment of players to positions
        // with the highest total, so a versatile player is never used up
        // where someone else would do just as well. Only the top few
        // candidates for each position are considered (this runs for every
        // club every week).
        var candidateSet = Set<Int>()
        for slot in requiredPositions {
            let ranked = pool.indices.sorted { value(pool[$0], slot) > value(pool[$1], slot) }
            candidateSet.formUnion(ranked.prefix(4))
        }
        let candidates = candidateSet.sorted()
        let scores: [[Double]] = candidates.map { i in requiredPositions.map { value(pool[i], $0) } }
        let assignment = Self.bestAssignment(scores)   // slot -> candidate row
        var slots = [UUID?](repeating: nil, count: requiredPositions.count)
        var usedPlayers = Set<Int>()
        for (slot, row) in assignment.enumerated() {
            guard let row, row < candidates.count else { continue }
            let i = candidates[row]
            slots[slot] = pool[i].id
            usedPlayers.insert(i)
        }
        pool = pool.indices.filter { !usedPlayers.contains($0) }.map { pool[$0] }
        tactics.startingXI = slots.compactMap { $0 }

        // 2. The bench: a back-up keeper, then the best cover for defence,
        // midfield and attack, then the strongest of the rest.
        var subs: [UUID] = []
        func takeBest(where match: (Player) -> Bool) {
            guard let i = pool.indices.filter({ match(pool[$0]) })
                .max(by: { pool[$0].overall < pool[$1].overall }) else { return }
            subs.append(pool.remove(at: i).id)
        }
        takeBest { $0.primaryPosition == .GK }
        takeBest { $0.primaryPosition.category == .defender }
        takeBest { $0.primaryPosition.category == .midfielder }
        takeBest { $0.primaryPosition.category == .forward }
        pool.removeAll { $0.primaryPosition == .GK }
        pool.sort { $0.overall > $1.overall }
        while subs.count < 7 && !pool.isEmpty {
            subs.append(pool.removeFirst().id)
        }

        tactics.substitutes = subs
        
        updateLineupRoles()
    }

    /// The captain leads when he plays. Without him the vice-captain takes the
    /// armband, then the best leader on the pitch, until the captain is back.
    private mutating func chooseCaptain(from starters: [Player]) {
        func starts(_ id: UUID?) -> Bool { id.map { wanted in starters.contains { $0.id == wanted } } ?? false }
        if starts(tactics.regularCaptain) {
            tactics.captain = tactics.regularCaptain
            tactics.regularCaptain = nil
            return
        }
        if starts(tactics.captain) { return }
        if tactics.regularCaptain == nil { tactics.regularCaptain = tactics.captain }
        tactics.captain = starts(tactics.viceCaptain) ? tactics.viceCaptain
            : starters.max { $0.attributes.leadership < $1.attributes.leadership }?.id
    }

    /// Set pieces are for outfield players; a keeper only in an eleven of keepers.
    private func bestTaker(from starters: [Player], _ attribute: (Player) -> Int) -> UUID? {
        let outfield = starters.filter { $0.primaryPosition != .GK }
        return (outfield.isEmpty ? starters : outfield).max { attribute($0) < attribute($1) }?.id
    }

    private func canTakeSetPieces(_ id: UUID?, among starters: [Player]) -> Bool {
        guard let id else { return false }
        return starters.contains { $0.id == id && $0.primaryPosition != .GK }
    }

    /// Fills set-piece duties that nobody holds, or that fall to a goalkeeper
    /// or someone outside the eleven.
    private mutating func chooseTakers(from starters: [Player]) {
        if !canTakeSetPieces(tactics.penaltyTaker, among: starters) {
            tactics.penaltyTaker = bestTaker(from: starters) { $0.attributes.penalties }
        }
        if !canTakeSetPieces(tactics.freeKickTaker, among: starters) {
            tactics.freeKickTaker = bestTaker(from: starters) { $0.attributes.freeKicks }
        }
        if !canTakeSetPieces(tactics.cornerTaker, among: starters) {
            tactics.cornerTaker = bestTaker(from: starters) { $0.attributes.crossing }
        }
    }

    /// Keeps preferred roles where possible, replacing players outside the XI.
    mutating func updateLineupRoles() {
        let starters = startingXIPlayers
        chooseCaptain(from: starters)
        chooseTakers(from: starters)
    }

    /// The pairing of rows (players) to columns (positions) with the highest
    /// total score (the Hungarian algorithm). Returns, for each column, the
    /// row given to it, or nil when there are fewer rows than columns or the
    /// only option is hopeless (a keeper missing, say).
    static func bestAssignment(_ scores: [[Double]]) -> [Int?] {
        let rows = scores.count
        let cols = scores.first?.count ?? 0
        guard rows > 0, cols > 0 else { return [Int?](repeating: nil, count: cols) }
        let n = max(rows, cols)
        // Minimise cost = -score; padding costs nothing.
        func cost(_ i: Int, _ j: Int) -> Double {
            (i < rows && j < cols) ? -scores[i][j] : 0
        }
        var u = [Double](repeating: 0, count: n + 1)
        var v = [Double](repeating: 0, count: n + 1)
        var p = [Int](repeating: 0, count: n + 1)     // column -> row (1-based)
        var way = [Int](repeating: 0, count: n + 1)
        for i in 1...n {
            p[0] = i
            var j0 = 0
            var minv = [Double](repeating: .infinity, count: n + 1)
            var used = [Bool](repeating: false, count: n + 1)
            repeat {
                used[j0] = true
                let i0 = p[j0]
                var delta = Double.infinity
                var j1 = 0
                for j in 1...n where !used[j] {
                    let cur = cost(i0 - 1, j - 1) - u[i0] - v[j]
                    if cur < minv[j] { minv[j] = cur; way[j] = j0 }
                    if minv[j] < delta { delta = minv[j]; j1 = j }
                }
                for j in 0...n {
                    if used[j] { u[p[j]] += delta; v[j] -= delta } else { minv[j] -= delta }
                }
                j0 = j1
            } while p[j0] != 0
            repeat {
                let j1 = way[j0]
                p[j0] = p[j1]
                j0 = j1
            } while j0 != 0
        }
        var result = [Int?](repeating: nil, count: cols)
        for j in 1...cols {
            let row = p[j] - 1
            if row >= 0, row < rows, scores[row][j - 1] > -500 { result[j - 1] = row }
        }
        return result
    }

    /// AI squad rotation: a starter short of match fitness is rested for a
    /// fresh squad player in the same area of the pitch who is not much worse.
    /// Keeps congested schedules (league, cup and Europe) from wearing the
    /// same eleven down, as a real manager would.
    /// How an AI manager prepares for a match: the best available side
    /// (so new signings, loanees and players back from injury get picked),
    /// then tired starters are rested.
    /// Every club needs two goalkeepers. Missing ones are added at roughly
    /// the squad's level (an emergency signing from the free market).
    @discardableResult
    public mutating func ensureGoalkeepers(minimum: Int = 2) -> Int {
        let keepers = players.filter { $0.primaryPosition == .GK }.count
        guard keepers < minimum else { return 0 }
        let ratings = players.map(\.overall).sorted(by: >).prefix(18)
        let level = ratings.isEmpty ? 55 : ratings.reduce(0, +) / ratings.count
        let added = DataLoader.generateProceduralSquad(targetCount: minimum - keepers, tier: leagueTier,
                                                       quality: max(40, level - 4))
        players.append(contentsOf: added)
        finances.currentWageBill = totalWeeklyWageBill
        return added.count
    }

    public mutating func prepareAIMatchday() {
        ensureGoalkeepers()
        autoPickStartingXI()
        rotateTiredStarters()
    }

    public mutating func rotateTiredStarters() {
        ensureTacticalIntegrity()
        let starters = Set(tactics.startingXI)
        for (slot, starterId) in tactics.startingXI.enumerated() {
            guard let starter = players.first(where: { $0.id == starterId }),
                  starter.matchFitness < 72 else { continue }
            let replacement = players
                .filter {
                    !starters.contains($0.id) && $0.isAvailable && $0.matchFitness >= 85
                        && $0.primaryPosition.category == starter.primaryPosition.category
                        && $0.overall >= starter.overall - 6
                }
                .max { $0.overall < $1.overall }
            guard let fresh = replacement else { continue }
            tactics.startingXI[slot] = fresh.id
            tactics.substitutes.removeAll { $0 == fresh.id }
            if !tactics.substitutes.contains(starterId) && tactics.substitutes.count < 7 {
                tactics.substitutes.append(starterId)
            }
        }
    }

    /// Validates and repairs startingXI and bench arrays, removing nonexistent, injured,
    /// or suspended players and replenishing from the available reserves.
    /// Fills gaps in the eleven with the best available player for each
    /// gap's position, bench first (he was named as cover), then reserves.
    private mutating func fillVacantSlots(_ slots: inout [UUID?]) {
        let positions = tactics.formation.defaultPositions
        for i in slots.indices where slots[i] == nil {
            let position = i < positions.count ? positions[i] : .CM
            let taken = Set(slots.compactMap { $0 })
            let pool = players.filter { $0.isAvailable && !taken.contains($0.id) }
            guard !pool.isEmpty else { continue }
            func score(_ p: Player) -> Double {
                var s = MatchEngine.rating(of: p, in: position)
                if position == .GK && p.primaryPosition != .GK { s -= 40 }
                if position != .GK && p.primaryPosition == .GK { s -= 40 }
                return s
            }
            let bench = pool.filter { tactics.substitutes.contains($0.id) }
            let benchBest = bench.max { score($0) < score($1) }
            let anyBest = pool.max { score($0) < score($1) }
            // Prefer the named cover unless someone else is clearly better.
            let pick: Player?
            if let b = benchBest, let a = anyBest, score(a) - score(b) <= 3 { pick = b } else { pick = anyBest }
            if let pick {
                slots[i] = pick.id
                tactics.substitutes.removeAll { $0 == pick.id }
            }
        }
    }

    /// After a change of formation, keeps the same eleven and moves each
    /// player to the new position that suits him best (no one is dropped).
    public mutating func fitLineupToFormation(repair: Bool = true) {
        let positions = tactics.formation.defaultPositions
        var remaining = startingXIPlayers
        guard remaining.count == 11 else {
            if repair { ensureTacticalIntegrity() }
            return
        }
        var slots = [UUID?](repeating: nil, count: positions.count)
        // Fill the most specialised positions first (keeper, then the rest by
        // how few players can play them).
        let order = positions.indices.sorted { a, b in
            if positions[a] == .GK { return true }
            if positions[b] == .GK { return false }
            let fa = remaining.filter { $0.positions.contains(positions[a]) }.count
            let fb = remaining.filter { $0.positions.contains(positions[b]) }.count
            return fa < fb
        }
        for i in order {
            guard let best = remaining.indices.max(by: {
                MatchEngine.rating(of: remaining[$0], in: positions[i]) < MatchEngine.rating(of: remaining[$1], in: positions[i])
            }) else { break }
            slots[i] = remaining.remove(at: best).id
        }
        tactics.startingXI = slots.compactMap { $0 }
        if repair { ensureTacticalIntegrity() }
    }

    public mutating func ensureTacticalIntegrity() {
        let playerIds = Set(players.map { $0.id })
        let unavailableIds = Set(players.filter { !$0.isAvailable }.map { $0.id })

        // Starters keep their places: a missing or unavailable starter leaves
        // a gap in his position (rather than everyone after him shuffling
        // into the wrong positions), and only that gap is filled.
        var seenStarters = Set<UUID>()
        var slots: [UUID?] = tactics.startingXI.prefix(11).map { id in
            guard playerIds.contains(id), !unavailableIds.contains(id), seenStarters.insert(id).inserted else { return nil }
            return id
        }
        tactics.substitutes.removeAll { !playerIds.contains($0) || unavailableIds.contains($0) }
        var seenSubs = seenStarters
        tactics.substitutes = tactics.substitutes.filter { seenSubs.insert($0).inserted }
        if tactics.substitutes.count > 7 {
            tactics.substitutes = Array(tactics.substitutes.prefix(7))
        }

        if slots.compactMap({ $0 }).count < 6 {
            // Nothing much left of the side (a new club, or an old save): pick afresh.
            autoPickStartingXI()
            return
        }
        while slots.count < 11 { slots.append(nil) }
        if slots.contains(where: { $0 == nil }) {
            fillVacantSlots(&slots)
        }
        tactics.startingXI = slots.compactMap { $0 }
        if tactics.startingXI.count < 11 {
            autoPickStartingXI()
            return
        }

        // Repair captain and set-piece duties that point at players who are no
        // longer in the starting XI (sold, injured, suspended, or benched).
        let xiIds = Set(tactics.startingXI)
        let starters = players.filter { xiIds.contains($0.id) }
        chooseCaptain(from: starters)
        chooseTakers(from: starters)
        
        // Top up the bench from available reserves without disturbing the starting XI.
        let availableReserves = players.filter {
            $0.isAvailable && !xiIds.contains($0.id) && !tactics.substitutes.contains($0.id)
        }
        let needed = max(0, 7 - tactics.substitutes.count)
        if needed > 0 {
            let additions = availableReserves
                .sorted { $0.overall > $1.overall }
                .prefix(needed)
                .map { $0.id }
            tactics.substitutes.append(contentsOf: additions)
        }
    }

    // MARK: - Codable (tolerant of saves predating the youth academy)

    private enum CodingKeys: String, CodingKey {
        case id, name, shortName, stadium, stadiumCapacity, city
        case primaryColor, secondaryColor, leagueTier, reputation, isUserClub
        case players, manager, academyProspects, finances, staff
        case trainingFacilityLevel, youthAcademyLevel, medicalFacilityLevel
        case tactics, seasonResults, financesVersion
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        // Older saves keep "AFC Bournemouth" and the like: shown by the name fans use.
        name = Club.commonName(try c.decode(String.self, forKey: .name))
        shortName = try c.decode(String.self, forKey: .shortName)
        stadium = try c.decode(String.self, forKey: .stadium)
        stadiumCapacity = try c.decode(Int.self, forKey: .stadiumCapacity)
        city = try c.decode(String.self, forKey: .city)
        primaryColor = try c.decode(String.self, forKey: .primaryColor)
        secondaryColor = try c.decode(String.self, forKey: .secondaryColor)
        leagueTier = try c.decode(LeagueTier.self, forKey: .leagueTier)
        reputation = try c.decode(Int.self, forKey: .reputation)
        isUserClub = try c.decode(Bool.self, forKey: .isUserClub)
        players = try c.decode([Player].self, forKey: .players)
        manager = try c.decode(String.self, forKey: .manager)
        academyProspects = try c.decodeIfPresent([Player].self, forKey: .academyProspects) ?? []
        finances = try c.decode(ClubFinances.self, forKey: .finances)
        staff = try c.decode([StaffMember].self, forKey: .staff)
        trainingFacilityLevel = try c.decode(Int.self, forKey: .trainingFacilityLevel)
        youthAcademyLevel = try c.decode(Int.self, forKey: .youthAcademyLevel)
        medicalFacilityLevel = try c.decode(Int.self, forKey: .medicalFacilityLevel)
        tactics = try c.decode(Tactics.self, forKey: .tactics)
        seasonResults = try c.decode([MatchResult].self, forKey: .seasonResults)

        // Repair stale derived values from older saves: the gate model and wage
        // headroom must reflect the club's real stadium and current squad.
        finances.stadiumCapacity = stadiumCapacity
        finances.currentWageBill = totalWeeklyWageBill
        // Older saves get the larger wage budgets too, once. Doing this on
        // every load raised a budget to 1.35 times whatever the bill had
        // grown to, so saving and reloading kept ratcheting it up.
        financesVersion = try c.decodeIfPresent(Int.self, forKey: .financesVersion) ?? 0
        if financesVersion < 1 {
            ensureWageHeadroom()
        }
        // Version 2 moved to the real economy: real central money and
        // turnover, and wages at real levels. Older saves are re-based once,
        // keeping every club's position: wages rise as the new pay scale does
        // for each player, and cash and budgets with the club's revenue.
        if financesVersion < 2 {
            migrateToRealEconomy()
        }
        // Version 3 made budgets sustainable: wage budgets inflated by the
        // old headroom rule come back to what the club can afford.
        if financesVersion < 3 {
            rebaseWageBudget()
        }
        financesVersion = Club.currentFinancesVersion
    }

    /// Sets the wage budget to what the club can afford, or a little above
    /// the bill it already pays, whichever is higher.
    mutating func rebaseWageBudget() {
        finances.currentWageBill = totalWeeklyWageBill
        let affordable = ClubFinances.sustainableWageBudget(tier: leagueTier, reputation: reputation, capacity: stadiumCapacity)
        finances.wageBudget = max(affordable, Int(Double(totalWeeklyWageBill) * 1.08))
    }

    private mutating func migrateToRealEconomy() {
        for i in players.indices {
            guard var contract = players[i].contract else { continue }
            let p = players[i]
            let old = Player.legacyWage(overall: p.overall, age: p.age, tier: leagueTier)
            let new = Player.calculateWage(overall: p.overall, age: p.age, tier: leagueTier)
            contract.wage = max(500, Int(Double(contract.wage) * Double(new) / Double(max(1, old))))
            players[i].contract = contract
        }
        let oldRevenue = max(1, OwnerBusiness.annualRevenue(finances))
        let fresh = ClubFinances.defaultFor(tier: leagueTier, reputation: reputation, capacity: stadiumCapacity)
        let scale = max(0.5, min(6, Double(OwnerBusiness.annualRevenue(fresh)) / Double(oldRevenue)))
        finances.sponsorshipIncome = Int(Double(finances.sponsorshipIncome) * scale)
        finances.tvIncome = fresh.tvIncome
        finances.matchdayIncome = fresh.matchdayIncome
        finances.merchandiseIncome = fresh.merchandiseIncome
        finances.balance = Int(Double(finances.balance) * scale)
        finances.transferBudget = Int(Double(finances.transferBudget) * scale)
        finances.wageBudget = Int(Double(finances.wageBudget) * scale)
        ensureWageHeadroom()
    }
}

// MARK: - Club Finances

public struct ClubFinances: Codable, Hashable {
    public var transferBudget: Int
    public var wageBudget: Int          // Max allowed weekly wage
    public var currentWageBill: Int      // Actual current weekly wage
    public var balance: Int              // Total bank balance
    public var tvIncome: Int             // Annualized TV broadcast rights
    public var matchdayIncome: Int       // Estimated average gate receipts per home match
    public var sponsorshipIncome: Int    // Annualized sponsorship agreements
    public var merchandiseIncome: Int    // Annualized merchandise sales

    // MARK: Ticket / gate detail
    /// Average ticket price in pounds (scales with club stature).
    public var averageTicketPrice: Int
    /// Typical home attendance as a fraction of capacity (0.4-1.0).
    public var averageAttendancePct: Double
    /// Stadium capacity used to model gate receipts.
    public var stadiumCapacity: Int
    /// The manager's ticket pricing against the club's usual price: 0.7 is
    /// 30% cheaper, 1.5 is 50% dearer. Dearer tickets earn more per seat but
    /// leave seats empty; cheaper ones fill the ground and earn less.
    public var ticketPricing: Double = 1.0
    /// Season ticket pricing against the usual price (0.6 to 1.6).
    public var seasonTicketPricing: Double = 1.0
    /// Season tickets sold for this season (nil before the first summer
    /// sale). Holders come to every home game and pay nothing at the gate.
    public var seasonTicketsSold: Int? = nil
    /// Parachute payments still to come, one per season, after relegation
    /// from a top flight that pays them. The first is being paid this season.
    public var parachutePayments: [Int] = []

    public init(
        transferBudget: Int,
        wageBudget: Int,
        currentWageBill: Int,
        balance: Int,
        tvIncome: Int,
        matchdayIncome: Int,
        sponsorshipIncome: Int,
        merchandiseIncome: Int,
        averageTicketPrice: Int = 30,
        averageAttendancePct: Double = 0.8,
        stadiumCapacity: Int = 20_000
    ) {
        self.transferBudget = transferBudget
        self.wageBudget = wageBudget
        self.currentWageBill = currentWageBill
        self.balance = balance
        self.tvIncome = tvIncome
        self.matchdayIncome = matchdayIncome
        self.sponsorshipIncome = sponsorshipIncome
        self.merchandiseIncome = merchandiseIncome
        self.averageTicketPrice = averageTicketPrice
        self.averageAttendancePct = averageAttendancePct
        self.stadiumCapacity = stadiumCapacity
    }

    public var weeklyWageSurplus: Int {
        return wageBudget - currentWageBill
    }

    public var isHealthy: Bool {
        return balance >= 0
    }

    public var weeklySponsorshipShare: Int {
        return sponsorshipIncome / 52
    }

    public var weeklyTvShare: Int {
        return tvIncome / 52
    }

    public var weeklyMerchandiseShare: Int {
        return merchandiseIncome / 52
    }

    /// Expected attendance for a home fixture, influenced by the club's pull
    /// (attendance %) and the calibre of the opposition.
    public func expectedAttendance(opponentReputation: Int) -> Int {
        // A marquee opponent draws a fuller house; a minnow leaves empty seats.
        let glamour = Double(opponentReputation) / 80.0
        let pct = min(1.0, max(0.25, averageAttendancePct * (0.88 + glamour * 0.24) * pricingDemand))
        // Season ticket holders come whoever the visitors are.
        return min(stadiumCapacity, max(seasonTicketsSold ?? 0, Int(Double(stadiumCapacity) * pct)))
    }

    // MARK: Season tickets

    /// A season ticket: 19 home games at 15% off the usual match price,
    /// moved by the manager's season ticket pricing.
    public var seasonTicketPrice: Int {
        Int(Double(averageTicketPrice) * 19 * 0.85 * seasonTicketPricing)
    }

    /// How the season ticket price moves sales: every 10% dearer sells
    /// about 8% fewer, every 10% cheaper about 8% more.
    public var seasonTicketDemand: Double {
        max(0.4, min(1.3, 1 - 0.8 * (seasonTicketPricing - 1)))
    }

    /// Season tickets the club would sell at this price: just over half
    /// the usual crowd at the usual price, never more than 85% of the seats.
    public var expectedSeasonTickets: Int {
        let usual = Double(stadiumCapacity) * min(1.0, max(0.35, averageAttendancePct * 1.06))
        return Int(min(Double(stadiumCapacity) * 0.85, usual * 0.55 * seasonTicketDemand))
    }

    /// Sells next season's tickets (each summer): returns the money taken.
    @discardableResult
    public mutating func sellSeasonTickets() -> Int {
        let sold = expectedSeasonTickets
        seasonTicketsSold = sold
        let revenue = sold * seasonTicketPrice
        balance += revenue
        return revenue
    }

    /// How the ticket price moves demand: every 10% dearer loses about 6.5%
    /// of the crowd, every 10% cheaper brings that many more (up to a full
    /// ground).
    public var pricingDemand: Double {
        max(0.55, min(1.25, 1 - 0.65 * (ticketPricing - 1)))
    }

    /// The ticket price fans pay after the manager's pricing.
    public var effectiveTicketPrice: Int {
        Int((Double(averageTicketPrice) * ticketPricing).rounded())
    }

    /// Gate receipts for a single home match (tickets + matchday hospitality).
    /// `matchdayIncome` is the club's calibrated average per home game, so the
    /// gate swings around it with the size of the crowd the visitors draw.
    /// (Pricing every seat from capacity used to pay clubs two to four times
    /// their real matchday income, and balances ballooned season after season.)
    public func matchdayRevenue(opponentReputation: Int) -> Int {
        // The usual crowd at the usual price; the gate moves with the crowd
        // actually drawn and with what each of them paid.
        let usualPct = min(1.0, max(0.35, averageAttendancePct * (0.88 + 0.75 * 0.24)))
        let typical = max(1, Double(stadiumCapacity) * usualPct)
        let crowd = Double(expectedAttendance(opponentReputation: opponentReputation))
        let gate = Double(matchdayIncome) * crowd / typical * ticketPricing
        // Season ticket holders paid in the summer: only the rest pay on the day.
        let payingShare = max(0.1, 1 - Double(seasonTicketsSold ?? 0) / max(1, crowd))
        return Int(gate * payingShare)
    }

    /// Processes weekly financial ledger: payroll debits and steady
    /// sponsorship/TV/merchandise credits, plus a specific home-game gate.
    public mutating func processWeeklyCashFlow(
        isHomeMatchThisWeek: Bool = false,
        gateReceipts: Int = 0
    ) {
        // Central TV money comes in monthly instalments (`payDueCentralInstalments`).
        var weeklyIncome = weeklySponsorshipShare + weeklyMerchandiseShare
        if isHomeMatchThisWeek {
            weeklyIncome += (gateReceipts > 0 ? gateReceipts : matchdayIncome)
        }
        let weeklyExpense = currentWageBill + weeklyOperatingCosts
        balance += (weeklyIncome - weeklyExpense)
    }

    /// Non-wage running costs: staff, stadium operations, travel, academy,
    /// administration: a fifth of turnover. (A third, with wages at the
    /// budget, left every club losing money week after week.)
    public var weeklyOperatingCosts: Int {
        let annualTurnover = tvIncome + sponsorshipIncome + merchandiseIncome + matchdayIncome * 19
        return Int(Double(annualTurnover) * 0.20 / 52.0)
    }

    /// Treasury top-up between seasons: boards reinvest a share of the balance
    /// into a fresh transfer kitty sized by club stature.
    /// New-season transfer kitty: a quarter of central and commercial income
    /// or 30% of cash in hand, whichever is larger, but never more than the
    /// club actually has. (This used to top the bank balance up for free
    /// every summer, inflating the economy and bailing out indebted clubs.)
    public mutating func rolloverForNewSeason(reputation: Int) {
        let fromIncome = Int(Double(tvIncome + sponsorshipIncome) * 0.25)
        let fromCash = max(0, balance) * 3 / 10
        let kitty = max(transferBudget, fromIncome, fromCash)
        // Ten weeks of wages stay in the bank, so spending the whole kitty
        // never leaves the club unable to pay its players.
        let cushion = currentWageBill * 10
        transferBudget = max(0, min(kitty, balance - cushion))
    }

    // MARK: - Realistic baseline from club stature
    //
    // The shipped dataset has no financial metadata, so money comes from the
    // division's real economics (`LeagueEconomy`) and the club's reputation
    // within it: a Premier League club banks over £100m of central money
    // before selling a ticket; Manchester City turn over about £700m, a
    // League Two club about £5m.

    /// Typical annual turnover for a club of this stature in this division,
    /// before merit and prize money.
    public static func annualTurnover(reputation: Int, tier: LeagueTier, capacity: Int) -> Int {
        LeagueEconomy.of(tier).turnover(reputation: reputation)
    }

    public static func baseTransferBudget(reputation: Int, tier: LeagueTier, capacity: Int) -> Int {
        let turnover = annualTurnover(reputation: reputation, tier: tier, capacity: capacity)
        // Boards typically release roughly a quarter of turnover for transfers.
        return max(150_000, Int(Double(turnover) * 0.25))
    }

    /// Wages as a share of turnover that a board will sign off. Running
    /// costs take another 20%, so a club paying this much still keeps 12%
    /// to 28% of its income for fees. (The old shares, 68% to 90%, with 33%
    /// running costs, had every club losing money before it signed anyone.)
    static func wageShare(for tier: LeagueTier) -> Double {
        switch (tier.country, tier.level) {
        case (.england, 1): return 0.6
        case (.england, 2): return 0.68
        case (.england, _): return 0.64
        case (.germany, 1): return 0.52
        case (.spain, 1): return 0.56
        case (.france, _): return 0.62
        default: return 0.6
        }
    }

    /// The weekly wage bill this club can carry and still break even after
    /// running costs and a typical season of transfer spending.
    public static func sustainableWageBudget(tier: LeagueTier, reputation: Int, capacity: Int) -> Int {
        let turnover = annualTurnover(reputation: reputation, tier: tier, capacity: capacity)
        return max(6_000, Int(Double(turnover) * wageShare(for: tier)) / 52)
    }

    public static func defaultFor(tier: LeagueTier, reputation: Int = 70, capacity: Int = 25_000) -> ClubFinances {
        let economy = LeagueEconomy.of(tier)
        let turnover = annualTurnover(reputation: reputation, tier: tier, capacity: capacity)

        // Central money arrives through the season; merit at the end of it.
        // What is left of a typical turnover is the club's own: matchday,
        // sponsorship and merchandise. A bigger stadium takes a bigger share.
        let tv = economy.centralIncome(reputation: reputation)
        let clubs = max(2, tier.clubCount)
        let typicalMerit = economy.merit(position: clubs / 2, of: clubs)
        let own = max(Int(Double(turnover) * 0.15), turnover - tv - typicalMerit)
        let cap = Double(max(1_000, capacity))
        let matchdayShare = min(0.42, max(0.12, cap / (cap + 45_000)))
        let matchdayAnnual = Int(Double(own) * matchdayShare)
        let commercial = Int(Double(own - matchdayAnnual) * 0.78)
        let merchandise = own - matchdayAnnual - commercial

        // Ticket pricing and attendance scale with stature.
        let rep = max(20, min(95, reputation))
        // Top-flight prices run from about £20 to £60; below that, roughly £15
        // to £35, in line with real ticketing.
        let ticketPrice = tier.level == 1
            ? max(20, Int(20.0 + Double(rep - 20) * 0.55))
            : max(12, Int(12.0 + Double(rep - 20) * 0.4))
        let attendancePct = min(0.98, 0.55 + Double(rep - 20) / 120.0)
        let gamesPerSeason = 19
        let perGameMatchday = max(20_000, matchdayAnnual / gamesPerSeason)

        let wageBudgetAnnual = Int(Double(turnover) * wageShare(for: tier))
        let wageBudget = max(6_000, wageBudgetAnnual / 52)
        let currentWageBill = Int(Double(wageBudget) * 0.72)
        let transferBudget = baseTransferBudget(reputation: reputation, tier: tier, capacity: capacity)
        let balance = Int(Double(turnover) * 0.4)

        return ClubFinances(
            transferBudget: transferBudget,
            wageBudget: wageBudget,
            currentWageBill: currentWageBill,
            balance: balance,
            tvIncome: tv,
            matchdayIncome: perGameMatchday,
            sponsorshipIncome: commercial,
            merchandiseIncome: merchandise,
            averageTicketPrice: ticketPrice,
            averageAttendancePct: attendancePct,
            stadiumCapacity: capacity
        )
    }

    /// Tolerant decode so saves from earlier versions (no ticket fields) still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        transferBudget = try c.decode(Int.self, forKey: .transferBudget)
        wageBudget = try c.decode(Int.self, forKey: .wageBudget)
        currentWageBill = try c.decode(Int.self, forKey: .currentWageBill)
        balance = try c.decode(Int.self, forKey: .balance)
        tvIncome = try c.decode(Int.self, forKey: .tvIncome)
        matchdayIncome = try c.decode(Int.self, forKey: .matchdayIncome)
        sponsorshipIncome = try c.decode(Int.self, forKey: .sponsorshipIncome)
        merchandiseIncome = try c.decode(Int.self, forKey: .merchandiseIncome)
        averageTicketPrice = try c.decodeIfPresent(Int.self, forKey: .averageTicketPrice) ?? 30
        averageAttendancePct = try c.decodeIfPresent(Double.self, forKey: .averageAttendancePct) ?? 0.8
        stadiumCapacity = try c.decodeIfPresent(Int.self, forKey: .stadiumCapacity) ?? 20_000
        parachutePayments = try c.decodeIfPresent([Int].self, forKey: .parachutePayments) ?? []
        ticketPricing = try c.decodeIfPresent(Double.self, forKey: .ticketPricing) ?? 1.0
        seasonTicketPricing = try c.decodeIfPresent(Double.self, forKey: .seasonTicketPricing) ?? 1.0
        seasonTicketsSold = try c.decodeIfPresent(Int.self, forKey: .seasonTicketsSold)
    }
}

// MARK: - Staff Member

/// Someone the club could appoint to its backroom staff.
public struct StaffCandidate: Identifiable, Hashable {
    public let id: String
    public let name: String
    public let role: StaffRole
    public let quality: Int
    public let wage: Int
    public let fee: Int
    public let age: Int
    public let specialty: String

    static func specialties(for role: StaffRole) -> [String] {
        switch role {
        case .assistantManager: return ["Tactician", "Man-manager", "Motivator", "Opposition analyst", "Disciplinarian", "Former club captain"]
        case .coach: return ["Attacking coach", "Defensive coach", "Set-piece specialist", "Goalkeeping coach", "Fitness coach", "Technical coach"]
        case .scout: return ["Domestic leagues", "South America", "Youth talent", "Data analyst", "Lower leagues", "Europe-wide network"]
        case .physio: return ["Injury prevention", "Rehabilitation", "Sports scientist", "Nutritionist", "Recovery specialist"]
        case .youthCoach: return ["Academy builder", "Talent spotter", "Coach educator", "Local schools network", "Pathway planner"]
        }
    }
}

public struct StaffMember: Codable, Identifiable, Hashable {
    public let id: UUID
    public var name: String
    public var role: StaffRole
    public var quality: Int     // 1 to 5 Stars
    public var wage: Int        // Weekly wage in GBP
    
    public init(
        id: UUID = UUID(),
        name: String,
        role: StaffRole,
        quality: Int,
        wage: Int
    ) {
        self.id = id
        self.name = name
        self.role = role
        self.quality = max(1, min(5, quality))
        self.wage = wage
    }
    
    public static func defaultStaffFor(tier: LeagueTier) -> [StaffMember] {
        let baseQuality: Int
        let baseWage: Int
        
        switch tier.level {
        case 1: baseQuality = 4; baseWage = 7_000
        case 2: baseQuality = 3; baseWage = 3_000
        case 3: baseQuality = 2; baseWage = 1_200
        default: baseQuality = 2; baseWage = 600
        }
        
        // Every club gets its own people, of varying ability.
        func member(_ role: StaffRole, _ wageOffset: Int) -> StaffMember {
            let quality = max(1, min(5, baseQuality + Int.random(in: -1...1)))
            let wage = max(200, baseWage - wageOffset + (quality - baseQuality) * baseWage / 5)
            return StaffMember(name: Club.randomStaffName(role: role, country: tier.country), role: role,
                               quality: quality, wage: wage)
        }
        return [
            member(.assistantManager, 0),
            member(.coach, 100),
            member(.scout, 200),
            member(.physio, 150),
            member(.youthCoach, 200)
        ]
    }
}

// MARK: - Tactics

public struct Tactics: Codable, Hashable {
    public var formation: FormationPreset
    public var mentality: Mentality
    public var pressing: PressingIntensity
    public var tempo: Tempo
    public var width: Width
    public var passingStyle: PassingStyle
    
    public var startingXI: [UUID]     // Array of 11 Player IDs
    public var substitutes: [UUID]    // Array of up to 7 Player IDs
    
    // Set Piece Taker Assignments
    public var cornerTaker: UUID?
    public var freeKickTaker: UUID?
    public var penaltyTaker: UUID?
    public var captain: UUID?
    /// Wears the armband when the captain is out of the side.
    public var viceCaptain: UUID?
    /// The captain while his vice-captain is standing in for him.
    public var regularCaptain: UUID?
    
    public init(
        formation: FormationPreset = .f442,
        mentality: Mentality = .balanced,
        pressing: PressingIntensity = .medium,
        tempo: Tempo = .normal,
        width: Width = .normal,
        passingStyle: PassingStyle = .mixed,
        startingXI: [UUID] = [],
        substitutes: [UUID] = [],
        cornerTaker: UUID? = nil,
        freeKickTaker: UUID? = nil,
        penaltyTaker: UUID? = nil,
        captain: UUID? = nil
    ) {
        self.formation = formation
        self.mentality = mentality
        self.pressing = pressing
        self.tempo = tempo
        self.width = width
        self.passingStyle = passingStyle
        self.startingXI = startingXI
        self.substitutes = substitutes
        self.cornerTaker = cornerTaker
        self.freeKickTaker = freeKickTaker
        self.penaltyTaker = penaltyTaker
        self.captain = captain
    }
    
    public static var defaultTactics: Tactics {
        return Tactics(
            formation: .f442,
            mentality: .balanced,
            pressing: .medium,
            tempo: .normal,
            width: .normal,
            passingStyle: .mixed
        )
    }
}
