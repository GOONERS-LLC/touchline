//
//  CalendarAdvanceView.swift
//  Touchline
//
//  The animated calendar shown when the manager presses Continue: the days
//  tick by one at a time on a week strip with a progress bar, and nothing
//  else (no results or news), until match day arrives. Skip jumps straight there.
//

import SwiftUI

struct CalendarAdvanceView: View {
    @Environment(GameState.self) private var gameState
    /// Called once the calendar stops: `true` when match day has arrived.
    let onFinish: (Bool) -> Void

    @State private var currentDate = ""
    @State private var startDate = ""
    @State private var targetDate = ""
    @State private var seenNews: Set<UUID> = []
    @State private var arrived = false
    @State private var finished = false
    /// Important new mail the calendar has stopped for.
    @State private var pausedMail: [NewsItem] = []

    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private func date(_ string: String) -> Date? { Self.parser.date(from: string) }

    private var progress: Double {
        guard let start = date(startDate), let end = date(targetDate), let now = date(currentDate) else { return 0 }
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        return min(1, max(0, now.timeIntervalSince(start) / total))
    }

    var body: some View {
        VStack(spacing: 20) {
            header
            weekStrip
            ProgressView(value: progress)
                .tint(Color.accentColor)
                .animation(.easeInOut(duration: 0.25), value: progress)
                .accessibilityLabel("Progress to match day")
            Spacer(minLength: 0)
            Button {
                skip()
            } label: {
                Text(arrived ? "Match Day!" : "Skip to Match Day")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .disabled(finished)
        }
        .padding()
        .stadiumBackground()
        .task { await run() }
        .sheet(isPresented: Binding(get: { !pausedMail.isEmpty }, set: { if !$0 { closeMail() } })) {
            NavigationStack {
                List {
                    Section {
                        Text("The calendar has paused. Close this window to carry on.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(pausedMail) { item in
                        MailRow(item: item)
                    }
                }
                .navigationTitle(pausedMail.count == 1 ? "New Mail" : "\(pausedMail.count) New Messages")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Continue") { closeMail() }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func closeMail() {
        for item in pausedMail { gameState.markMailRead(id: item.id) }
        pausedMail = []
    }

    /// Mail worth stopping the calendar for: anything needing a decision,
    /// the board, contracts, injuries and the club's own transfer business.
    private func isImportant(_ item: NewsItem) -> Bool {
        // Any transfer bid or reply about one of our deals.
        if item.transferOfferId != nil { return true }
        // The coach's report on who has improved (or slipped) in training.
        if item.sender == "First-Team Coach" { return true }
        switch item.category {
        case .board, .contractExpiry, .injury: return true
        case .transfer:
            return !["Transfer Desk", "Club News Desk"].contains(item.sender)
        case .general:
            return item.sender == "Medical Department"
        default:
            return false
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 6) {
            Text(arrived ? "MATCH DAY" : "ADVANCING")
                .font(.caption.weight(.bold))
                .tracking(2)
                .foregroundStyle(arrived ? Color.winGreen : .secondary)
            Text(longDate(currentDate))
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .animation(.snappy, value: currentDate)
            if let fixture = gameState.nextUserFixture, let uid = gameState.userClubId,
               let opponentId = fixture.opponentId(for: uid), let opponent = gameState.club(withId: opponentId) {
                HStack(spacing: 8) {
                    CrestView(club: opponent, size: 22)
                    Text("\(fixture.homeClubId == uid ? "vs" : "at") \(opponent.name)")
                        .font(.subheadline.weight(.semibold))
                    Text("· \(shortDate(fixture.date))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(fixture.cupRound.map { "\(fixture.competition) • \($0)" } ?? fixture.competition)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }

    private var weekStrip: some View {
        let days = stripDays()
        return HStack(spacing: 6) {
            ForEach(days, id: \.self) { day in
                let isToday = day == currentDate
                let isMatch = day == targetDate
                let isPast = day < currentDate
                VStack(spacing: 4) {
                    Text(weekdayLetter(day))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(dayNumber(day))
                        .font(.headline.monospacedDigit())
                    Image(systemName: isMatch ? "soccerball" : "circle.fill").accessibilityHidden(true)
                        .font(.system(size: isMatch ? 12 : 4))
                        .foregroundStyle(isMatch ? Color.winGreen : (isPast ? Color.secondary : Color.clear))
                }
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(isToday ? Color.accentColor.opacity(0.9) : Color(UIColor.secondarySystemGroupedBackground))
                .foregroundStyle(isToday ? Color.white : Color.primary)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .scaleEffect(isToday ? 1.08 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentDate)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today is \(longDate(currentDate)). Match day is \(longDate(targetDate)).")
    }

    // MARK: - Driving the calendar

    private func run() async {
        currentDate = gameState.season.currentDate
        startDate = currentDate
        targetDate = gameState.nextUserFixture?.date ?? currentDate
        seenNews = Set(gameState.news.map { $0.id })
        while !finished && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(120))
            // Hold the calendar while new mail is open.
            while !pausedMail.isEmpty && !finished && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
            }
            if finished || Task.isCancelled { return }
            let step = gameState.advanceCalendarOneDay()
            collectEvents()
            switch step {
            case .advanced(let date):
                currentDate = date
                // Transfer deadline day: stop here and play it.
                if gameState.deadlineDayDue {
                    try? await Task.sleep(for: .milliseconds(600))
                    finish(false)
                    return
                }
                // The next fixture can change (e.g. a European tie scheduled).
                if let next = gameState.nextUserFixture?.date, next != targetDate {
                    targetDate = next
                    startDate = min(startDate, currentDate)
                }
            case .matchDay:
                currentDate = targetDate
                arrived = true
                try? await Task.sleep(for: .milliseconds(450))
                finish(true)
                return
            case .seasonOver:
                finish(false)
                return
            }
        }
    }

    private func skip() {
        guard !finished else { return }
        if arrived { finish(true); return }
        finished = true
        // Skipping still stops on transfer deadline day. Runs on a
        // background copy so the screen never freezes.
        let manages = gameState.gameMode == .manageClub
        Task {
            var reached = false
            await gameState.performInBackground("Moving to the next match…") { game in
                reached = manages ? game.advanceToMatchOrDeadline() : game.advanceCalendar()
            }
            onFinish(reached)
        }
    }

    private func finish(_ reachedMatch: Bool) {
        guard !finished else { return }
        finished = true
        onFinish(reachedMatch)
    }

    /// The calendar shows no results or news: only important new mail is
    /// picked out, to pause on when that setting is on. New mail sits at
    /// the top of the inbox, so only the unseen head is read.
    private func collectEvents() {
        guard gameState.matchSettings.pauseCalendarForMail, !finished else { return }
        var important: [NewsItem] = []
        for item in gameState.news {
            if seenNews.contains(item.id) { break }
            seenNews.insert(item.id)
            if isImportant(item) { important.append(item) }
        }
        if !important.isEmpty { pausedMail = important }
    }

    // MARK: - Date helpers

    private func stripDays() -> [String] {
        guard let now = date(currentDate) else { return [] }
        // Seven days, starting a day before today so the next days are visible.
        return (-1...5).compactMap { offset in
            Calendar.current.date(byAdding: .day, value: offset, to: now).map { Self.parser.string(from: $0) }
        }
    }

    private func formatted(_ string: String, _ format: String) -> String {
        guard let d = date(string) else { return string }
        let f = DateFormatter()
        f.dateFormat = format
        return f.string(from: d)
    }

    private func longDate(_ s: String) -> String { formatted(s, "EEE d MMM yyyy") }
    private func shortDate(_ s: String) -> String { formatted(s, "EEE d MMM") }
    private func weekdayLetter(_ s: String) -> String { formatted(s, "EEEEE") }
    private func dayNumber(_ s: String) -> String { formatted(s, "d") }
}
