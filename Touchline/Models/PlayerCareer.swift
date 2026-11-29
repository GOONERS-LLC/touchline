//
//  PlayerCareer.swift
//  Touchline
//
//  Player Career: the user is one footballer in the shared world. The
//  types here are what a player career keeps: the player's development,
//  his standing with the manager, offers on the table, every match and
//  every season he has played.
//

import Foundation

// MARK: - Attributes

/// The four kinds of attribute, as the attribute screen groups them.
public enum CareerAttributeGroup: String, CaseIterable, Identifiable {
    case technical = "Technical"
    case physical = "Physical"
    case mental = "Mental"
    case goalkeeping = "Goalkeeping"

    public var id: String { rawValue }
}

/// One attribute by name, so training progress can be saved per attribute.
public struct CareerAttribute: Identifiable {
    public let key: String
    public let label: String
    public let group: CareerAttributeGroup
    public let path: WritableKeyPath<PlayerAttributes, Int>

    public var id: String { key }

    public static let all: [CareerAttribute] = [
        CareerAttribute(key: "shooting", label: "Finishing", group: .technical, path: \.shooting),
        CareerAttribute(key: "longShots", label: "Long Shots", group: .technical, path: \.longShots),
        CareerAttribute(key: "passing", label: "Passing", group: .technical, path: \.passing),
        CareerAttribute(key: "crossing", label: "Crossing", group: .technical, path: \.crossing),
        CareerAttribute(key: "dribbling", label: "Dribbling", group: .technical, path: \.dribbling),
        CareerAttribute(key: "firstTouch", label: "First Touch", group: .technical, path: \.firstTouch),
        CareerAttribute(key: "heading", label: "Heading", group: .technical, path: \.heading),
        CareerAttribute(key: "tackling", label: "Tackling", group: .technical, path: \.tackling),
        CareerAttribute(key: "marking", label: "Marking", group: .technical, path: \.marking),
        CareerAttribute(key: "freeKicks", label: "Free Kicks", group: .technical, path: \.freeKicks),
        CareerAttribute(key: "penalties", label: "Penalties", group: .technical, path: \.penalties),
        CareerAttribute(key: "pace", label: "Pace", group: .physical, path: \.pace),
        CareerAttribute(key: "agility", label: "Agility", group: .physical, path: \.agility),
        CareerAttribute(key: "balance", label: "Balance", group: .physical, path: \.balance),
        CareerAttribute(key: "stamina", label: "Stamina", group: .physical, path: \.stamina),
        CareerAttribute(key: "strength", label: "Strength", group: .physical, path: \.strength),
        CareerAttribute(key: "jumping", label: "Jumping", group: .physical, path: \.jumping),
        CareerAttribute(key: "vision", label: "Vision", group: .mental, path: \.vision),
        CareerAttribute(key: "composure", label: "Composure", group: .mental, path: \.composure),
        CareerAttribute(key: "decisions", label: "Decisions", group: .mental, path: \.decisions),
        CareerAttribute(key: "positioning", label: "Positioning", group: .mental, path: \.positioning),
        CareerAttribute(key: "offTheBall", label: "Off the Ball", group: .mental, path: \.offTheBall),
        CareerAttribute(key: "concentration", label: "Concentration", group: .mental, path: \.concentration),
        CareerAttribute(key: "workRate", label: "Work Rate", group: .mental, path: \.workRate),
        CareerAttribute(key: "teamwork", label: "Teamwork", group: .mental, path: \.teamwork),
        CareerAttribute(key: "aggression", label: "Aggression", group: .mental, path: \.aggression),
        CareerAttribute(key: "leadership", label: "Leadership", group: .mental, path: \.leadership),
        CareerAttribute(key: "reflexes", label: "Reflexes", group: .goalkeeping, path: \.reflexes),
        CareerAttribute(key: "handling", label: "Handling", group: .goalkeeping, path: \.handling),
        CareerAttribute(key: "gkPositioning", label: "Keeper Positioning", group: .goalkeeping, path: \.gkPositioning),
        CareerAttribute(key: "oneOnOnes", label: "One on Ones", group: .goalkeeping, path: \.oneOnOnes),
        CareerAttribute(key: "kicking", label: "Kicking", group: .goalkeeping, path: \.kicking),
        CareerAttribute(key: "commandOfArea", label: "Command of Area", group: .goalkeeping, path: \.commandOfArea)
    ]

