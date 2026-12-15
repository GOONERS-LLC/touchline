//
//  CareerExtras.swift
//  Touchline
//
//  Save data for the newer career features, kept in one place. Every field
//  is read with a default, so a save from before a feature existed loads
//  with that feature simply empty.
//

import Foundation

/// One of the manager's three saved tactics: the formation and the five team
/// instructions. The eleven and the set-piece takers are left alone, so a
/// slot can be used at any time, including during a match.
public struct TacticSlot: Codable, Hashable {
    public var name: String
    public var formation: FormationPreset
    public var mentality: Mentality
    public var pressing: PressingIntensity
    public var tempo: Tempo
    public var width: Width
    public var passingStyle: PassingStyle

    public init(name: String, tactics: Tactics) {
        self.name = name
        formation = tactics.formation
        mentality = tactics.mentality
        pressing = tactics.pressing
        tempo = tactics.tempo
        width = tactics.width
        passingStyle = tactics.passingStyle
    }

    public func apply(to tactics: inout Tactics) {
        tactics.formation = formation
        tactics.mentality = mentality
        tactics.pressing = pressing
        tactics.tempo = tempo
        tactics.width = width
        tactics.passingStyle = passingStyle
    }

    public func matches(_ tactics: Tactics) -> Bool {
        formation == tactics.formation && mentality == tactics.mentality && pressing == tactics.pressing
            && tempo == tactics.tempo && width == tactics.width && passingStyle == tactics.passingStyle
    }
}

/// An order for one match: `markerId` follows `targetId` everywhere.
public struct MarkingOrder: Codable, Hashable {
    public var fixtureId: UUID
    public var markerId: UUID
    public var targetId: UUID
}

/// What came of the comment made about the rival manager before a match.
public struct MindGameResult: Codable, Hashable {
    public var fixtureId: UUID
    /// Multiplies the opponent's level: below 1 it worked, above 1 it backfired.
    public var opponentFactor: Double
    public var message: String
}

public struct CareerExtras: Codable {
    /// Always three places; nil is an empty slot.
    public var tacticSlots: [TacticSlot?] = [nil, nil, nil]
    public var marking: MarkingOrder?
    public var mindGame: MindGameResult?

