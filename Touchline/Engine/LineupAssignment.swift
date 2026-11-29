import Foundation

/// Maximum-weight assignment of distinct players to formation slots.
/// Rows are slots, columns are players, with at least as many players as slots.
enum LineupAssignment {
    static func bestPlayers(for scores: [[Double]]) -> [Int] {
        guard let playerCount = scores.first?.count, playerCount >= scores.count else { return [] }

        // The Hungarian algorithm uses index zero as a temporary unmatched
        // column. Potentials keep reduced costs nonnegative as slots are added.
        let slotCount = scores.count
        var slotPotential = [Double](repeating: 0, count: slotCount + 1)
        var playerPotential = [Double](repeating: 0, count: playerCount + 1)
        var owner = [Int](repeating: 0, count: playerCount + 1)
        var previous = [Int](repeating: 0, count: playerCount + 1)
        for slot in 1...slotCount {
            owner[0] = slot
            var player = 0
            var distance = [Double](repeating: .infinity, count: playerCount + 1)
            var visited = [Bool](repeating: false, count: playerCount + 1)
            repeat {
                visited[player] = true
                let activeSlot = owner[player]
                var adjustment = Double.infinity
                var next = 0
                for candidate in 1...playerCount where !visited[candidate] {
                    let cost = -scores[activeSlot - 1][candidate - 1]
                    let reduced = cost - slotPotential[activeSlot] - playerPotential[candidate]
                    if reduced < distance[candidate] {
                        distance[candidate] = reduced
                        previous[candidate] = player
                    }
                    if distance[candidate] < adjustment {
                        adjustment = distance[candidate]
                        next = candidate
                    }
                }
                for candidate in 0...playerCount {
                    if visited[candidate] {
                        slotPotential[owner[candidate]] += adjustment
                        playerPotential[candidate] -= adjustment
                    } else {
                        distance[candidate] -= adjustment
                    }
                }
                player = next
            } while owner[player] != 0

            repeat {
                let predecessor = previous[player]
                owner[player] = owner[predecessor]
                player = predecessor
            } while player != 0
        }

        var lineup = [Int](repeating: 0, count: slotCount)
        for player in 1...playerCount where owner[player] != 0 {
            lineup[owner[player] - 1] = player - 1
        }
        return lineup
    }
}