    public static func named(_ key: String) -> CareerAttribute? {
        all.first { $0.key == key }
    }

    /// The attributes that matter most in a position (they grow from match
    /// experience, and the attribute screen lists them first).
    public static func keyAttributes(for position: Position) -> [String] {
        switch position {
        case .GK: return ["reflexes", "handling", "gkPositioning", "oneOnOnes", "commandOfArea", "kicking"]
        case .CB: return ["tackling", "marking", "heading", "strength", "positioning", "jumping"]
        case .LB, .RB: return ["pace", "stamina", "tackling", "crossing", "marking", "positioning"]
        case .LWB, .RWB: return ["pace", "stamina", "crossing", "dribbling", "tackling", "workRate"]
        case .CDM: return ["tackling", "positioning", "passing", "stamina", "marking", "strength"]
        case .CM: return ["passing", "vision", "stamina", "firstTouch", "dribbling", "decisions"]
        case .CAM: return ["vision", "passing", "dribbling", "shooting", "firstTouch", "composure"]
        case .LM, .RM: return ["pace", "crossing", "dribbling", "stamina", "passing", "workRate"]
        case .LW, .RW: return ["pace", "dribbling", "crossing", "shooting", "agility", "firstTouch"]
        case .ST: return ["shooting", "composure", "heading", "offTheBall", "pace", "strength"]
        case .CF: return ["shooting", "dribbling", "firstTouch", "passing", "vision", "composure"]
        }
    }
}

// MARK: - Training

/// What the player works on between matches.
public enum CareerTrainingFocus: String, Codable, CaseIterable, Identifiable {
    case finishing, passing, dribbling, crossing, speed, power, defending, aerial, setPieces, mentality, goalkeeping, recovery

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .finishing: return "Finishing"
        case .passing: return "Passing & Vision"
        case .dribbling: return "Dribbling & Control"
        case .crossing: return "Crossing & Delivery"
        case .speed: return "Speed & Agility"
        case .power: return "Strength & Stamina"
        case .defending: return "Defending"
        case .aerial: return "Heading & Aerial Duels"
        case .setPieces: return "Set Pieces"
        case .mentality: return "Game Intelligence"
        case .goalkeeping: return "Goalkeeping"
        case .recovery: return "Recovery & Rest"
        }
    }

    public var attributeKeys: [String] {
        switch self {
        case .finishing: return ["shooting", "composure", "longShots", "offTheBall"]
        case .passing: return ["passing", "vision", "firstTouch", "teamwork"]
        case .dribbling: return ["dribbling", "firstTouch", "agility", "balance"]
        case .crossing: return ["crossing", "passing", "vision"]
        case .speed: return ["pace", "agility", "balance"]
        case .power: return ["strength", "stamina", "jumping"]
        case .defending: return ["tackling", "marking", "positioning", "concentration"]
        case .aerial: return ["heading", "jumping", "strength"]
        case .setPieces: return ["freeKicks", "penalties", "crossing", "longShots"]
        case .mentality: return ["decisions", "composure", "concentration", "leadership"]
        case .goalkeeping: return ["reflexes", "handling", "gkPositioning", "oneOnOnes", "kicking", "commandOfArea"]
        case .recovery: return []
        }
    }

    public var summary: String {
        switch self {
        case .recovery:
            return "No development work. You rest, recover match fitness and clear knocks."
        default:
            let labels = attributeKeys.compactMap { CareerAttribute.named($0)?.label }
            return "Works on " + labels.joined(separator: ", ") + "."
        }
    }

    /// The focuses that suit a position, listed first in the picker.
    public static func suggested(for position: Position) -> [CareerTrainingFocus] {
        switch position.category {
        case .goalkeeper: return [.goalkeeping, .aerial, .mentality]
        case .defender: return position.isWide ? [.defending, .speed, .crossing] : [.defending, .aerial, .power]
        case .midfielder: return position == .CDM ? [.defending, .passing, .power]
            : (position.isWide ? [.crossing, .dribbling, .speed] : [.passing, .dribbling, .mentality])
        case .forward: return position.isWide ? [.dribbling, .speed, .finishing] : [.finishing, .aerial, .speed]
        }
    }
}

