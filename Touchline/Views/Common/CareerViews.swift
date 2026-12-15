//
//  CareerViews.swift
//  Touchline
//
//  Screens and sections for the newer career features: decisions on Home,
//  the training week, mentoring, the Youth Cup, club legends, and the
//  manager's badges, awards and head-to-head records.
//

import SwiftUI

// MARK: - Decisions on Home

/// Whatever is waiting for an answer. The outcome replaces the card.
struct DecisionCards: View {
    @Environment(GameState.self) private var gameState
    @State private var outcome: String?

    private func icon(_ kind: DecisionKind) -> String {
        switch kind {
        case .rumour: return "newspaper.fill"
        case .shirtNumber: return "tshirt.fill"
        case .teamMeeting: return "person.3.fill"
        case .fight: return "exclamationmark.triangle.fill"
        case .scandal: return "moon.stars.fill"
        case .testimonial, .tribute: return "star.fill"
        case .returningPlayer: return "figure.walk.arrival"
        case .charityMatch: return "heart.fill"
        }
    }

    var body: some View {
        // The stack stays when the last card goes, so its answer still shows.
        VStack(spacing: 12) {
        ForEach(gameState.openDecisions) { card in
            GFEventCard(title: card.title, icon: icon(card.kind)) {
                VStack(spacing: 8) {
                    Text(card.body)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(card.options.enumerated()), id: \.offset) { index, option in
                        Button {
                            let result = gameState.answer(card.id, option: index)
                            outcome = result.isEmpty ? nil : result
                            try? SaveManager.shared.autoSave(gameState: gameState)
                        } label: {
                            GFChoiceRow(title: option.title, detail: option.detail)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(option.title). \(option.detail)")
                    }
                    Text("Answer within \(card.weeksLeft) week\(card.weeksLeft == 1 ? "" : "s").")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .contain)
        }
        }
        .alert("What Happened", isPresented: Binding(get: { outcome != nil }, set: { if !$0 { outcome = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(outcome ?? "")
        }
    }
}

// MARK: - Training week and mentoring

struct TrainingWeekSection: View {
    @Environment(GameState.self) private var gameState
    private static let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]

    private func signed(_ v: Double) -> String { String(format: "%@%.1f", v > 0 ? "+" : "", v) }

    var body: some View {
        let planned = gameState.extras.trainingWeek.count == 5
        Section {
            Toggle("Plan the week yourself", isOn: Binding(
                get: { planned },
                set: { gameState.extras.trainingWeek = $0 ? GameState.usualTrainingWeek : [] }))
            if planned {
                ForEach(0..<5, id: \.self) { index in
                    Picker(Self.days[index], selection: Binding(
                        get: { gameState.extras.trainingWeek.indices.contains(index) ? gameState.extras.trainingWeek[index] : .rest },
                        set: { gameState.setTrainingDay(index, to: $0) })) {
                        ForEach(TrainingDay.allCases) { Text($0.title).tag($0) }
                    }
                }
                let effect = gameState.trainingWeekEffect
                LabeledContent("Effect each week", value: "Fitness \(signed(effect.fitness)), sharpness \(signed(effect.sharpness))")
            }
        } header: {
            Text("Training Week")
        } footer: {
            Text(planned
                 ? TrainingDay.allCases.map { "\($0.title): \($0.detail)." }.joined(separator: " ")
                 : "Your coaches plan an ordinary week with no extra effect. Plan it yourself to trade fitness for sharpness, or to bring on younger players.")
        }
    }
}

struct MentoringSection: View {
    @Environment(GameState.self) private var gameState
    @State private var mentor: UUID?

    var body: some View {
        let club = gameState.userClub
        Section {
            ForEach(gameState.extras.mentoring) { pair in
                if let teacher = club?.player(withId: pair.mentorId), let pupil = club?.player(withId: pair.pupilId) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(teacher.fullName) and \(pupil.fullName)").font(.subheadline.weight(.semibold))
                            Text("\(teacher.lastName) \(gameState.mentorEffect(of: teacher))").font(.caption).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                        Spacer()
                        Button("Stop") { gameState.stopMentoring(pupil: pair.pupilId) }
                            .buttonStyle(.bordered)
                            .accessibilityLabel("Stop \(teacher.fullName) mentoring \(pupil.fullName)")
                    }
                }
            }
            if gameState.extras.mentoring.count < GameState.mentorLimit {
                let mentors = gameState.possibleMentors, pupils = gameState.possiblePupils
                if mentors.isEmpty || pupils.isEmpty {
                    Text("You need a player of 28 or more and one of 21 or under who are free.")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    let chosen = mentors.first { $0.id == mentor } ?? mentors[0]
                    Menu {
                        ForEach(mentors) { p in
                            Button("\(p.fullName), leadership \(p.attributes.leadership), \(gameState.mentorEffect(of: p))") { mentor = p.id }
                        }
                    } label: {
                        LabeledContent("Mentor", value: "\(chosen.fullName), leadership \(chosen.attributes.leadership)")
                    }
                    Menu("Choose His Pupil") {
                        ForEach(pupils) { p in
                            Button("\(p.fullName) (\(p.primaryPosition.abbreviation), \(p.age))") {
                                gameState.startMentoring(mentor: chosen.id, pupil: p.id)
                                mentor = nil
                                AccessibilityNotification.Announcement("\(chosen.fullName) is now \(p.fullName)'s mentor").post()
                            }
                        }
                    }
                }
            }
        } header: {
            Text("Mentoring (\(gameState.extras.mentoring.count) of \(GameState.mentorLimit))")
        } footer: {
            Text("Each month the youngster's leadership, work rate, teamwork and composure move up to 2 points towards his mentor's, which can change his character. There is also a 10% chance a month that he improves, 20% with a mentor of 75 leadership or more.")
        }
    }
}

// MARK: - Youth Cup

struct YouthCupSection: View {
    @Environment(GameState.self) private var gameState

