//
//  ContinentalCups.swift
//  Touchline
//
//  The club championships outside Europe, and the Club World Cup. They run
//  on the same system as the UEFA cups (`EuropeanCompetition`): a league
//  phase from September, then knockout ties. The type keeps its old name
//  because saves store it.
//
//  Every cup's places come from `LeagueCountry.continentalPlaces`, and add up
//  to the cup's full field.
//

import Foundation

extension LeagueCountry {
    /// The confederation the country's clubs play in.
    public var continent: Confederation {
        switch self {
        case .argentina, .brazil, .colombia, .uruguay, .ecuador, .peru, .paraguay, .chile: return .conmebol
        case .mexico, .unitedStates, .costaRica: return .concacaf
        case .australia, .japan, .southKorea, .saudiArabia, .qatar, .unitedArabEmirates, .iran, .china: return .afc
        case .egypt, .morocco, .southAfrica, .tunisia, .algeria: return .caf
        default: return .uefa
        }
    }

    /// Places in each continental cup outside Europe, best league positions
    /// first. The domestic cup winner takes the last of them.
    public var continentalPlaces: [(cup: EuropeanCompetition, places: Int)] {
        switch self {
        case .brazil: return [(.libertadores, 7), (.sudamericana, 6)]
        case .argentina: return [(.libertadores, 6), (.sudamericana, 6)]
        case .colombia: return [(.libertadores, 4), (.sudamericana, 4)]
        case .uruguay: return [(.libertadores, 3), (.sudamericana, 4)]
        case .ecuador, .peru, .paraguay, .chile: return [(.libertadores, 3), (.sudamericana, 3)]
        case .mexico: return [(.concacafChampionsCup, 8)]
        case .unitedStates: return [(.concacafChampionsCup, 12)]
        case .costaRica: return [(.concacafChampionsCup, 4)]
        case .saudiArabia: return [(.afcChampionsLeague, 4), (.afcChampionsLeagueTwo, 2)]
        case .australia: return [(.afcChampionsLeague, 2), (.afcChampionsLeagueTwo, 2)]
        case .japan, .southKorea, .qatar, .unitedArabEmirates, .iran, .china:
            return [(.afcChampionsLeague, 3), (.afcChampionsLeagueTwo, 2)]
        case .egypt: return [(.cafChampionsLeague, 4), (.cafConfederationCup, 4)]
        case .morocco, .southAfrica, .tunisia, .algeria:
            return [(.cafChampionsLeague, 3), (.cafConfederationCup, 3)]
        default: return []
        }
    }

    /// "European places", "Continental places": the key of a league table.
    public var continentalPlacesTitle: String {
        continent == .uefa ? "European places" : "Continental places"
    }
}

extension Confederation {
    /// The body that runs the cups and pays the prize money.
    var organiser: String {
        switch self {
        case .uefa: return "UEFA"
        case .conmebol: return "CONMEBOL"
        case .concacaf: return "Concacaf"
        case .afc: return "The AFC"
        case .caf: return "CAF"
        case .ofc: return "The OFC"
        }
    }

    var continentName: String {
        switch self {
        case .uefa: return "Europe"
        case .conmebol: return "South America"
        case .concacaf: return "North America"
        case .afc: return "Asia"
        case .caf: return "Africa"
        case .ofc: return "Oceania"
        }
    }

    var continentAdjective: String {
        switch self {
        case .uefa: return "European"
        case .conmebol: return "South American"
        case .concacaf: return "North American"
        case .afc: return "Asian"
        case .caf: return "African"
        case .ofc: return "Oceanian"
        }
    }
}

extension EuropeanCompetition {
    public var continent: Confederation {
        switch self {
        case .championsLeague, .europaLeague, .conferenceLeague: return .uefa
        case .libertadores, .sudamericana: return .conmebol
        case .concacafChampionsCup: return .concacaf
        case .afcChampionsLeague, .afcChampionsLeagueTwo: return .afc
        case .cafChampionsLeague, .cafConfederationCup: return .caf
        }
    }

    /// The continent's own cups, strongest first.
    public static func cups(in continent: Confederation) -> [EuropeanCompetition] {
        allCases.filter { $0.continent == continent }
    }

    /// The strongest cup of each continent.
    public static let majorCups: [EuropeanCompetition] =
        [.championsLeague, .libertadores, .concacafChampionsCup, .afcChampionsLeague, .cafChampionsLeague]

    /// Whether clubs of this country may enter.
    func admits(_ country: LeagueCountry) -> Bool {
        country.continent == continent && (continent != .uefa || country.competesInEurope)
    }

    /// Who enters in a first season outside Europe, when no league has been
    /// played: each country's strongest clubs, as many as it has places.
    func openingField(from clubs: [Club]) -> [UUID] {
        var field: [UUID] = []
        for country in LeagueCountry.allCases where country.continent == continent {
            let places = country.continentalPlaces
            guard let index = places.firstIndex(where: { $0.cup == self }) else { continue }
            let better = places[..<index].reduce(0) { $0 + $1.places }
            let ranked = clubs.filter { $0.leagueTier.country == country && $0.leagueTier.isTopFlight }
                .sorted { $0.reputation > $1.reputation }
            field += ranked.dropFirst(better).prefix(places[index].places).map(\.id)
        }
        return field
    }
}

extension GameState {