/// How hard the player trains this week.
public enum CareerTrainingIntensity: String, Codable, CaseIterable, Identifiable {
    case light, normal, hard

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .light: return "Light"
        case .normal: return "Normal"
        case .hard: return "Hard"
        }
    }

    /// Development made, relative to a normal week.
    public var growth: Double {
        switch self {
        case .light: return 0.6
        case .normal: return 1.0
        case .hard: return 1.45
        }
    }

    /// Match fitness gained (or lost) over the week, on top of normal recovery.
    public var fitnessChange: Double {
        switch self {
        case .light: return 4
        case .normal: return -2
        case .hard: return -8
        }
    }

    /// Chance of picking up a training injury in a week.
    public var injuryRisk: Double {
        switch self {
        case .light: return 0.002
        case .normal: return 0.006
        case .hard: return 0.03
        }
    }

    public var summary: String {
        switch self {
        case .light: return "Slower progress, fresher legs. The manager notices if you coast for long."
        case .normal: return "Steady progress at little risk."
        case .hard: return "Faster progress and the manager likes the attitude, but you tire and risk injury."
        }
    }
}

// MARK: - Squad role

/// Where the player stands in the manager's plans.
public enum CareerSquadRole: String, Codable, CaseIterable, Identifiable {
    case keyPlayer = "Key Player"
    case firstTeam = "First Team Regular"
    case rotation = "Rotation"
    case substitute = "Substitute"
    case prospect = "Prospect"
    case surplus = "Surplus to Requirements"

    public var id: String { rawValue }

    public var summary: String {
        switch self {
        case .keyPlayer: return "The side is built around you. You start whenever you are fit."
        case .firstTeam: return "You start most matches when fit and in form."
        case .rotation: return "You share a place and start some matches."
        case .substitute: return "You are on the bench and come on now and then."
        case .prospect: return "A young player the club is developing. Minutes are rare; a loan may help."
        case .surplus: return "The manager does not count on you. Moving on may be best."
        }
    }

    /// Wage paid for this role, relative to the market rate for his ability.
    public var wageFactor: Double {
        switch self {
        case .keyPlayer: return 1.3
        case .firstTeam: return 1.1
        case .rotation: return 1.0
        case .substitute: return 0.9
        case .prospect: return 0.8
        case .surplus: return 0.75
        }
    }

    /// Higher is more important.
    public var rank: Int {
        switch self {
        case .keyPlayer: return 5
        case .firstTeam: return 4
        case .rotation: return 3
        case .substitute: return 2
        case .prospect: return 1
        case .surplus: return 0
        }
    }
}

// MARK: - Offers

/// A move or a contract waiting for the player's answer.
public struct CareerOffer: Codable, Hashable, Identifiable {
    public enum Kind: String, Codable {
        case transfer, loan, renewal
    }

    public var id: UUID
    public var kind: Kind
    public var clubId: UUID
    public var clubName: String
    public var leagueName: String
    /// The fee the clubs have agreed (0 for a free transfer or a loan).
    public var fee: Int
    /// Weekly wage on offer.
    public var wage: Int
    /// Contract length (the length of a loan is always the season).
    public var years: Int
    public var role: CareerSquadRole
    /// The last day the offer stands.
    public var expires: String
    public var note: String
    /// The player has already asked for more once.
    public var counterAsked: Bool

    public init(kind: Kind, clubId: UUID, clubName: String, leagueName: String, fee: Int, wage: Int, years: Int,
                role: CareerSquadRole, expires: String, note: String) {
        self.id = UUID()
        self.kind = kind
        self.clubId = clubId
        self.clubName = clubName
        self.leagueName = leagueName
        self.fee = fee
        self.wage = wage
        self.years = years
        self.role = role
        self.expires = expires
        self.note = note
        self.counterAsked = false
    }

