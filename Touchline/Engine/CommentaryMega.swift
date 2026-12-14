//
//  CommentaryMega.swift
//  Touchline
//
//  A fourth pool of lines for shots that don't go in: saves pitched to the
//  chance they stopped (a sensational save only stops a big chance, a
//  routine one only a weak shot), the woodwork, misses and blocks.
//

import Foundation

enum MegaLines {

    /// Stops a big chance (xG 0.3 or more).
    static func bigSave(keeper: Player, shooter: Player, keeperClub: Club) -> [String] {
        let kl = keeper.lastName, s = shooter.lastName, S = shooter.fullName, c = keeperClub.name
        return [
            "SENSATIONAL! \(kl) flings himself to his right and claws \(s)'s shot away from the corner.",
            "What a save! \(S) was certain to score, but \(kl) got a fingertip to it.",
            "\(kl) makes himself huge and \(s)'s point-blank shot hits him and flies over.",
            "Unbelievable reflexes from \(kl)! \(s)'s header was going in until his hand shot up.",
            "\(s) can't believe it. He hit it perfectly and \(kl) still kept it out.",
            "\(kl) saves with his legs! \(s) went low and the keeper stuck out a boot.",
            "Full stretch from \(kl), and he tips \(s)'s effort around the post.",
            "That's a save that wins points. \(kl) denies \(s) from six yards.",
            "\(kl) reads it, \(kl) dives, \(kl) saves. \(s) is left holding his head.",
            "\(c) owe their keeper a big one. \(kl) somehow blocks \(s)'s close-range shot.",
            "\(kl) gets across his goal in a flash to push \(s)'s shot wide of the far post.",
            "A double save from \(kl)! He stops \(s), then gets up to block the follow-up.",
            "\(s) goes for the top corner and \(kl) flies across to tip it over the bar.",
            "\(kl) stands tall, \(s) shoots straight at him, and the chance is gone. Brilliant positioning."
        ]
    }

    /// A shot on target from a fair chance (xG 0.12 to 0.3).
    static func goodSave(keeper: Player, shooter: Player) -> [String] {
        let kl = keeper.lastName, s = shooter.lastName
        return [
            "Good save from \(kl). \(s)'s low drive is pushed round the post.",
            "\(s) hits the target, but \(kl) is down quickly to smother it.",
            "\(kl) gets two hands to \(s)'s shot and pushes it away to safety.",
            "A strong hand from \(kl) keeps out \(s)'s effort from the edge of the box.",
            "\(s) tests \(kl), and the keeper passes the test with a solid save.",
            "\(kl) is alert to it and parries \(s)'s shot behind for a corner.",
            "\(s)'s shot is heading for the corner, but \(kl) is equal to it.",
            "\(kl) tips \(s)'s curling effort over the crossbar. Corner.",
            "Shot on target from \(s), and \(kl) saves it comfortably enough at the second attempt.",
            "\(kl) throws up an arm and \(s)'s shot rebounds to safety."
        ]
    }

    /// A tame or long-range shot on target (xG under 0.12).
    static func routineSave(keeper: Player, shooter: Player) -> [String] {
        let kl = keeper.lastName, s = shooter.lastName
        return [
            "\(s) has a go from distance. Straight at \(kl), who catches it.",
            "A tame effort from \(s), easily held by \(kl).",
            "\(s) gets a shot away, but there's no power in it. \(kl) gathers.",
            "\(kl) watches \(s)'s shot all the way into his gloves.",
            "Shot on target from \(s), but it's a comfortable take for \(kl).",
            "\(s) snatches at it and \(kl) collects without fuss.",
            "\(s) tries his luck from 30 yards. \(kl) gets down and holds it.",
            "A speculative shot from \(s) bounces in front of \(kl), who smothers it.",
            "\(kl) doesn't even have to dive. \(s)'s shot is right at him."
        ]
    }

