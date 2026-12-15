//
//  AppearanceMilestones.swift
//  Touchline
//
//  Landmark appearances for your club: a 50th, 100th or 300th game under
//  you, said at kick-off and kept in the match facts. Only games that were
//  really played count. Whole-career totals are estimates (the world starts
//  with no record of them), so they stay on the player's profile: shown
//  here, a new signing's "350th career game" read as 350 games for you.
//

import Foundation

enum AppearanceMilestones {
    /// Starts the event text for a landmark; Match Facts looks for it.
    static let prefix = "MILESTONE"

    /// Whether Match Facts should list this event.
    static func isFact(_ e: MatchEvent) -> Bool {
        e.type == .commentary && e.shortText.hasPrefix(prefix)
    }

    /// The event text after "MILESTONE: ".
    static func title(_ e: MatchEvent) -> String {
        guard let r = e.shortText.range(of: ": ") else { return e.shortText }
        return String(e.shortText[r.upperBound...])
    }

    /// Kick-off events: one per landmark in your starting XI.
    static func events(home: Club, away: Club) -> [MatchEvent] {
        var out: [MatchEvent] = []
        for (club, isHome) in [(home, true), (away, false)] where club.isUserClub {
            for player in club.startingXIPlayers {
                guard let n = player.nextClubMilestone(for: club.id) else { continue }
                out.append(MatchEvent(minute: 1, type: .commentary, clubId: club.id, playerId: player.id,
                                      shortText: "\(prefix): \(player.fullName)'s \(GoalMilestones.ordinal(n)) game for \(club.name) under you",
                                      detailText: line(player, n, club),
                                      isHomeTeam: isHome))
            }
        }
        return out
    }

    /// One sentence for the kick-off line about your longest servant, when he
    /// has 100 or more games for you and no landmark today.
    static func veteranLine(home: Club, away: Club) -> String? {
        guard let club = [home, away].first(where: { $0.isUserClub }),
              let v = club.startingXIPlayers.max(by: { $0.games(forClub: club.id) < $1.games(forClub: club.id) }),
              v.games(forClub: club.id) >= 100, v.nextClubMilestone(for: club.id) == nil else { return nil }
        let n = v.games(forClub: club.id)
        return [
            "\(v.fullName) starts again, with \(n) games for you behind him.",
            "Experience in the side: \(v.lastName) has played \(n) games for \(club.name) under you.",
            "\(v.lastName) adds another to \(n) appearances under you."
        ].randomElement()
    }

    private static func line(_ p: Player, _ n: Int, _ club: Club) -> String {
        let name = p.fullName, last = p.lastName, nth = GoalMilestones.ordinal(n)
        switch n {
        case 50:
            return ["\(name) reaches 50 games for \(club.name) under you.",
                    "Half a century of games for \(last) in your side."].randomElement()!
        case 100:
            return ["A century of games for \(name) under you. His team-mates gave him a guard of honour in the tunnel.",
                    "\(last) reaches 100 appearances for you at \(club.name)."].randomElement()!
        case 500...:
            return "\(n) games for \(club.name) under you! Only a handful of players ever stay this long. A banner in the stand says thank you, \(last)."
        default:
            return ["\(name) walks out for the \(nth) time in your side. The \(club.shortName) fans applaud him onto the pitch.",
                    "\(nth) appearance under you for \(last). The numbers keep climbing."].randomElement()!
        }
    }
}