    public var title: String {
        switch kind {
        case .transfer: return fee > 0 ? "Transfer to \(clubName)" : "Free transfer to \(clubName)"
        case .loan: return "Loan to \(clubName)"
        case .renewal: return "New contract at \(clubName)"
        }
    }
}

// MARK: - Matches and seasons

/// One part of a match rating, for the post-match breakdown.
public struct CareerRatingPart: Codable, Hashable {
    public var label: String
    public var value: Double

    public init(label: String, value: Double) {
        self.label = label
        self.value = value
    }
}

/// One of the club's matches this season, from the player's point of view.
public struct CareerMatchLog: Codable, Hashable, Identifiable {
    /// The fixture's id.
    public var id: UUID
    public var date: String
    public var competition: String
    public var opponentName: String
    public var wasHome: Bool
    public var goalsFor: Int
    public var goalsAgainst: Int
    /// Played some part (started or came on).
    public var played: Bool
    public var started: Bool
    public var onBench: Bool
    public var minutes: Int
    public var rating: Double
    public var goals: Int
    public var assists: Int
    public var yellow: Bool
    public var red: Bool
    public var motm: Bool
    public var keyMoments: [String]
    public var breakdown: [CareerRatingPart]
    public var managerVerdict: String
    public var trustChange: Int

    public var outcomeLetter: String {
        goalsFor > goalsAgainst ? "W" : (goalsFor < goalsAgainst ? "L" : "D")
    }

    public var scoreText: String { "\(goalsFor)-\(goalsAgainst)" }
}

/// One finished season of the career.
public struct CareerSeasonLine: Codable, Hashable, Identifiable {
    public var id: String { season + club }
    public var season: String
    public var club: String
    public var league: String
    public var age: Int
    public var appearances: Int
    public var starts: Int
    public var goals: Int
    public var assists: Int
    public var averageRating: Double
    public var motm: Int
    public var cleanSheets: Int
    public var overall: Int
    public var potential: Int
    public var caps: Int
    public var onLoan: Bool
    public var role: String
    public var awards: [String]
}

/// The season's numbers before the latest match, so each match's own
/// figures can be worked out.
public struct CareerStatsBaseline: Codable, Hashable {
    public var appearances = 0
    public var minutes = 0
    public var goals = 0
    public var assists = 0
    public var yellows = 0
    public var reds = 0
    public var motm = 0
    public var wasInjured = false

    public init() {}
}

// MARK: - Career state

/// Everything a player career keeps. The player himself lives in his
/// club's squad like any other player; this holds the career around him.
public struct PlayerCareerState: Codable, Hashable {
    public var playerId: UUID
    public var agentName: String
    public var startSeason: String
    public var startAge: Int
    public var startOverall: Int
    public var startAttributes: PlayerAttributes
    public var seasonStartOverall: Int
    public var seasonStartAttributes: PlayerAttributes
    public var seasonStartPotential: Int
    /// The manager's trust in him, 0 to 100.
    public var trust: Int
    public var trainingFocus: CareerTrainingFocus
    public var trainingIntensity: CareerTrainingIntensity
    /// Part-points of training toward each attribute's next point.
    public var trainingProgress: [String: Double]
    public var lastTrainingDate: String
    public var lastTrainingReport: String?
    /// Attribute points gained this season, by attribute key.
    public var seasonGains: [String: Int]
    public var matchLog: [CareerMatchLog]
    public var seasons: [CareerSeasonLine]
    public var offers: [CareerOffer]
    public var transferRequested: Bool
    public var loanRequested: Bool
    public var retirementAnnounced: Bool
    public var retired: Bool
    public var retiredSeason: String?
    /// The player as he was on the day he retired.
    public var finalPlayer: Player?
    public var internationalCaps: Int
    public var internationalGoals: Int
    public var seasonCaps: Int
    public var lastMonthSeen: Int
    public var lastRoleMessageMonth: Int
    public var renewalOfferedSeason: String?
    public var contractTalksBlockedUntil: String?
    public var statsBaseline: CareerStatsBaseline
    public var clubsPlayedFor: [String]
    public var careerMoves: [String]
    public var lastMatchFixtureId: UUID?
    /// His contract ran out: he must choose a new club before going on.
    public var freeAgency: Bool
    public var weeksWithoutMinutes: Int
    public var seasonEndRecorded: String?
    /// Key moments in the match being played (cleared once it is recorded).
    public var liveKeyMoments: [String]
    public var liveKeyMomentRating: Double
    public var trophies: [String]