    static func woodwork(shooter: Player) -> [String] {
        let s = shooter.lastName, S = shooter.fullName
        return [
            "CRASH! \(S) hits the crossbar and the ball bounces back into play.",
            "OFF THE POST! \(s)'s shot beats the keeper but rattles the upright.",
            "\(s) curls it towards the corner, and it smacks the inside of the post and comes out!",
            "The bar is still shaking. \(s) hit it with everything and the woodwork said no.",
            "\(s)'s header comes back off the post with the keeper beaten.",
            "So close! \(s) clips the top of the crossbar.",
            "\(s) hits the post! It runs along the line and somehow nobody can poke it in.",
            "Agony for \(s). His low shot hits the foot of the post and is cleared.",
            "\(s) chips the keeper, and it bounces off the bar! So unlucky.",
            "The frame of the goal saves the keeper again. \(s) hits the post from 20 yards.",
            "\(s) volleys it against the underside of the bar, and it bounces out, not in!",
            "\(S) lets fly from 25 yards. The keeper is beaten, the crossbar is not.",
            "Off the post and away! \(s) can't believe it, hands on his head.",
            "\(s) rolls it past the keeper, but it kisses the post and goes wide.",
            "Thud! \(s)'s free kick bends over the wall and hits the bar.",
            "\(s) hits the post, and the rebound flies straight back to the keeper.",
            "That was millimetres! \(s)'s shot clips the outside of the post.",
            "\(S) heads it down, it bounces up and hits the bar. The crowd groans.",
            "\(s) smashes it against the bar! The keeper didn't move. He didn't need to.",
            "Woodwork! \(s) shoots across goal and the far post keeps it out.",
            "\(s) catches it sweetly on the half-volley, and it cannons off the crossbar.",
            "The ball hits the post, then the keeper, then rolls wide. \(s) is left staring.",
            "\(s) goes for the top corner and finds the angle of post and bar instead.",
            "One for the blooper reel almost: \(s)'s shot hits the bar and loops over the keeper's head, then wide.",
            "\(s) hits the inside of the post. The ball spins along the line, then out.",
            "Big chance for \(s), and the post saves the keeper. He was sure that was in.",
            "\(s)'s strike rattles the bar so hard it's still wobbling at the restart.",
            "\(s) beats two men, shoots, and the post says no.",
            "Desperate stuff! \(s) toe-pokes it against the post from three yards.",
            "\(s) dinks it over the keeper and it drops onto the top of the bar.",
            "\(s) cuts inside and curls one off the far post. Inches from a goal of the season.",
            "The rebound off the bar falls kindly, but nobody gets to it. \(s) had hit it hard."
        ] + (shooter.primaryPosition.category == .defender ? [
            "Up from the back for the corner, \(s) meets it with a header that crashes off the bar.",
            "\(S), the defender, nearly scores! His header from the set piece hits the post."
        ] : [])
    }

    static func bigMiss(shooter: Player, club: Club) -> [String] {
        let s = shooter.lastName, c = club.name
        return [
            "\(s) has to score there! From six yards he puts it over the bar.",
            "An open goal, and \(s) misses it! The \(c) fans can't believe it.",
            "\(s) is clean through and drags it wide. What a chance.",
            "How has \(s) missed that? He's on his knees.",
            "The ball falls to \(s) in front of goal and he skies it.",
            "\(s) gets under it and heads over from close range. He should have scored.",
            "\(s) rounds the keeper and then hits the side netting. A huge chance gone.",
            "That's a sitter, and \(s) has missed it. \(c) will rue that."
        ]
    }

    static func decentMiss(shooter: Player, club: Club) -> [String] {
        let s = shooter.lastName
        return [
            "\(s) gets a shot away from the edge of the box, but it's just wide.",
            "\(s) curls one towards the far corner. It drifts past the post.",
            "A half-chance for \(s), and he can't keep it down.",
            "\(s) heads it wide from a good position. Not the best contact.",
            "\(s) shoots on the turn and it flashes across the face of goal.",
            "Close from \(s)! The shot whistles a yard over the bar."
        ]
    }

    static func poorMiss(shooter: Player, club: Club) -> [String] {
        let s = shooter.lastName
        return [
            "\(s) shoots from distance and it's well over.",
            "Ambitious from \(s). That one is nearer the corner flag than the goal.",
            "\(s) slices it wide from 30 yards.",
            "\(s) tries his luck and finds the stand behind the goal.",
            "A wild effort from \(s), high and wide.",
            "\(s) has a pop, but it never troubles the keeper. Goal kick."
        ]
    }

    static func blocked(shooter: Player, club: Club, defending: Club) -> [String] {
        let s = shooter.lastName, d = defending.name
        return [
            "\(s) shoots, and it's charged down by a \(d) defender.",
            "\(s)'s shot hits a body on the edge of the box. Blocked.",
            "A brave block from \(d) stops \(s)'s goal-bound shot.",
            "\(s) gets the shot away, but a \(d) leg is in the way.",
            "\(d) throw themselves in front of \(s)'s shot. Great defending.",
            "Blocked! \(s) had the goal at his mercy, but a defender slid across."
        ]
    }
}
