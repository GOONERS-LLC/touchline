//
//  PlayStats.swift
//  Touchline
//
//  How long and how often this career has been played: time with the app
//  open, sessions, seasons finished and matches managed.
//

import Foundation

public struct PlayStats: Codable, Hashable {
    /// Seconds with the app open on this career, up to the last pause.
    public var seconds: Double = 0
    /// Times the career was opened (launches and returns from the background).
    public var sessions: Int = 0
    /// Seasons finished.
    public var seasons: Int = 0
    /// Matches managed in seasons already finished.
    public var matchesBefore: Int = 0

    public init() {}

    /// For saves from before this was tracked: seasons and matches from the
    /// manager's record. Time and sessions start from zero.
    init(history: [ManagerSeasonRecord]) {
        seasons = history.count
        matchesBefore = history.reduce(0) { $0 + $1.played }
    }

    /// "12h 05m", or "45m" under an hour.
    public static func format(_ seconds: Double) -> String {
        let total = Int(seconds) / 60
        let h = total / 60, m = total % 60
        return h > 0 ? "\(h)h \(String(format: "%02d", m))m" : "\(m)m"
    }
}

extension GameState {
    /// The app came to the front: the clock runs again. Counts a session
    /// when there is a career to play.
    public func startPlayClock(countSession: Bool = true) {
        // Already running: a short interruption (Control Centre, a call
        // banner) is not a new session.
        guard playingSince == nil else { return }
        playingSince = Date()
        if countSession, hasStartedCareer { playStats.sessions += 1 }
    }

    /// The app went to the background: banks the time since the clock started.
    public func stopPlayClock() {
        guard let since = playingSince else { return }
        if hasStartedCareer { playStats.seconds += Date().timeIntervalSince(since) }
        playingSince = nil
    }

    /// Time played including the session running now.
    public var secondsPlayed: Double {
        playStats.seconds + (playingSince.map { Date().timeIntervalSince($0) } ?? 0)
    }

    /// Matches managed in every season, this one included.
    public var matchesManaged: Int {
        playStats.matchesBefore + (userClub?.seasonResults.count ?? 0)
    }
}