    var body: some View {
        Section {
            if let cup = gameState.extras.youthCup, let mine = gameState.userClubId {
                if cup.season != gameState.season.year {
                    Text("The draw is made in October.").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(cup.rounds) { round in
                    DisclosureGroup(title(round, mine)) {
                        ForEach(round.ties) { tie in
                            let home = gameState.clubName(for: tie.homeId), away = gameState.clubName(for: tie.awayId)
                            let pens = tie.homeGoals == tie.awayGoals ? " (\(gameState.clubName(for: tie.winnerId)) on penalties)" : ""
                            Text("\(home) \(tie.homeGoals)-\(tie.awayGoals) \(away)\(pens)")
                                .font(.subheadline)
                                .fontWeight(tie.homeId == mine || tie.awayId == mine ? .bold : .regular)
                        }
                    }
                }
                if let winner = cup.winnerId {
                    LabeledContent("Winners \(cup.season)", value: gameState.clubName(for: winner))
                } else if let at = cup.alive.firstIndex(of: mine), let next = cup.nextRound {
                    LabeledContent("Next: \(next)", value: "vs \(gameState.clubName(for: cup.alive[at % 2 == 0 ? at + 1 : at - 1]))")
                } else {
                    Text("Our academy is out this season.").font(.subheadline).foregroundStyle(.secondary)
                }
            } else {
                Text("Sixteen academies, drawn in October.").font(.subheadline).foregroundStyle(.secondary)
            }
            if !gameState.extras.youthCupWins.isEmpty {
                LabeledContent("Won", value: gameState.extras.youthCupWins.joined(separator: ", "))
            }
        } header: {
            Text("Youth Cup")
        } footer: {
            Text("Rounds are in November, January, March and April. The side is your eight best prospects in the academy. Each win improves one of them, and winning the cup raises everyone's potential.")
        }
    }

    private func title(_ round: YouthCup.Round, _ mine: UUID) -> String {
        guard let tie = round.ties.first(where: { $0.homeId == mine || $0.awayId == mine }) else { return round.name }
        let atHome = tie.homeId == mine
        return "\(round.name): \(tie.winnerId == mine ? "won" : "lost") \(atHome ? tie.homeGoals : tie.awayGoals)-\(atHome ? tie.awayGoals : tie.homeGoals)"
    }
}

// MARK: - Legends

struct LegendExtrasSections: View {
    @Environment(GameState.self) private var gameState
    @State private var message: String?