    /// Players a scout has seen: their potential is known exactly.
    public var watchedPlayers: Set<UUID> = []
    public var scoutTrips: [ScoutTrip] = []
    public var scoutReports: [ScoutReport] = []
    public var rumours: [TransferRumour] = []
    public var rivalBids: [RivalBid] = []
    /// Talks in which a rival has already had his chance to step in.
    public var contestedOffers: Set<UUID> = []
    public var decisions: [CareerDecision] = []
    /// How likely a player is to have another late night: 0 never, 1 maybe, 3 likely.
    public var trouble: [UUID: Int] = [:]
    /// One team meeting per bad run.
    public var meetingHeld: Bool = false
    public var preContracts: [PreContract] = []
    public var buyBacks: [BuyBackClause] = []
    /// Offers for young players on which a buy-back clause was asked for.
    public var buyBackWanted: Set<UUID> = []
    public var mentoring: [MentorPair] = []
    /// Monday to Friday; empty leaves it to the coaches.
    public var trainingWeek: [TrainingDay] = []
    /// Skills days since the last monthly report.
    public var skillDays: Int = 0
    public var youthCup: YouthCup? = nil
    public var youthCupWins: [String] = []
    public var retired: [RetiredPlayer] = []
    public var testimonials: Set<UUID> = []
    public var tributes: [ClubTribute] = []
    public var charitySeason: String = ""
    public var monthlyAwards: [MonthlyAward] = []
    public var badges: Int = 0
    public var course: CoachingCourse? = nil
    public var againstClubs: [String: HeadToHead] = [:]
    public var againstManagers: [String: HeadToHead] = [:]
    public var challenge: ChallengeState? = nil
    /// Autosave only, and a match once started counts.
    public var ironman: Bool = false
    public var matchUnderway: UUID? = nil
    /// Games played before the app counted them per club have been added once.
    public var clubGamesSeeded: Bool = false
    /// Days of rest already given in the current week, between a weekend match
    /// and a midweek European tie. The week's own recovery leaves them out.
    public var restDaysTaken: Int = 0
    /// The world was built from a datapack, which decides its own leagues.
    public var worldFromDatapack: Bool = false
    /// How the managed nation's federation rates its coach, 0 to 100.
    public var federationTrust: Int = 60
    /// The user has picked his nation's squad himself.
    public var nationalSquadChosen: Bool = false
    /// National-team players who were at a club in the game when called up,
    /// so one who has since left every club is known to have retired.
    public var calledUpFromClubs: Set<UUID> = []

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case tacticSlots, marking, mindGame
        case watchedPlayers
        case scoutTrips
        case scoutReports
        case rumours
        case rivalBids
        case contestedOffers
        case decisions
        case trouble
        case meetingHeld
        case preContracts
        case buyBacks
        case buyBackWanted
        case mentoring
        case trainingWeek
        case skillDays
        case youthCup
        case youthCupWins
        case retired
        case testimonials
        case tributes
        case charitySeason
        case monthlyAwards
        case badges
        case course
        case againstClubs
        case againstManagers
        case challenge
        case ironman
        case matchUnderway
        case clubGamesSeeded, restDaysTaken, worldFromDatapack, federationTrust, nationalSquadChosen, calledUpFromClubs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // One unreadable part never costs the player the whole career.
        func read<T: Decodable>(_ type: T.Type, _ key: CodingKeys) -> T? {
            (try? c.decodeIfPresent(type, forKey: key)) ?? nil
        }
        var slots = read([TacticSlot?].self, .tacticSlots) ?? []
        while slots.count < 3 { slots.append(nil) }
        tacticSlots = Array(slots.prefix(3))
        marking = read(MarkingOrder.self, .marking)
        mindGame = read(MindGameResult.self, .mindGame)
        watchedPlayers = read(Set<UUID>.self, .watchedPlayers) ?? []
        scoutTrips = read([ScoutTrip].self, .scoutTrips) ?? []
        scoutReports = read([ScoutReport].self, .scoutReports) ?? []
        rumours = read([TransferRumour].self, .rumours) ?? []
        rivalBids = read([RivalBid].self, .rivalBids) ?? []
        contestedOffers = read(Set<UUID>.self, .contestedOffers) ?? []
        decisions = read([CareerDecision].self, .decisions) ?? []
        trouble = read([UUID: Int].self, .trouble) ?? [:]
        meetingHeld = read(Bool.self, .meetingHeld) ?? false
        preContracts = read([PreContract].self, .preContracts) ?? []
        buyBacks = read([BuyBackClause].self, .buyBacks) ?? []
        buyBackWanted = read(Set<UUID>.self, .buyBackWanted) ?? []
        mentoring = read([MentorPair].self, .mentoring) ?? []
        trainingWeek = read([TrainingDay].self, .trainingWeek) ?? []
        skillDays = read(Int.self, .skillDays) ?? 0
        youthCup = read(YouthCup.self, .youthCup)
        youthCupWins = read([String].self, .youthCupWins) ?? []
        retired = read([RetiredPlayer].self, .retired) ?? []
        testimonials = read(Set<UUID>.self, .testimonials) ?? []
        tributes = read([ClubTribute].self, .tributes) ?? []
        charitySeason = read(String.self, .charitySeason) ?? ""
        monthlyAwards = read([MonthlyAward].self, .monthlyAwards) ?? []
        badges = read(Int.self, .badges) ?? 0
        course = read(CoachingCourse.self, .course)
        againstClubs = read([String: HeadToHead].self, .againstClubs) ?? [:]
        againstManagers = read([String: HeadToHead].self, .againstManagers) ?? [:]
        challenge = read(ChallengeState.self, .challenge)
        ironman = read(Bool.self, .ironman) ?? false
        matchUnderway = read(UUID.self, .matchUnderway)
        clubGamesSeeded = read(Bool.self, .clubGamesSeeded) ?? false
        restDaysTaken = read(Int.self, .restDaysTaken) ?? 0
        worldFromDatapack = read(Bool.self, .worldFromDatapack) ?? false
        federationTrust = read(Int.self, .federationTrust) ?? 60
        nationalSquadChosen = read(Bool.self, .nationalSquadChosen) ?? false
        calledUpFromClubs = read(Set<UUID>.self, .calledUpFromClubs) ?? []
    }
}