    public init(player: Player, clubName: String, season: String, agentName: String, date: String) {
        playerId = player.id
        self.agentName = agentName
        startSeason = season
        startAge = player.age
        startOverall = player.overall
        startAttributes = player.attributes
        seasonStartOverall = player.overall
        seasonStartAttributes = player.attributes
        seasonStartPotential = player.potential
        trust = 45
        trainingFocus = CareerTrainingFocus.suggested(for: player.primaryPosition).first ?? .finishing
        trainingIntensity = .normal
        trainingProgress = [:]
        lastTrainingDate = date
        lastTrainingReport = nil
        seasonGains = [:]
        matchLog = []
        seasons = []
        offers = []
        transferRequested = false
        loanRequested = false
        retirementAnnounced = false
        retired = false
        retiredSeason = nil
        finalPlayer = nil
        internationalCaps = 0
        internationalGoals = 0
        seasonCaps = 0
        lastMonthSeen = 0
        lastRoleMessageMonth = 0
        renewalOfferedSeason = nil
        contractTalksBlockedUntil = nil
        statsBaseline = CareerStatsBaseline()
        clubsPlayedFor = [clubName]
        careerMoves = []
        lastMatchFixtureId = nil
        freeAgency = false
        weeksWithoutMinutes = 0
        seasonEndRecorded = nil
        liveKeyMoments = []
        liveKeyMomentRating = 0
        trophies = []
    }
}

// MARK: - Creating the player

/// How the career begins.
public enum CareerStartPath: String, CaseIterable, Identifiable {
    case lowerLeague
    case academy

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .lowerLeague: return "Lower-league club"
        case .academy: return "Big-club academy"
        }
    }

    public var summary: String {
        switch self {
        case .lowerLeague: return "Start in the lower divisions where a young player can win a place, then earn a move up."
        case .academy: return "Join a top club's academy. Better coaching, but first-team football is a long way off and a loan is likely."
        }
    }
}

/// The kind of player he is: which attributes stand out at the start.
public enum CareerPlayStyle: String, Codable, CaseIterable, Identifiable {
    // Goalkeepers
    case shotStopper, sweeperKeeper, commandingKeeper
    // Defenders
    case stopper, ballPlayingDefender, athleticFullBack
    // Midfielders
    case boxToBox, playmaker, ballWinner, wideMidfielder
    // Forwards
    case poacher, targetMan, speedster, completeForward

    public var id: String { rawValue }

    public var category: PositionCategory {
        switch self {
        case .shotStopper, .sweeperKeeper, .commandingKeeper: return .goalkeeper
        case .stopper, .ballPlayingDefender, .athleticFullBack: return .defender
        case .boxToBox, .playmaker, .ballWinner, .wideMidfielder: return .midfielder
        case .poacher, .targetMan, .speedster, .completeForward: return .forward
        }
    }

    public var displayName: String {
        switch self {
        case .shotStopper: return "Shot-Stopper"
        case .sweeperKeeper: return "Sweeper Keeper"
        case .commandingKeeper: return "Commanding Keeper"
        case .stopper: return "Stopper"
        case .ballPlayingDefender: return "Ball-Playing Defender"
        case .athleticFullBack: return "Athletic Full-Back"
        case .boxToBox: return "Box-to-Box"
        case .playmaker: return "Playmaker"
        case .ballWinner: return "Ball-Winner"
        case .wideMidfielder: return "Wide Midfielder"
        case .poacher: return "Poacher"
        case .targetMan: return "Target Man"
        case .speedster: return "Speedster"
        case .completeForward: return "Complete Forward"
        }
    }