    var body: some View {
        let eleven = gameState.allTimeEleven()
        if !eleven.isEmpty {
            Section {
                ForEach(eleven) { legend in
                    LabeledContent("\(legend.position)  \(legend.name)", value: "best \(legend.bestRating), \(legend.appearances) games")
                }
            } header: {
                Text("All-Time Eleven (\(eleven.count) of 11)")
            } footer: {
                Text("Chosen from everyone with 10 games or more since you arrived: best rating first, then games and goals.")
            }
            // Here because the honours section goes once nobody is left in it.
            .alert("Club Legends", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(message ?? "") }
        }
        if !gameState.clubTributes.isEmpty {
            Section("Statues and Stands") {
                ForEach(gameState.clubTributes) { tribute in
                    LabeledContent(tribute.kind == .statue ? "Statue of \(tribute.playerName)" : "\(tribute.playerName) Stand", value: tribute.season)
                }
            }
        }
        if let club = gameState.userClub {
            let due = gameState.history.legends(for: club.id).filter {
                gameState.canHonour($0, with: .statue) || gameState.canHonour($0, with: .stand)
            }
            if !due.isEmpty {
                Section {
                    ForEach(due.prefix(10)) { legend in
                        Menu {
                            Button("Build a statue (\(Player.formatCurrency(gameState.statueCost)))") { message = gameState.honour(legend, with: .statue) }
                                .disabled(!gameState.canHonour(legend, with: .statue))
                            Button("Name a stand after him (free)") { message = gameState.honour(legend, with: .stand) }
                                .disabled(!gameState.canHonour(legend, with: .stand))
                        } label: {
                            LabeledContent(legend.name, value: "\(legend.appearances) games, honour him")
                        }
                    }
                } header: {
                    Text("Honour a Former Player")
                } footer: {
                    Text("A statue brings in about \(Player.formatCurrency(gameState.weeklyTributeIncome(.statue))) a week and a named stand \(Player.formatCurrency(gameState.weeklyTributeIncome(.stand))).")
                }
            }
        }
        let working = gameState.extras.retired.filter { $0.job != nil }
        if !working.isEmpty {
            Section("Where Are They Now") {
                ForEach(working.reversed()) { old in LabeledContent(old.name, value: old.job ?? "") }
            }
        }
    }
}

// MARK: - The manager's record

struct ManagerCareerSections: View {
    @Environment(GameState.self) private var gameState
    @State private var problem: String?

    var body: some View {
        if let state = gameState.extras.challenge {
            Section("Challenge") {
                LabeledContent(state.challenge.title, value: state.result == .running ? "In progress" : state.result == .won ? "Complete" : "Failed")
                Text(state.note.isEmpty ? state.challenge.rules : state.note).font(.caption).foregroundStyle(.secondary)
            }
        }
        if gameState.extras.ironman {
            Section("Ironman") {
                Text("One save. No loading back, and a match counts once it kicks off.").font(.subheadline)
            }
        }
        Section {
            ForEach(CoachingBadge.allCases) { badge in
                if badge.rawValue < gameState.extras.badges {
                    Label(badge.title, systemImage: "checkmark.seal.fill").foregroundStyle(Color.gfMint)
                        .accessibilityLabel("\(badge.title), earned")
                }
            }
            if let course = gameState.extras.course, let badge = gameState.nextBadge {
                LabeledContent(badge.title, value: "\(course.attribute.displayName), \(course.weeksLeft) week\(course.weeksLeft == 1 ? "" : "s") left")
            } else if let badge = gameState.nextBadge {
                Menu {
                    ForEach(CoachingAttribute.allCases) { attribute in
                        Button("\(attribute.displayName) +\(badge.gain)") {
                            problem = gameState.startCourse(attribute)
                            if problem == nil {
                                AccessibilityNotification.Announcement("\(badge.title) course started").post()
                                try? SaveManager.shared.autoSave(gameState: gameState)
                            }
                        }
                    }
                } label: {
                    LabeledContent("Study for the \(badge.title)", value: "\(Player.formatCurrency(gameState.nextBadgeCost)), \(badge.weeks) weeks")
                }
                .accessibilityHint("Choose what the course improves")
                if let problem { Text(problem).font(.caption).foregroundStyle(.orange) }
            }
        } header: {
            Text("Coaching Badges")
        } footer: {
            Text("The club pays. Each course adds to one of your coaching attributes, which change how your side plays, and adds 1 to your reputation.")
        }
        Section("Records") {
            NavigationLink("Head to Head") { HeadToHeadView() }
            NavigationLink("Monthly Awards") { MonthlyAwardsView() }
        }
    }
}

struct HeadToHeadView: View {
    @Environment(GameState.self) private var gameState
    enum Tab: String, CaseIterable { case clubs = "Clubs", managers = "Managers" }
    @State private var tab: Tab = .clubs

