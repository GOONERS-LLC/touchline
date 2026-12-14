//
//  GoalMilestones.swift
//  Touchline
//
//  What a goal means for the scorer himself: a goal on his debut, his
//  second, third, fourth or fifth of the match, a round number for the
//  season, the end of a long wait, or a goal from a goalkeeper or a
//  defender. One sentence at most, added after the description.
//

import Foundation

enum GoalMilestones {

    /// - Parameters:
    ///   - matchGoals: his goals in this match, this one included.
    ///   - seasonGoals: his goals this season, this one included.
    ///   - seasonApps: his appearances this season before this match.
    ///   - debut: true when this is his first match for the club.
    static func line(scorer: Player, club: Club, opponent: Club, minute: Int,
                     matchGoals: Int, seasonGoals: Int, seasonApps: Int, debut: Bool) -> String? {
        let s = scorer.lastName, c = club.name, o = opponent.name

        // A debut outranks everything else said about the scorer.
        if debut {
            switch matchGoals {
            case 1:
                return ["A goal on his debut! \(s) could not have asked for a better start at \(c).",
                        "What a way to introduce yourself. \(s) scores on his first appearance for \(c).",
                        "First game for \(c), first goal for \(c). \(s) is off and running.",
                        "The \(c) fans have a new favourite already. \(s) scores on his debut.",
                        "Debut goal for \(s)! The signing is paying off from day one.",
                        "\(s) needed one game to get off the mark for \(c). Just one."].randomElement()!
            case 2:
                return ["Two goals on his debut! \(s) is making himself at home at \(c).",
                        "A debut double for \(s). \(c) fans will be learning his name quickly.",
                        "\(s) has two on his first appearance for \(c). Dream start."].randomElement()!
            default:
                return ["A HAT-TRICK ON HIS DEBUT! \(s) has \(matchGoals) in his first game for \(c)!",
                        "Unbelievable from \(s): \(matchGoals) goals on his debut. He will never forget this day.",
                        "\(s) takes the match ball home on his first appearance for \(c). Sensational."].randomElement()!
            }
        }

        switch matchGoals {
        case 2:
            return ["That's his second of the game! \(s) has a brace.",
                    "Two for \(s)! He is having a day to remember.",
                    "\(s) doubles his tally. One more and he takes the match ball home.",
                    "A brace for \(s), and \(o) still can't pick him up.",
                    "\(s) again! His second of the afternoon.",
                    minute < 70 ? "\(s) has two now, with plenty of time left for a third." : "\(s) has two now. Is there time for a third?",
                    "Another for \(s). \(o) have no answer to him today."].randomElement()!
        case 3:
            return ["HAT-TRICK! \(s) has three, and the match ball is his!",
                    "That's a hat-trick for \(s)! Take a bow.",
                    "Three goals for \(s)! The \(c) fans are chanting his name.",
                    "\(s) completes his hat-trick. What a performance!",
                    "A hat-trick for \(s), and \(o) have simply had no way of stopping him.",
                    "The perfect hat-trick? \(s) has three, and he'll sleep with the match ball tonight."].randomElement()!
        case 4:
            return ["FOUR for \(s)! This is a once-in-a-career afternoon.",
                    "\(s) has four goals! \(o) will be seeing him in their sleep.",
                    "A fourth for \(s). Is there anything he can't do today?",
                    "Four goals in one game. \(s) has written his name into \(c) folklore."].randomElement()!
        case 5...:
            return ["\(s) has \(matchGoals)! This is extraordinary.",
                    "\(matchGoals) goals for \(s). You may never see this again.",
                    "Another for \(s), his \(ordinal(matchGoals)) of the match. Simply astonishing."].randomElement()!
        default:
            break
        }

        // Goals from unusual places.
        if scorer.primaryPosition == .GK {
            return ["A GOALKEEPER HAS SCORED! \(s) has come up from his own goal, and he's done it!",
                    "The keeper scores! \(s) will be telling his grandchildren about this.",
                    "You will not see that often. \(s), the \(c) goalkeeper, has scored!"].randomElement()!
        }

        // Round numbers for the season.
        if [10, 15, 20, 25, 30, 40, 50].contains(seasonGoals) {
            return ["That's \(s)'s \(ordinal(seasonGoals)) goal of the season.",
                    "\(seasonGoals) for the season for \(s). What a campaign he's having.",
                    "\(s) brings up \(seasonGoals) goals for the season with that one.",
                    "Number \(seasonGoals) this season for \(s). He just keeps scoring."].randomElement()!
        }

        // His first of the season, after a wait.
        if seasonGoals == 1 && seasonApps >= 8 && scorer.primaryPosition.category == .forward {
            return ["At last! \(s) scores his first goal of the season after \(seasonApps) games without one.",
                    "The drought is over. \(s) is off the mark for the season, at the \(ordinal(seasonApps + 1)) attempt.",
                    "You can see the relief on \(s)'s face. His first of the season, finally."].randomElement()!
        }
        if seasonGoals == 1 && seasonApps >= 3 && scorer.primaryPosition.category == .defender
            && Double.random(in: 0..<1) < 0.5 {
            return ["A rare goal for \(s), his first of the season.",
                    "\(s) doesn't score many, so he'll enjoy that one. His first of the season.",
                    "The defender gets on the scoresheet! First of the season for \(s)."].randomElement()!
        }
        return nil
    }

    static func ordinal(_ n: Int) -> String {
        let suffix: String
        if (11...13).contains(n % 100) { suffix = "th" } else {
            switch n % 10 { case 1: suffix = "st"; case 2: suffix = "nd"; case 3: suffix = "rd"; default: suffix = "th" }
        }
        return "\(n)\(suffix)"
    }
}
