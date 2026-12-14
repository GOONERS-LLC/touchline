//
//  GoalLinesMega.swift
//  Touchline
//
//  A fifth pool of goal descriptions, one list per kind of finish.
//  Finishes that can come without an assist (long shots, solo runs,
//  rebounds, scrambles, deflections, presses, drives, lobs, curlers,
//  nutmegs, counter-attacks, penalties and free kicks) never name a
//  provider, so an unassisted goal never credits a team-mate.
//

import Foundation

enum GoalLinesMega {

    static func lines(type: Commentary.GoalType, S: String, s: String, A: String, a: String, from: String,
                      K: String, club: Club, opponent: Club) -> [String] {
        let c = club.name, o = opponent.name
        switch type {
        case .tapIn:
            return ["\(A) slides it across the six-yard box and \(S) arrives right on cue to turn it in.",
                    "\(K) is stranded after \(a)'s low cross, and \(S) taps it into the empty net.",
                    "All \(S) has to do is get a touch, and he does. \(a)'s ball across goal is turned in from a yard out.",
                    "\(A) whips it in low, a defender misses it, and \(S) is waiting behind him to sweep it home.",
                    "The \(o) defence stands and watches \(a)'s cross go by. \(S) does not, and stabs it in.",
                    "\(S) peels off the back of his marker and meets \(a)'s low centre at the far post. Easy finish, hard run.",
                    "It's a goal that starts with \(A) on the byline and ends with \(S) side-footing it in from two yards.",
                    "\(a) pulls it back across the face of goal and \(S) gets there a fraction before \(K)'s outstretched hand."]
        case .toweringHeader:
            return ["\(A) swings in a cross and \(S) climbs highest to power a header past \(K).",
                    "\(S) meets \(a)'s cross with his forehead and sends it back the way it came, into the corner.",
                    "Brilliant movement from \(S): he checks back, rises, and heads \(a)'s cross beyond \(K).",
                    "\(a) floats it to the back post, \(S) wins the duel in the air and nods it in.",
                    "A towering header! \(S) gets above his marker and plants \(a)'s cross into the bottom corner.",
                    "\(S) times his jump perfectly and his header from \(a)'s centre flies past \(K) before he can move.",
                    "The cross\(from) hangs in the air, and \(S) attacks it as if his life depended on it. Goal!",
                    "\(S) out-jumps the centre-half and buries a header from \(a)'s delivery."]
        case .longRangeScreamer:
            return ["\(S) catches it sweetly from 30 yards and it flies into the top corner. \(K) didn't move.",
                    "Nobody closes \(s) down, so he lets fly. The ball dips late and beats \(K) all ends up.",
                    "From fully 25 yards, \(S) leathers it, and the net bulges before \(K) can react.",
                    "A strike to remember! \(S) shapes to cross, then shoots from distance and finds the far corner.",
                    "\(S) shifts it onto his stronger foot and hits it from long range. It swerves in off the post.",
                    "That's a rocket from \(S). It's still rising as it hits the back of the net.",
                    "\(S) takes aim from outside the box and the ball arrows into the corner. \(K) only watches.",
                    "Out of nothing, \(S) produces a thunderbolt from distance. \(o) are stunned."]
        case .clinicalPenalty:
            return ["\(S) waits for \(K) to move, then rolls the penalty into the other corner.",
                    "\(S) blasts the penalty down the middle as \(K) dives to his left.",
                    "\(K) goes the right way, but \(S)'s penalty is too close to the post.",
                    "Cool as you like from the spot. \(S) sends \(K) the wrong way.",
                    "\(S) places the ball, takes a long breath, and fires the penalty high into the net.",
                    "\(S) doesn't look at \(K) once. He just picks his corner and finds it from the spot.",
                    "A short run-up, a firm strike, and \(S)'s penalty nestles in the bottom corner.",
                    "\(K) tries everything to put him off. It doesn't work: \(S) scores the penalty."]
        case .curlingFreeKick:
            return ["Free kick! \(S) bends it over the wall and inside the post. \(K) can only watch.",
                    "Free kick from 22 yards: \(S) curls it into the top corner, just where the wall can't reach.",
                    "\(S) whips the free kick around the wall and it nestles in the bottom corner.",
                    "From the free kick, \(S) goes over the wall and the ball dips under the bar. Perfect.",
                    "The wall jumps, \(S) rolls the free kick underneath it, and \(K) is wrong-footed.",
                    "\(S) stands over the free kick, takes three steps, and puts it right in the top corner.",
                    "What a free kick! \(S) gets the ball up and down in a heartbeat and \(K) is beaten.",
                    "\(S)'s free kick has pace, curl and dip. \(K) gets nowhere near it."]
        case .soloRun:
            return ["\(S) picks it up in his own half and runs at \(o). Nobody stops him, and he finishes it himself.",
                    "A slalom from \(S)! He beats one, two, three \(o) players and slots it past \(K).",
                    "\(S) dances past the full-back, cuts inside the centre-half and finishes low into the corner.",
                    "That is all \(S). He takes on the whole \(o) defence and wins.",
                    "\(S) drops a shoulder, then another, and suddenly he is through on \(K). He doesn't miss.",
                    "Pace, balance and a cool finish. \(S) runs half the length of the pitch to score.",
                    "\(S) keeps the ball glued to his boot through a crowd of \(o) shirts and tucks it away.",
                    "Nobody can get near \(S). He glides into the box and rolls it past \(K)."]
        case .reboundAfterSpill:
            return ["\(K) saves the first shot but can't hold it, and \(S) follows up to score.",
                    "\(K) spills it! \(S) is the quickest to react and pokes in the rebound.",
                    "The first effort is parried, but straight to \(S), who buries the rebound.",
                    "\(K) palms it out into the middle, and \(S) gratefully smashes it home.",
                    "\(S) never stops running. \(K) fumbles, and he is there to tap it in.",
                    "The rebound falls kindly for \(S), who has the simplest of finishes.",
                    "A great save from \(K) goes to waste: \(S) is first to the loose ball.",
                    "\(K) can only push it out, and \(S) follows in to make it count."]
        case .glancingCornerHeader:
            return ["\(A) whips in the corner and \(S) glances it into the far corner.",
                    "From \(a)'s corner, \(S) gets across his marker and flicks a header past \(K).",
                    "\(a) curls the corner to the near post, \(S) gets the faintest touch, and it's in.",
                    "The corner\(from) is met by \(S), who heads it down and through a crowd of bodies.",
                    "\(A) puts the corner right on \(s)'s head. The header is perfect.",
                    "\(S) loses his marker at the corner and glances \(a)'s delivery inside the post.",
                    "From the corner, \(S) climbs above everyone to direct \(a)'s ball into the net.",
                    "\(o) can't deal with \(a)'s corner, and \(S)'s glancing header does the rest."]
        case .cheekyChip:
            return ["\(S) sees \(K) come off his line and dinks it over him. Delightful.",
                    "Through on goal, \(S) waits, waits, then lifts it over the diving \(K).",
                    "The cheek of it! \(S) chips \(K) from the edge of the box.",
                    "\(K) spreads himself, so \(S) clips it over his head and into the net.",
                    "A deft little chip from \(S). \(K) can only turn and watch it drop in.",
                    "\(S) shows ice in his veins, lifting it delicately over \(K) one on one.",
                    "\(S) scoops it over \(K)'s outstretched arm. That takes some nerve.",
                    "A beautiful finish: \(S) lofts it over \(K) and under the bar."]
        case .thunderousVolley:
            return ["The ball drops out of the sky and \(S) volleys it straight into the net.",
                    "\(S) watches it all the way and hits a volley that nearly bursts the net.",
                    "A clearance comes out, \(S) meets it on the volley, and \(K) has no chance.",
                    "Technique of the highest order: \(S) volleys it first time into the corner.",
                    "\(S) leans back, keeps it down, and smashes the volley in off the underside of the bar.",
                    "What a hit! \(S) catches the volley perfectly from the edge of the area.",
                    "\(S) meets the dropping ball with a thunderous volley. \(K) didn't see it.",
                    "The ball sits up for \(S), and he lashes a volley past \(K)."]
        case .deflectedStrike:
            return ["\(S) shoots, it takes a big deflection off a defender, and \(K) is wrong-footed.",
                    "A wicked deflection takes \(S)'s shot away from \(K) and into the net.",
                    "\(S)'s effort was going wide, until it hit a \(o) leg and looped in.",
                    "Luck is on \(c)'s side. \(S)'s shot clips a defender and spins past \(K).",
                    "\(S) hits it hard and low, it flicks off a boot, and \(K) is stranded.",
                    "\(K) had it covered until the deflection. \(S) won't care how it went in.",
                    "\(S) tries his luck, and a \(o) defender helps it on its way. Goal!",
                    "The deflection does for \(K), but \(S) deserves credit for having a go."]
        case .counterAttackBreakaway:
            return ["\(c) break at speed from a corner for \(o), and \(S) finishes the counter-attack.",
                    "From defending their own box to scoring in ten seconds: \(S) ends a lightning counter.",
                    "\(o) are caught with too many men forward, and \(S) punishes them on the break.",
                    "A devastating counter-attack! \(S) is played through and beats \(K).",
                    "\(c) win it back and go. Three passes later, \(S) is scoring.",
                    "\(S) sprints clear on the break and keeps his composure to finish.",
                    "\(o) lose it in midfield and \(c) are off. \(S) completes the break with a low finish.",
                    "The counter is on, and \(S) races into the space to slot it past \(K)."]
        case .divingHeader:
            return ["\(S) launches himself at \(a)'s low cross and heads it in!",
                    "A brave diving header from \(S), right in among the boots.",
                    "\(S) throws himself full length to meet the cross\(from). What commitment!",
                    "The cross\(from) is at knee height, so \(S) dives and heads it past \(K).",
                    "\(S) flies through the air to nod in \(a)'s delivery. Spectacular.",
                    "Full stretch, eyes open, and \(S)'s diving header beats \(K).",
                    "\(S) dives in front of the defender and glances \(a)'s cross home.",
                    "A diving header from \(S), and \(K) is beaten at his near post."]
        case .sideFootCurler:
            return ["\(S) opens up his body and curls it into the far corner with the side of his foot.",
                    "Placement, not power: \(S) side-foots it around \(K) and in.",
                    "\(S) bends it beautifully from the corner of the box, inside the far post.",
                    "A trademark finish from \(S): cut inside, curl it, goal.",
                    "\(S) caresses the ball with the inside of his boot and it curls past \(K).",
                    "\(S) shapes it from right to left and it creeps inside the post.",
                    "A lovely curling effort from \(S). \(K) dives but can't reach it.",
                    "\(S) bends it around the last defender and into the bottom corner."]
        case .oneOnOneFinish:
            return ["\(S) is through on \(K), stays calm, and slides it under him.",
                    "One on one, \(S) sells \(K) a dummy, goes round him and scores.",
                    "\(S) gets in behind the \(o) line and finishes like a striker who expects to score.",
                    "Clean through, \(S) picks his spot early and rolls it into the corner.",
                    "\(S) goes one on one with \(K) and wins the duel, low to his left.",
                    "\(S) times his run to beat the offside trap and finishes past \(K).",
                    "Through on goal, \(S) opens his body and passes it into the far corner.",
                    "\(S) races clear and doesn't let \(K) settle. Shot, goal."]
        case .bicycleKick:
            return ["AN OVERHEAD KICK! \(S) leaves the ground and volleys it in upside down!",
                    "\(S) with his back to goal, and he goes for the bicycle kick. It flies in!",
                    "Unbelievable from \(S)! A scissor-kick from the penalty spot beats \(K).",
                    "The cross\(from) is behind him, so \(S) goes over the top of it. What a goal!",
                    "\(S) attempts the spectacular, and pulls it off. An overhead kick past \(K).",
                    "People will be talking about this for a long time. \(S) scores with a bicycle kick.",
                    "Acrobatics from \(S)! He meets the ball in mid-air and it rockets in.",
                    "\(S) throws his legs over his head and the ball loops beyond \(K)."]
        case .cutback:
            return ["\(A) gets to the byline and cuts it back for \(S) to sweep home.",
                    "\(a) pulls it back to the penalty spot, and \(S) hits it first time into the net.",
                    "A clever cut-back from \(A) finds \(S) unmarked, and he makes no mistake.",
                    "\(A) dribbles to the edge of the six-yard box and lays it back for \(S) to score.",
                    "The cut-back\(from) is perfect, and \(S) arrives late to finish.",
                    "\(a) beats his man and cuts it back. \(S) side-foots it past \(K).",
                    "\(o) are drawn to the ball, \(a) cuts it back, and \(S) is wide open. Goal.",
                    "\(A) squares it back across the box, and \(S) guides it into the corner."]
        case .nearPostFinish:
            return ["\(S) darts to the near post and flicks \(a)'s cross past \(K).",
                    "\(K) expects the cross to go long, but \(S) gets in front at the near post and scores.",
                    "A sharp run to the near post from \(S), and a sharp finish from \(a)'s ball.",
                    "\(S) steals in at the near post and diverts \(a)'s low cross into the roof of the net.",
                    "The cross\(from) is fired in hard, and \(S) only needs a touch at the near post.",
                    "\(S) beats his marker to the near post and turns it in.",
                    "\(K) is beaten at his near post. \(S) got there first.",
                    "\(S) attacks the near post and sends \(a)'s ball past \(K) at close range."]
        case .nutmegKeeper:
            return ["\(S) goes through \(K)'s legs! Embarrassing for the keeper.",
                    "\(K) comes out, opens his legs, and \(S) slides it straight through them.",
                    "A nutmeg on the keeper! \(S) slips it between \(K)'s legs.",
                    "\(S) spots the gap and rolls it through \(K)'s legs. Cheeky.",
                    "\(K) spreads himself, but leaves a gap between his legs, and \(S) finds it.",
                    "\(S) keeps it low, and it squeezes between \(K)'s legs and in.",
                    "There's nowhere to go, so \(S) goes through \(K). Nutmeg!",
                    "\(K) will want to forget this. \(S) nutmegs him from eight yards."]
        case .firstTimeFinish:
            return ["\(A) lays it off and \(S) hits it first time past \(K).",
                    "No touch needed: \(S) meets \(a)'s pass with a first-time finish into the corner.",
                    "\(S) strikes it first time from \(a)'s pass, and \(K) can't react.",
                    "A first-time finish from \(S). He was set before \(a)'s pass even arrived.",
                    "\(a)'s ball is on the move, and \(S) sweeps it in without breaking stride.",
                    "\(S) doesn't take a touch. He just hits it, and it's in.",
                    "The pass\(from) rolls into \(s)'s path and he drills it first time.",
                    "\(S) meets \(a)'s low ball first time and finds the bottom corner."]
        case .goalmouthScramble:
            return ["Chaos in the box! The ball pinballs around and \(S) eventually forces it in.",
                    "Three blocks, a save, and finally \(S) scrambles it over the line.",
                    "Nobody in the \(o) box can clear it, and \(S) bundles it in.",
                    "It's ugly, it's messy, and \(c) will take it. \(S) toe-pokes it home.",
                    "The ball bounces around the six-yard box until \(S) jabs it past \(K).",
                    "A goalmouth scramble, and \(S) gets the last touch. Goal!",
                    "Bodies everywhere, and \(S) finds a way through them to score.",
                    "\(K) is down, the defenders are down, and \(S) prods it in."]
        case .pressingTurnover:
            return ["\(S) presses the defender, wins the ball and scores. Punishment for dawdling.",
                    "\(o) try to play out from the back and \(S) intercepts. He finishes it himself.",
                    "\(S) hunts the ball down, nicks it off the centre-back and beats \(K).",
                    "A sloppy pass from \(o)'s defence, \(S) reads it, and it's a goal.",
                    "The pressing pays off. \(S) steals it on the edge of the box and scores.",
                    "\(K) plays it short, \(S) closes it down, wins it and scores.",
                    "\(S) never gives up the chase, robs a defender and slots it home.",
                    "A defender takes one touch too many, and \(S) makes him pay."]
        case .backheelFlick:
            return ["A BACKHEEL! \(S) flicks \(a)'s cross in with his heel!",
                    "\(S) has his back to goal, so he backheels it. It rolls past \(K)!",
                    "Outrageous from \(S): a backheel flick from \(a)'s pass, and it's in.",
                    "\(S) improvises with a backheel at the near post and beats \(K).",
                    "\(a) drives it across, and \(S) redirects it into the net with his heel.",
                    "The ball goes behind \(S), so he flicks it with his heel. It goes in!",
                    "Pure instinct from \(S), a backheel that wrong-foots \(K).",
                    "\(S) scores with a cheeky backheel from \(a)'s low ball."]
        case .overlapCross:
            return ["\(A) overlaps down the flank, crosses, and \(S) finishes it off.",
                    "\(A) bombs down the wing and puts in a cross for \(S) to convert.",
                    "\(a)'s overlapping run creates the space, and his cross finds \(S).",
                    "\(A) gets round the outside and delivers a cross that \(S) turns in.",
                    "A wing move: \(a) overlaps, crosses, and \(S) scores.",
                    "\(S) finishes off a lovely move down the flank, ending with \(a)'s cross.",
                    "\(a) is in acres of space on the overlap. His cross is turned in by \(S).",
                    "\(c) go down the wing, \(a) whips it in, and \(S) is there."]
        case .lobFromDistance:
            return ["\(S) spots \(K) off his line and lobs him from 40 yards!",
                    "From long range, \(S) chips \(K). It drops just under the bar.",
                    "\(K) is caught out of his goal, and \(S) punishes him with a long-range lob.",
                    "Audacious! \(S) tries it from distance and \(K) can't get back in time.",
                    "\(S) looks up, sees \(K) wandering, and loops it over him from way out.",
                    "A lob from near the halfway line! \(S) makes \(K) look foolish.",
                    "\(S) floats it over \(K) from distance. A moment of genius.",
                    "\(K) scrambles back, but \(S)'s lob from range is already in."]
        case .tikiTakaMove:
            return ["\(c) keep the ball for a minute, then \(A) slips in \(S) to finish.",
                    "Pass, pass, pass, and \(S) finishes off a lovely team move.",
                    "\(o) chase shadows as \(c) pass around them. \(S) applies the finish.",
                    "Short passes, quick feet, and \(a) plays in \(S) to score.",
                    "Every \(c) player touches it, and \(S) scores at the end of the move.",
                    "\(A) and \(S) play a one-two on the edge of the box, and \(S) finishes.",
                    "That's a goal to frame: \(c) pass their way through \(o) and \(S) scores.",
                    "\(c) move it from one side to the other, \(a) finds \(S), goal."]
        case .driveIntoBox:
            return ["\(S) drives at the \(o) defence, nobody tackles him, and he shoots low past \(K).",
                    "\(S) carries the ball into the box and fires into the far corner.",
                    "A driving run from \(S), and he finishes it off with a firm shot.",
                    "\(S) powers past one challenge into the area and beats \(K).",
                    "\(S) runs at the back line, they retreat, and he shoots from the edge of the box. Goal.",
                    "\(S) bursts through the middle and finishes with real power.",
                    "\(o) back off, and \(S) keeps going until he can shoot. It's in.",
                    "\(S) muscles his way into the box and hammers it past \(K)."]
        }
    }
}