    /// Attribute offsets from his general level.
    public var offsets: [String: Int] {
        switch self {
        case .shotStopper: return ["reflexes": 8, "oneOnOnes": 6, "handling": 3, "kicking": -5, "commandOfArea": -2]
        case .sweeperKeeper: return ["kicking": 8, "oneOnOnes": 5, "pace": 10, "passing": 10, "decisions": 4, "commandOfArea": -3]
        case .commandingKeeper: return ["commandOfArea": 8, "handling": 6, "jumping": 8, "leadership": 8, "reflexes": -3]
        case .stopper: return ["tackling": 7, "marking": 6, "heading": 6, "strength": 6, "aggression": 8, "passing": -6, "dribbling": -8]
        case .ballPlayingDefender: return ["passing": 6, "composure": 6, "vision": 5, "firstTouch": 3, "heading": -2, "aggression": -4]
        case .athleticFullBack: return ["pace": 8, "stamina": 8, "crossing": 5, "workRate": 5, "heading": -6, "strength": -3]
        case .boxToBox: return ["stamina": 9, "workRate": 8, "tackling": 4, "shooting": 3, "vision": -2]
        case .playmaker: return ["passing": 8, "vision": 9, "firstTouch": 5, "composure": 4, "tackling": -7, "strength": -5]
        case .ballWinner: return ["tackling": 8, "aggression": 7, "positioning": 6, "stamina": 5, "vision": -5, "shooting": -6]
        case .wideMidfielder: return ["pace": 6, "crossing": 8, "dribbling": 5, "stamina": 5, "heading": -6, "tackling": -4]
        case .poacher: return ["shooting": 8, "offTheBall": 8, "composure": 6, "passing": -5, "tackling": -10, "stamina": -4]
        case .targetMan: return ["heading": 9, "strength": 9, "jumping": 7, "pace": -7, "dribbling": -5, "agility": -5]
        case .speedster: return ["pace": 10, "agility": 7, "dribbling": 5, "strength": -7, "heading": -6]
        case .completeForward: return ["shooting": 4, "dribbling": 3, "passing": 3, "firstTouch": 3, "heading": 2]
        }
    }

    public var summary: String {
        switch self {
        case .shotStopper: return "Lightning reflexes and brave in one-on-ones; distribution needs work."
        case .sweeperKeeper: return "Quick off the line and good with his feet."
        case .commandingKeeper: return "Owns his box, safe hands, organises the defence."
        case .stopper: return "Wins tackles and headers, not one to play out from the back."
        case .ballPlayingDefender: return "Calm on the ball and starts attacks."
        case .athleticFullBack: return "Up and down the flank all game, with pace to burn."
        case .boxToBox: return "Endless running, contributes at both ends."
        case .playmaker: return "Sees passes others do not; light in the tackle."
        case .ballWinner: return "Breaks up play and never stops pressing."
        case .wideMidfielder: return "Crosses, runs and works the touchline."
        case .poacher: return "Lives in the box and finishes chances."
        case .targetMan: return "Big, strong and dominant in the air."
        case .speedster: return "Raw pace to run in behind."
        case .completeForward: return "A bit of everything up front."
        }
    }

    public static func styles(for category: PositionCategory) -> [CareerPlayStyle] {
        allCases.filter { $0.category == category }
    }
}

/// The choices on the creation screen.
public struct PlayerCareerDraft {
    public var firstName: String
    public var lastName: String
    public var nationality: String
    public var position: Position
    public var secondaryPosition: Position?
    public var foot: Foot
    public var height: Int
    public var weight: Int
    public var age: Int
    public var style: CareerPlayStyle
    public var path: CareerStartPath
    public var clubId: UUID

    public init(firstName: String, lastName: String, nationality: String, position: Position, secondaryPosition: Position?,
                foot: Foot, height: Int, weight: Int, age: Int, style: CareerPlayStyle, path: CareerStartPath, clubId: UUID) {
        self.firstName = firstName
        self.lastName = lastName
        self.nationality = nationality
        self.position = position
        self.secondaryPosition = secondaryPosition
        self.foot = foot
        self.height = height
        self.weight = weight
        self.age = age
        self.style = style
        self.path = path
        self.clubId = clubId
    }
}

// MARK: - Match day

/// Whether the player is in the side for a match.
public enum CareerSelection: Equatable {
    case starting(Position)
    case bench
    case notInSquad
    case injured(String)
    case suspended(Int)
    case unavailable