    /// Next season's places in the cups outside Europe: league positions,
    /// the domestic cup winner, and last season's continental champions.
    func continentalQualifiers(finalTables: [LeagueTier: [LeagueStanding]]) -> [String: [UUID]] {
        var entries: [EuropeanCompetition: [UUID]] = [:]
        for country in LeagueCountry.allCases where !country.continentalPlaces.isEmpty {
            guard let tier = LeagueTier.pyramid(for: country).first, let table = finalTables[tier] else { continue }
            var order = table.map(\.clubId)
            let places = country.continentalPlaces
            let total = places.reduce(0) { $0 + $1.places }
            // A cup winner outside the places takes the last one.
            if let winner = domesticCups.first(where: { $0.country == country && $0.kind == .national })?.championClubId,
               let place = order.firstIndex(of: winner), place >= total, total > 0 {
                order.remove(at: place)
                order.insert(winner, at: total - 1)
            }
            var cursor = 0
            for (cup, count) in places {
                entries[cup, default: []] += Array(order.dropFirst(cursor).prefix(count))
                cursor += count
            }
        }
        // The holders defend their title; the winners of a continent's second
        // cup move up to the first. Whoever loses a place drops to the second.
        for major in EuropeanCompetition.majorCups where major.continent != .uefa {
            let cups = EuropeanCompetition.cups(in: major.continent)
            var first = entries[major] ?? []
            var second = cups.count > 1 ? (entries[cups[1]] ?? []) : []
            for cup in cups {
                guard let holder = europeanCompetitions.first(where: { $0.competition == cup })?.championClubId,
                      club(withId: holder) != nil, !first.contains(holder) else { continue }
                second.removeAll { $0 == holder }
                first.insert(holder, at: 0)
            }
            let dropped = Array(first.dropFirst(major.leaguePhaseCount))
            entries[major] = Array(first.prefix(major.leaguePhaseCount))
            if cups.count > 1 { entries[cups[1]] = dropped + second }
        }
        return Dictionary(uniqueKeysWithValues: entries.map { ($0.key.rawValue, $0.value) })
    }

    /// Countries added to the game since this save began: their leagues join
    /// between seasons. Players already in this world are left out of the new
    /// squads, so nobody exists twice.
    func addLeaguesNewToTheGame() {
        // A world built from a datapack has the leagues its author chose.
        guard !extras.worldFromDatapack else { return }
        let present = Set(leagues.map { $0.tier.country })
        // Older saves do not say so, but few countries means a datapack.
        guard present.count >= 20 else { return }
        var known = Set(clubs.flatMap { $0.players.map(\.fullName) })
        known.formUnion(freeAgents.map(\.fullName))
        var joined: [String] = []
        for tier in LeagueTier.allCases where tier.country.hasClubLeagues && !present.contains(tier.country) {
            guard let raw = DataLoader.bundledLeague(for: tier) else { continue }
            var ids: [UUID] = []
            for var rawClub in raw.clubs {
                rawClub.players.removeAll {
                    known.contains("\($0.firstName) \($0.lastName)".trimmingCharacters(in: .whitespaces))
                }
                let club = DataLoader.buildClub(from: rawClub, tier: tier)
                clubs.append(club)
                ids.append(club.id)
            }
            leagues.append(League(name: raw.name, tier: tier, clubIds: ids))
            if tier.isTopFlight { joined.append(tier.country.displayName) }
        }
        guard !joined.isEmpty else { return }
        addNews(headline: "\(joined.count) More Countries Join the Game",
                body: "From this season you can follow, scout and manage in \(joined.sorted().joined(separator: ", ")). Their clubs play for the continental cups of South America, North America, Asia and Africa.",
                category: .general, sender: NewsItem.newsDesk)
    }

    // MARK: - The Club World Cup

    static let clubWorldCupName = "FIFA Club World Cup"

    /// Places for each continent: 32 clubs in all.
    static let clubWorldCupPlaces: [(continent: Confederation, places: Int)] =
        [(.uefa, 12), (.conmebol, 7), (.afc, 5), (.caf, 4), (.concacaf, 4)]

    /// Every fourth summer (2029, 2033...) the best 32 clubs in the world
    /// meet in a straight knockout, after the leagues have finished.
    var isClubWorldCupSeason: Bool { seasonStartYear % 4 == 0 }

    /// Each continent's champions of the last four years, then its biggest
    /// clubs, with at most two from a country unless they are champions.
    func clubWorldCupField() -> [UUID] {
        let recent = Set((1...4).map { back -> String in
            let start = seasonStartYear - back
            return String(format: "%d-%02d", start, (start + 1) % 100)
        })
        var field: [UUID] = []
        for (continent, places) in Self.clubWorldCupPlaces {
            guard let cup = EuropeanCompetition.majorCups.first(where: { $0.continent == continent }) else { continue }
            var chosen: [UUID] = []
            for honour in history.honours.reversed() {
                guard honour.competition == cup.displayName, recent.contains(honour.season), chosen.count < places,
                      club(withId: honour.clubId) != nil, !chosen.contains(honour.clubId) else { continue }
                chosen.append(honour.clubId)
            }
            var perCountry: [LeagueCountry: Int] = [:]
            for id in chosen {
                if let country = club(withId: id)?.leagueTier.country { perCountry[country, default: 0] += 1 }
            }
            let ranked = clubs
                .filter { $0.leagueTier.isTopFlight && cup.admits($0.leagueTier.country) && !chosen.contains($0.id) }
                .sorted { $0.reputation > $1.reputation }
            for candidate in ranked where chosen.count < places {
                let country = candidate.leagueTier.country
                guard perCountry[country, default: 0] < 2 else { continue }
                chosen.append(candidate.id)
                perCountry[country, default: 0] += 1
            }
            field += chosen
        }
        return field
    }
}
