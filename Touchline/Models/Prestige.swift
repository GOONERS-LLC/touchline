//
//  Prestige.swift
//  Touchline
//
//  How much each division and competition counts for reputations. Top
//  flights follow the UEFA country ranking and league wealth; lower
//  divisions take a share of their top flight's standing.
//

import Foundation

extension LeagueCountry {
    /// Standing of the country's top flight on a 0-100 scale.
    public var topFlightPrestige: Int {
        switch self {
        case .england: return 92
        case .spain: return 87
        case .germany: return 84
        case .italy: return 84
        case .france: return 77
        case .portugal: return 68
        case .netherlands: return 66
        case .brazil: return 64
        case .belgium: return 60
        case .turkey: return 60
        case .argentina: return 60
        case .saudiArabia: return 56
        case .mexico: return 56
        case .unitedStates: return 55
        case .scotland: return 54
        case .russia: return 52
        case .austria: return 52
        case .switzerland: return 52
        case .czechRepublic: return 50
        case .denmark: return 50
        case .greece: return 50
        case .croatia: return 49
        case .japan: return 48
        case .norway: return 48
        case .poland: return 48
        case .ukraine: return 47
        case .serbia: return 46
        case .sweden: return 45
        case .southKorea: return 44
        case .romania: return 42
        case .australia: return 40
        case .colombia: return 55
        case .uruguay: return 53
        case .ecuador: return 52
        case .peru: return 46
        case .paraguay: return 50
        case .chile: return 50
        case .egypt: return 50
        case .morocco: return 50
        case .southAfrica: return 46
        case .tunisia: return 45
        case .algeria: return 46
        case .qatar: return 48
        case .unitedArabEmirates: return 49
        case .iran: return 46
        case .china: return 45
        case .costaRica: return 40
        }
    }
}

extension LeagueTier {
    /// How much success in this division counts, 0-100. The Championship
    /// is a far bigger stage than most countries' second tiers.
    public var prestige: Int {
        let top = Double(country.topFlightPrestige)
        switch level {
        case 1: return Int(top)
        case 2:
            switch country {
            case .england: return 64
            case .spain, .germany, .italy: return 54
            default: return Int(top * 0.6)
            }
        case 3: return country == .england ? 46 : Int(top * 0.45)
        default: return country == .england ? 36 : Int(top * 0.35)
        }
    }
}

extension EuropeanCompetition {
    /// Weight of a European run relative to the Champions League.
    public var prestigeWeight: Double {
        switch self {
        case .championsLeague: return 1.0
        case .europaLeague: return 0.55
        case .conferenceLeague: return 0.35
        // The league's own prestige already reflects the standard of football.
        case .libertadores: return 0.9
        case .sudamericana: return 0.45
        case .concacafChampionsCup, .afcChampionsLeague: return 0.6
        case .afcChampionsLeagueTwo: return 0.25
        case .cafChampionsLeague: return 0.6
        case .cafConfederationCup: return 0.3
        }
    }
}

extension EuropeanCompetitionState {
    /// How far a club went, as reputation points before the competition's
    /// weight: 0 if it was not in it, 1 for the league phase, up to 9 for
    /// winning it.
    public func runValue(for clubId: UUID) -> Double {
        guard participantClubIds.contains(clubId) else { return 0 }
        if championClubId == clubId { return 9 }
        let stages = Set(fixtures.filter { $0.homeClubId == clubId || $0.awayClubId == clubId }.map { $0.stage })
        if stages.contains("Final") { return 6 }
        if stages.contains("Semi-Final") { return 4.5 }
        if stages.contains("Quarter-Final") { return 3 }
        if stages.contains("Round of 16") { return 2 }
        if stages.contains("Knockout Play-off") { return 1.5 }
        return 1
    }
}
