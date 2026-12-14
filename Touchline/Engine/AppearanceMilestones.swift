//
//  AppearanceMilestones.swift
//  Touchline
//
//  Landmark appearances (a 100th, 300th or 500th career game) and veterans
//  with hundreds of games behind them, said at kick-off and kept in the
//  match facts.
//

import Foundation

enum AppearanceMilestones {
    /// Starts the event text for a landmark; Match Facts looks for it.
    static let prefix = "MILESTONE"
    /// Starts the event text for a legend's career total; also in Match Facts.
    static let legendPrefix = "LEGEND"

    /// Whether Match Facts should list this event.
    static func isFact(_ e: MatchEvent) -> Bool {
        e.type == .commentary && (e.shortText.hasPrefix(prefix) || e.shortText.hasPrefix(legendPrefix))
    }

    /// The event text after "MILESTONE: " or "LEGEND: ".
    static func title(_ e: MatchEvent) -> String {
        guard let r = e.shortText.range(of: ": ") else { return e.shortText }
        return String(e.shortText[r.upperBound...])
    }

    /// Kick-off events: one per landmark in either starting XI.
    static func events(home: Club, away: Club) -> [MatchEvent] {
        var out: [MatchEvent] = []
        for (club, isHome) in [(home, true), (away, false)] {
            for player in club.startingXIPlayers {
                guard let n = player.nextAppearanceMilestone else { continue }
                out.append(MatchEvent(minute: 1, type: .commentary, clubId: club.id, playerId: player.id,
                                      shortText: "\(prefix): \(player.fullName)'s \(GoalMilestones.ordinal(n)) career game\(debutNote(player, club, short: true))",
                                      detailText: line(player, n, club) + debutNote(player, club, short: false),
                                      isHomeTeam: isHome))
            }
            // Legends (450+ games) with no landmark today: their running total.
            for player in club.startingXIPlayers where player.isVeteranOfNote && player.nextAppearanceMilestone == nil {
                let n = player.totalAppearances + 1
                let isKeeper = player.primaryPosition.category == .goalkeeper
                let goals = isKeeper ? ", \(player.totalCleanSheets) clean sheets" : ", \(player.totalGoals) goals, \(player.totalAssists) assists"
                let trophies = player.totalTrophies
                let trophyText = trophies == 0 ? "" : ", \(trophies) troph\(trophies == 1 ? "y" : "ies")"
                out.append(MatchEvent(minute: 1, type: .commentary, clubId: club.id, playerId: player.id,
                                      shortText: "\(legendPrefix): \(player.fullName), career game \(n)\(goals)\(trophyText)\(debutNote(player, club, short: true))",
                                      detailText: "\(player.lastName) plays the \(GoalMilestones.ordinal(n)) senior game of his career today"
                                          + (isKeeper ? ", with \(player.totalCleanSheets) career clean sheets so far." : ", with \(player.totalGoals) career goals and \(player.totalAssists) assists so far.")
                                          + (trophies == 0 ? "" : " He has won \(trophies) troph\(trophies == 1 ? "y" : "ies") in his career.")
                                          + debutNote(player, club, short: false),
                                      isHomeTeam: isHome))
            }
        }
        return out
    }

    /// One sentence for the kick-off line about the side's longest servant,
    /// when he has 450 or more games and no landmark today.
    static func veteranLine(home: Club, away: Club) -> String? {
        let veterans = (home.startingXIPlayers + away.startingXIPlayers)
            .filter { $0.isVeteranOfNote && $0.nextAppearanceMilestone == nil }
            .sorted { $0.totalAppearances > $1.totalAppearances }
        guard let v = veterans.first else { return nil }
        let n = v.totalAppearances
        return [
            "\(v.fullName) starts again, with \(n) career games behind him.",
            "Experience in the side: \(v.lastName) has played \(n) senior games.",
            "\(v.lastName) adds another to a career of \(n) appearances so far."
        ].randomElement()
    }

    /// Career games count every club he has played for. A player making
    /// his first appearance for this club gets that said, so a new signing's
    /// 300th game is not read as 300 games here.
    private static func debutNote(_ p: Player, _ club: Club, short: Bool) -> String {
        guard p.awaitingDebut == true else { return "" }
        return short ? " (debut for \(club.shortName))" : " It is also his first game for \(club.name), with the rest at his previous clubs."
    }

    private static func line(_ p: Player, _ n: Int, _ club: Club) -> String {
        let name = p.fullName, last = p.lastName, nth = GoalMilestones.ordinal(n)
        switch n {
        case 100:
            return ["A century of senior games for \(name) today.",
                    "\(last) reaches 100 career appearances. Not bad for someone who is \(p.age).",
                    "Game number 100 for \(name). His team-mates gave him a guard of honour in the tunnel."].randomElement()!
        case 150, 250, 350, 450:
            return ["\(name) plays the \(nth) game of his career today.",
                    "\(nth) senior appearance for \(last). The numbers keep climbing."].randomElement()!
        case 200, 300, 400:
            return ["\(name) walks out for the \(nth) game of his career. A proper landmark.",
                    "\(n) career games for \(last) today. The \(club.shortName) fans applaud him onto the pitch.",
                    "\(last) reaches \(n) senior appearances. Very few players get there."].randomElement()!
        case 500:
            return ["Five hundred games! \(name) joins a small club of players to reach 500 career appearances.",
                    "\(last) plays his 500th senior game today, at \(p.age). A banner in the stand says thank you."].randomElement()!
        default:
            return ["\(n) career games for \(name)! Only a handful of players ever get this far.",
                    "A legend of the game: \(last) makes his \(nth) senior appearance today."].randomElement()!
        }
    }
}
