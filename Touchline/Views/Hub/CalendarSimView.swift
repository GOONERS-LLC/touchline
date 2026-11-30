//
//  CalendarSimView.swift
//  Touchline
//
//  The Calendar, from Home: your next fixtures, and simulate ahead as far as
//  you like (the next match, a few matches, a date, the end of the season or
//  several seasons). Your matches get instant results; it stops for anything
//  that needs you. The screen stays live while it runs, and Stop works at
//  any moment.
//

import SwiftUI

struct CalendarSimView: View {
    @Environment(GameState.self) private var gameState

    @State private var running = false
    @State private var stopRequested = false
    @State private var ticker: [String] = []
    @State private var status: String?
    @State private var stopForMail = true
    @State private var stopOnDeadline = true
    @State private var seasons = 2
    @State private var targetDate = Date()

    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private var today: Date { Self.parser.date(from: gameState.season.currentDate) ?? Date() }

    private var upcoming: [Fixture] {
        guard let uid = gameState.userClubId else { return [] }
        return Array(gameState.season.upcomingFixtures(forClub: uid).prefix(5))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(DashboardView.longDate(gameState.season.currentDate))
                        .font(.title3.weight(.bold))
                    if running {
                        Text("Simulating…").font(.subheadline).foregroundStyle(.secondary)
                    } else if let status {
                        Text(status).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                if running {
                    HStack {
                        ProgressView()
                        Spacer()
                        Button("Stop", role: .destructive) { stopRequested = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }

            if !running {
                Section(header: Text("Coming up")) {
                    if upcoming.isEmpty {
                        Text("No more fixtures this season.").foregroundStyle(.secondary)
                    }
                    ForEach(upcoming) { fixture in
                        if let uid = gameState.userClubId {
                            FixtureCardRow(fixture: fixture, userClubId: uid,
                                           derbyName: gameState.derbyName(for: fixture))
                        }
                    }
                }

                Section(header: Text("Simulate"),
                        footer: Text("Your matches get an instant result; every other match plays as normal.")) {
                    Button("To the Next Match") { run(.matches(1)) }
                    Button("The Next 5 Matches") { run(.matches(5)) }
                    Button("To the End of the Season") { run(.endOfSeason) }
                    DatePicker("To a date", selection: $targetDate,
                               in: today...today.addingTimeInterval(400 * 86_400), displayedComponents: .date)
                    Button("Simulate to \(targetDate.formatted(date: .abbreviated, time: .omitted))") {
                        run(.date(Self.parser.string(from: targetDate)))
                    }
                    Stepper("\(seasons) seasons", value: $seasons, in: 1...20)
                    Button("Simulate \(seasons) \(seasons == 1 ? "Season" : "Seasons")") { run(.seasons(seasons)) }
                }

                Section(header: Text("Stop for")) {
                    Toggle("Bids, the board, contracts and injuries", isOn: $stopForMail)
                    if gameState.gameMode == .manageClub {
                        Toggle("Transfer deadline day", isOn: $stopOnDeadline)
                    }
                }
            }

            if !ticker.isEmpty {
                Section(header: Text("Results")) {
                    ForEach(Array(ticker.prefix(60).enumerated()), id: \.offset) { _, line in
                        Text(line).font(.subheadline)
                    }
                }
            }
        }
        .stadiumBackground()
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { targetDate = today }
        .onDisappear { stopRequested = true }
    }

    /// Runs the simulation a step at a time, yielding between steps so the
    /// screen stays responsive and Stop works at once.
    private func run(_ target: GameState.SimTarget) {
        guard !running else { return }
        running = true
        stopRequested = false
        status = nil
        ticker = []
        Task { @MainActor in
            var seen = Set(gameState.news.map(\.id))
            var played = 0
            var seasonsDone = 0
            var stop = "Done."
            var steps = 0
            // Work in slices of about 45 ms, then let one frame draw. Before,
            // every single day redrew the whole screen stack (Home included),
            // which cost more than the simulation itself.
            var sliceStart = Date()
            while steps < 20_000 {
                if Date().timeIntervalSince(sliceStart) > 0.045 {
                    try? await Task.sleep(nanoseconds: 16_000_000)
                    sliceStart = Date()
                }
                if stopRequested { stop = "Stopped."; break }
                if case .date(let d) = target, gameState.season.currentDate >= d {
                    stop = "Reached \(DashboardView.longDate(d))."
                    break
                }
                if gameState.isEndOfSeason {
                    if case .seasons(let n) = target, seasonsDone + 1 < n {
                        seasonsDone += 1
                        gameState.startNewSeason()
                        ticker.insert("A new season begins: \(gameState.season.year).", at: 0)
                        continue
                    }
                    stop = "The season is over. Your season review is waiting on Home."
                    break
                }
                if gameState.gameMode == .manageClub && gameState.isUnemployed {
                    stop = "You've been sacked."
                    break
                }
                if gameState.deadlineDayDue {
                    if stopOnDeadline {
                        stop = "It's transfer deadline day. Play it from Home."
                        break
                    }
                    gameState.playWholeDeadlineDay()
                }
                if let line = gameState.simulateAheadStep() {
                    ticker.insert(line, at: 0)
                    played += 1
                    if case .matches(let n) = target, played >= n { stop = "Done: \(played) \(played == 1 ? "match" : "matches") played."; break }
                }
                if stopForMail {
                    // New mail is inserted at the top, so only the head of the
                    // list needs checking (it used to scan all 1,400 items daily).
                    let fresh = Array(gameState.news.prefix(while: { !seen.contains($0.id) }))
                    for item in fresh { seen.insert(item.id) }
                    if let important = fresh.first(where: { gameState.isImportantMail($0) }) {
                        stop = "Stopped for: \(important.headline). Check your inbox."
                        break
                    }
                }
                steps += 1
            }
            try? SaveManager.shared.autoSave(gameState: gameState)
            running = false
            status = stop
            UIAccessibility.post(notification: .announcement, argument: stop + (played > 0 ? " \(played) matches played." : ""))
        }
    }
}