    private struct Row: Identifiable {
        let name: String
        let record: HeadToHead
        var id: String { name }
    }

    private var rows: [Row] {
        let all: [Row]
        switch tab {
        case .clubs:
            all = gameState.extras.againstClubs.compactMap { key, record in
                guard let id = UUID(uuidString: key), let club = gameState.club(withId: id) else { return nil }
                return Row(name: club.name, record: record)
            }
        case .managers:
            all = gameState.extras.againstManagers.map { Row(name: $0.key, record: $0.value) }
        }
        return all.sorted { $0.record.played == $1.record.played ? $0.name < $1.name : $0.record.played > $1.record.played }
    }

    var body: some View {
        List {
            GFTabs(selection: $tab)
                .listRowBackground(Color.clear)
            if rows.isEmpty {
                ContentUnavailableView("No Matches Yet", systemImage: "arrow.left.arrow.right",
                                       description: Text("Every competitive match is counted from here on."))
            }
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name).font(.subheadline.weight(.semibold))
                    Text("\(row.record.played) played: \(row.record.summary). Goals \(row.record.scored)-\(row.record.conceded)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .stadiumBackground()
        .navigationTitle("Head to Head")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MonthlyAwardsView: View {
    @Environment(GameState.self) private var gameState

    var body: some View {
        List {
            if gameState.extras.monthlyAwards.isEmpty {
                ContentUnavailableView("No Awards Yet", systemImage: "medal",
                                       description: Text("The best manager and player in your league are named after each month."))
            }
            ForEach(gameState.extras.monthlyAwards) { award in
                Section("\(GameState.monthName(award.month)) \(String(award.month.prefix(4))), \(award.league)") {
                    LabeledContent("Manager", value: "\(award.managerName), \(award.managerClub)")
                        .fontWeight(award.yoursManager ? .bold : .regular)
                    LabeledContent("Player", value: "\(award.playerName), \(award.playerClub)")
                        .fontWeight(award.yoursPlayer ? .bold : .regular)
                }
            }
        }
        .stadiumBackground()
        .navigationTitle("Monthly Awards")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Your record against the next opponent and his manager, before a match.
struct HeadToHeadCard: View {
    @Environment(GameState.self) private var gameState
    let opponent: Club

    var body: some View {
        let club = gameState.record(against: opponent)
        let manager = gameState.record(againstManager: opponent.manager)
        if club != nil || manager != nil {
            VStack(alignment: .leading, spacing: 8) {
                GFSectionHeader(title: "Your Record", icon: "arrow.left.arrow.right")
                if let club { line(opponent.name, club) }
                if let manager { line(opponent.manager, manager) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .gfCard()
        }
    }

    private func line(_ name: String, _ record: HeadToHead) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.subheadline.weight(.semibold))
            Text("\(record.summary). Goals \(record.scored)-\(record.conceded)").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Career options

/// Chosen with the club: a challenge, and Ironman.
struct CareerOptionsCard: View {
    @Binding var challenge: CareerChallenge?
    @Binding var ironman: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GFSectionHeader(title: "Career Options", icon: "flag.checkered")
            Picker("Challenge", selection: $challenge) {
                Text("No challenge").tag(CareerChallenge?.none)
                ForEach(CareerChallenge.allCases) { Text($0.title).tag(CareerChallenge?.some($0)) }
            }
            .pickerStyle(.segmented)
            if let challenge {
                Text(challenge.rules).font(.caption).foregroundStyle(.secondary)
            }
            Toggle(isOn: $ironman) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ironman").font(.subheadline.weight(.semibold))
                    Text("One save that updates itself. No loading back, and a match counts once it kicks off.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .gfCard()
    }
}