    public var summary: String {
        switch self {
        case .starting(let position): return "Starting at \(position.displayName)"
        case .bench: return "On the bench"
        case .notInSquad: return "Not in the matchday squad"
        case .injured(let time): return "Injured, out for \(time)"
        case .suspended(let matches): return "Suspended for \(matches) more \(matches == 1 ? "match" : "matches")"
        case .unavailable: return "Not available"
        }
    }

    public var isInvolved: Bool {
        switch self {
        case .starting, .bench: return true
        default: return false
        }
    }
}

/// A moment in a live match where the user decides what the player does.
public struct CareerKeyMoment: Identifiable, Hashable {
    public enum Situation: String, Hashable {
        case inTheBox, edgeOfBox, midfieldSpace, wideArea, cornerHeader, penalty, defendOneOnOne, keeperOneOnOne
    }

    public let id: UUID
    public let minute: Int
    public let situation: Situation
    public let text: String
    public let actions: [CareerKeyAction]

    public init(minute: Int, situation: Situation, text: String, actions: [CareerKeyAction]) {
        self.id = UUID()
        self.minute = minute
        self.situation = situation
        self.text = text
        self.actions = actions
    }
}

/// What the player can do in a key moment.
public enum CareerKeyAction: String, CaseIterable, Identifiable {
    case shoot, pass, dribble, throughBall, longShot, cross, cutInside
    case header, flickOn
    case placeLeft, placeRight, chip
    case slideTackle, jockey, intercept
    case rushOut, stayOnLine, narrowAngle

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .shoot: return "Shoot"
        case .pass: return "Pass to a teammate"
        case .dribble: return "Take him on"
        case .throughBall: return "Through ball"
        case .longShot: return "Shoot from distance"
        case .cross: return "Cross it in"
        case .cutInside: return "Cut inside and shoot"
        case .header: return "Attack the ball"
        case .flickOn: return "Flick it on"
        case .placeLeft: return "Place it left"
        case .placeRight: return "Place it right"
        case .chip: return "Chip it down the middle"
        case .slideTackle: return "Slide in"
        case .jockey: return "Stay on your feet"
        case .intercept: return "Step in and intercept"
        case .rushOut: return "Rush out"
        case .stayOnLine: return "Stay on your line"
        case .narrowAngle: return "Narrow the angle"
        }
    }

    /// What it relies on, read out after the label.
    public var hint: String {
        switch self {
        case .shoot: return "Finishing and composure"
        case .pass: return "Passing and vision"
        case .dribble: return "Dribbling, agility and pace"
        case .throughBall: return "Vision and passing. Hard to pull off, big reward"
        case .longShot: return "Long shots. A long shot, literally"
        case .cross: return "Crossing"
        case .cutInside: return "Dribbling, then finishing"
        case .header: return "Heading, jumping and height"
        case .flickOn: return "Heading and teamwork"
        case .placeLeft, .placeRight: return "Penalties and composure"
        case .chip: return "Composure. Brilliant or embarrassing"
        case .slideTackle: return "Tackling. Risk of a card"
        case .jockey: return "Marking and concentration"
        case .intercept: return "Positioning and anticipation. Risky if you miss"
        case .rushOut: return "One on ones and speed off the line"
        case .stayOnLine: return "Reflexes"
        case .narrowAngle: return "Keeper positioning"
        }
    }
}

/// What came of a key moment.
public struct CareerKeyOutcome {
    public var text: String
    public var ratingChange: Double
    public var scored: Bool
    public var conceded: Bool
}

// MARK: - Game mode

extension GameMode {
    /// The main menu's row for each mode.
    public var menuIcon: String {
        switch self {
        case .createClub: return "building.columns.fill"
        case .manageClub: return "person.fill.badge.plus"
        case .playerCareer: return "figure.soccer"
        }
    }

    public var menuTitle: String {
        switch self {
        case .createClub: return "New Owner Career"
        case .manageClub: return "New Manager Career"
        case .playerCareer: return "New Player Career"
        }
    }

    public var menuDetail: String {
        switch self {
        case .createClub: return "Run the club as chairman"
        case .manageClub: return "Pick the team, tactics and transfers"
        case .playerCareer: return "Be one player, from teenager to legend"
        }
    }
}
