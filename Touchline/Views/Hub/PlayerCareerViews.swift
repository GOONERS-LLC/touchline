//
//  PlayerCareerViews.swift
//  Touchline
//
//  Player Career mode UI: routing, player creation, home hub,
//  training, offers/bio, and match-day key moments.
//

import SwiftUI

// MARK: - Router

public struct PlayerCareerRouter: View {
    @Environment(GameState.self) private var gameState
    public let screen: AppScreen

    public static func handles(_ screen: AppScreen) -> Bool {
        switch screen {
        case .managerCreation, .dashboard, .training, .matchDay, .liveMatch, .postMatch:
            return true
        default:
            return false
        }
    }

    public var body: some View {
        switch screen {
        case .managerCreation:
            PlayerCareerCreationView()
        case .dashboard:
            PlayerCareerHomeView()
        case .training:
            PlayerCareerTrainingView()
        case .matchDay, .liveMatch, .postMatch:
            PlayerCareerMatchView()
        default:
            PlayerCareerHomeView()
        }
    }
}

// MARK: - Player Creation

struct PlayerCareerCreationView: View {
    @Environment(GameState.self) private var gameState
    @State private var firstName = "Alex"
    @State private var lastName = "Morgan"
    @State private var nationality = "England"
    @State private var position: Position = .ST
    @State private var secondaryPosition: Position? = nil
    @State private var foot: Foot = .right
    @State private var height = 180
    @State private var weight = 74
    @State private var age = 17
    @State private var style: CareerPlayStyle = .poacher
    @State private var path: CareerStartPath = .lowerLeague
    @State private var selectedClubId: UUID?

    private var eligibleClubs: [Club] {
        let sorted = gameState.clubs.sorted { $0.reputation < $1.reputation }
        switch path {
        case .lowerLeague:
            return Array(sorted.filter { $0.leagueTier.level >= 3 }.prefix(24))
        case .academy:
            return Array(sorted.reversed().filter { $0.leagueTier.level <= 2 }.prefix(20))
        }
    }

    var body: some View {
        Form {
            Section("Identity") {
                TextField("First name", text: $firstName)
                TextField("Last name", text: $lastName)
                TextField("Nationality", text: $nationality)
                Stepper("Age: \(age)", value: $age, in: 16...19)
            }

            Section("Physical & Position") {
                Picker("Position", selection: $position) {
                    ForEach(Position.allCases) { pos in
                        Text("\(pos.abbreviation) · \(pos.displayName)").tag(pos)
                    }
                }
                .onChange(of: position) { _, newPos in
                    let styles = CareerPlayStyle.styles(for: newPos.category)
                    if let first = styles.first, !styles.contains(style) { style = first }
                }

                Picker("Preferred foot", selection: $foot) {
                    ForEach(Foot.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                Stepper("Height: \(height) cm", value: $height, in: 162...202)
                Stepper("Weight: \(weight) kg", value: $weight, in: 58...98)
            }

            Section(header: Text("Play Style"), footer: Text(style.summary)) {
                Picker("Style", selection: $style) {
                    ForEach(CareerPlayStyle.styles(for: position.category)) { s in
                        Text(s.displayName).tag(s)
                    }
                }
            }

            Section(header: Text("Starting Path"), footer: Text(path.summary)) {
                Picker("Path", selection: $path) {
                    ForEach(CareerStartPath.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: path) { _, _ in selectedClubId = eligibleClubs.first?.id }

                Picker("Club", selection: Binding(
                    get: { selectedClubId ?? eligibleClubs.first?.id ?? UUID() },
                    set: { selectedClubId = $0 }
                )) {
                    ForEach(eligibleClubs) { club in
                        Text("\(club.name) (\(club.leagueTier.displayName))").tag(club.id)
                    }
                }
            }

            Section {
                Button("Sign First Contract") {
                    guard let cid = selectedClubId ?? eligibleClubs.first?.id else { return }
                    let draft = PlayerCareerDraft(
                        firstName: firstName, lastName: lastName, nationality: nationality,
                        position: position, secondaryPosition: secondaryPosition,
                        foot: foot, height: height, weight: weight, age: age,
                        style: style, path: path, clubId: cid
                    )
                    gameState.startPlayerCareer(draft: draft)
                }
                .buttonStyle(.gfPrimary)
            }
        }
        .navigationTitle("Create Your Player")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { selectedClubId = eligibleClubs.first?.id }
    }
}

// MARK: - Home Hub

struct PlayerCareerHomeView: View {
    @Environment(GameState.self) private var gameState
    @State private var showingCalendar = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let p = gameState.careerPlayer, let club = gameState.careerClub, let career = gameState.playerCareer {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            CrestView(club: club, size: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.fullName).font(.headline)
                                Text("\(p.primaryPosition.abbreviation) · Age \(p.age) · \(club.name) · OVR \(p.overall)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        Text("Role: \(gameState.careerSquadRole.rawValue) · Manager trust \(career.trust)% · Fitness \(Int(p.matchFitness))%")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
                    .accessibilityElement(children: .combine)

                    if career.retired {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Retired Legend").font(.headline)
                            Text("You hung up your boots in \(career.retiredSeason ?? gameState.season.year) with \(career.seasons.reduce(0) { $0 + $1.appearances }) appearances and \(career.seasons.reduce(0) { $0 + $1.goals }) goals.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .gfCard()
                    } else {
                        NextMatchLine(verb: "Play")
                    }

                    HubGrid {
                        Button { gameState.currentScreen = .training } label: {
                            HubTile(title: "Training", icon: "figure.run")
                        }
                        NavigationLink { PlayerCareerOffersView() } label: {
                            HubTile(title: "Agent & Offers", icon: "envelope.badge.fill", badge: career.offers.count)
                        }
                        NavigationLink { PlayerCareerBioView() } label: {
                            HubTile(title: "Career & Stats", icon: "chart.bar.fill")
                        }
                        Button { gameState.currentScreen = .standings } label: {
                            HubTile(title: "Table", icon: "list.number")
                        }
                        Button { gameState.currentScreen = .matchHistory } label: {
                            HubTile(title: "Fixtures", icon: "calendar")
                        }
                        Button { gameState.currentScreen = .mailbox } label: {
                            HubTile(title: "Inbox", icon: "tray.full.fill", badge: gameState.unreadMailCount)
                        }
                        Button { gameState.currentScreen = .news } label: {
                            HubTile(title: "News", icon: "newspaper.fill")
                        }
                        Button { gameState.currentScreen = .history } label: {
                            HubTile(title: "Records", icon: "book.fill")
                        }
                        Button { gameState.currentScreen = .mainMenu } label: {
                            HubTile(title: "Menu", icon: "house.fill")
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
        }
        .safeAreaInset(edge: .bottom) {
            if gameState.playerCareer?.retired != true {
                Button(action: primaryAction) {
                    HubContinueLabel(title: primaryTitle, caption: primaryCaption)
                }
                .buttonStyle(.gfPrimary)
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
            }
        }
        .stadiumBackground()
        .navigationTitle(gameState.careerClub?.name ?? "Player Career")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingCalendar) {
            CalendarAdvanceView { _ in
                showingCalendar = false
                try? SaveManager.shared.autoSave(gameState: gameState)
            }
        }
    }

    private var primaryTitle: String {
        if gameState.isEndOfSeason { return "Start New Season" }
        if gameState.todaysUserFixture != nil { return "Match Day" }
        return "Continue"
    }

    private var primaryCaption: String? {
        if gameState.isEndOfSeason { return "Season \(gameState.season.year) complete" }
        if let f = gameState.todaysUserFixture { return f.competition }
        if let f = gameState.nextUserFixture { return "Next match · \(DashboardView.shortDate(f.date))" }
        return nil
    }

    private func primaryAction() {
        if gameState.isEndOfSeason {
            gameState.startNewSeason()
        } else if gameState.todaysUserFixture != nil {
            gameState.currentScreen = .matchDay
        } else if gameState.matchSettings.animateCalendar && gameState.nextUserFixture != nil {
            showingCalendar = true
        } else {
            gameState.continueToMatchDay()
        }
    }
}

// MARK: - Training

struct PlayerCareerTrainingView: View {
    @Environment(GameState.self) private var gameState

    var body: some View {
        List {
            if let career = gameState.playerCareer, let p = gameState.careerPlayer {
                Section(header: Text("Weekly Focus"), footer: Text(career.trainingFocus.summary)) {
                    Picker("Focus", selection: Binding(
                        get: { gameState.playerCareer?.trainingFocus ?? .finishing },
                        set: { gameState.playerCareer?.trainingFocus = $0 }
                    )) {
                        ForEach(CareerTrainingFocus.allCases) { f in
                            Text(f.displayName).tag(f)
                        }
                    }
                    Picker("Intensity", selection: Binding(
                        get: { gameState.playerCareer?.trainingIntensity ?? .normal },
                        set: { gameState.playerCareer?.trainingIntensity = $0 }
                    )) {
                        ForEach(CareerTrainingIntensity.allCases) { i in
                            Text(i.displayName).tag(i)
                        }
                    }
                    .pickerStyle(.segmented)
                    if let report = career.lastTrainingReport {
                        Text(report).font(.caption).foregroundStyle(.secondary)
                    }
                }

                ForEach(CareerAttributeGroup.allCases) { group in
                    Section(group.rawValue) {
                        ForEach(CareerAttribute.all.filter { $0.group == group }) { attr in
                            let val = p.attributes[keyPath: attr.path]
                            let gain = career.seasonGains[attr.key] ?? 0
                            LabeledContent(attr.label) {
                                HStack(spacing: 6) {
                                    if gain > 0 {
                                        Text("+\(gain)").font(.caption.weight(.bold)).foregroundStyle(Color.winGreen)
                                    }
                                    Text("\(val)").monospacedDigit().fontWeight(.semibold)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Training")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Back") { gameState.currentScreen = .dashboard }
            }
        }
    }
}

// MARK: - Offers & Agent

struct PlayerCareerOffersView: View {
    @Environment(GameState.self) private var gameState
    @State private var message: String?

    var body: some View {
        List {
            if let career = gameState.playerCareer, let p = gameState.careerPlayer {
                Section("Agent: \(career.agentName)") {
                    LabeledContent("Wage", value: "\(Player.formatCurrency(p.wage))/w")
                    LabeledContent("Contract", value: "\(p.contract?.yearsRemaining ?? 1) yr")
                    Button(career.transferRequested ? "Transfer requested" : "Request Transfer") {
                        gameState.playerCareer?.transferRequested = true
                        message = "\(career.agentName) is sounding out interested clubs."
                    }
                    .disabled(career.transferRequested)
                    Button(career.loanRequested ? "Loan requested" : "Request Loan") {
                        gameState.playerCareer?.loanRequested = true
                        message = "\(career.agentName) will look for a loan move."
                    }
                    .disabled(career.loanRequested)
                    if p.age >= 32 && !career.retirementAnnounced {
                        Button("Announce Retirement at Season End", role: .destructive) {
                            gameState.playerCareer?.retirementAnnounced = true
                            message = "You will retire at the end of the \(gameState.season.year) season."
                        }
                    }
                }

                Section("Offers on the table") {
                    if career.offers.isEmpty {
                        Text("No offers right now.").foregroundStyle(.secondary)
                    }
                    ForEach(career.offers) { offer in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(offer.title).font(.headline)
                            Text("\(offer.leagueName) · \(offer.role.rawValue) · \(Player.formatCurrency(offer.wage))/w · \(offer.years) yr")
                                .font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Button("Accept") { message = gameState.acceptCareerOffer(offer.id) }
                                    .buttonStyle(.borderedProminent)
                                Button("Decline") { gameState.declineCareerOffer(offer.id) }
                                    .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Agent & Offers")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Agent", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
    }
}

// MARK: - Bio & Career Stats

struct PlayerCareerBioView: View {
    @Environment(GameState.self) private var gameState

    var body: some View {
        List {
            if let career = gameState.playerCareer {
                Section("Career Seasons") {
                    if career.seasons.isEmpty {
                        Text("First season in progress.").foregroundStyle(.secondary)
                    }
                    ForEach(career.seasons.reversed()) { s in
                        LabeledContent("\(s.season) · \(s.club)") {
                            Text("\(s.appearances) apps · \(s.goals)G · \(String(format: "%.1f", s.averageRating))")
                                .font(.caption).monospacedDigit()
                        }
                    }
                }
                Section("Recent Matches") {
                    if career.matchLog.isEmpty {
                        Text("No matches played yet.").foregroundStyle(.secondary)
                    }
                    ForEach(career.matchLog.reversed().prefix(15)) { m in
                        VStack(alignment: .leading, spacing: 2) {
                            LabeledContent("\(m.wasHome ? "v" : "@") \(m.opponentName) (\(m.scoreText))") {
                                Text(m.played ? String(format: "%.1f", m.rating) : "Unused")
                                    .fontWeight(.semibold).monospacedDigit()
                            }
                            Text(m.managerVerdict).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Career & Stats")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Match Day & Key Moments

struct PlayerCareerMatchView: View {
    @Environment(GameState.self) private var gameState
    @State private var moments: [CareerKeyMoment] = []
    @State private var currentIdx = 0
    @State private var lastOutcome: String?
    @State private var finishedResult: MatchResult?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let result = finishedResult {
                    VStack(alignment: .leading, spacing: 8) {
                        GFSectionHeader(title: "Full Time", icon: "flag.checkered")
                        Text("Final score: \(result.homeGoals) - \(result.awayGoals)").font(.title2.bold())
                        if let log = gameState.playerCareer?.matchLog.last {
                            if log.played {
                                Text("Your rating: \(String(format: "%.1f", log.rating)) · \(log.minutes) mins")
                                    .font(.headline)
                            }
                            Text(log.managerVerdict).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Button("Back to Hub") {
                            gameState.currentScreen = .dashboard
                            try? SaveManager.shared.autoSave(gameState: gameState)
                        }
                        .buttonStyle(.gfPrimary)
                    }
                    .gfCard()
                } else if let fixture = gameState.todaysUserFixture, let club = gameState.careerClub, let p = gameState.careerPlayer {
                    let sel = gameState.careerSelection(for: club)
                    VStack(alignment: .leading, spacing: 6) {
                        GFSectionHeader(title: fixture.competition, icon: "sportscourt.fill")
                        Text("Selection: \(sel.summary)").font(.headline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()

                    if sel.isInvolved && currentIdx < moments.count {
                        let m = moments[currentIdx]
                        VStack(alignment: .leading, spacing: 10) {
                            Text("\(m.minute)' · Key Moment \(currentIdx + 1) of \(moments.count)")
                                .font(.caption.weight(.bold)).foregroundStyle(Color.gfMint)
                            Text(m.text).font(.subheadline)
                            if let lastOutcome {
                                Text(lastOutcome).font(.caption.weight(.semibold)).foregroundStyle(Color.bronzeAccent)
                            }
                            ForEach(m.actions) { action in
                                Button {
                                    let outcome = gameState.resolveCareerKeyAction(action, moment: m)
                                    lastOutcome = outcome.text
                                    currentIdx += 1
                                    if currentIdx >= moments.count { playFullFixture(fixture) }
                                } label: {
                                    GFChoiceRow(title: action.label, detail: action.hint)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(action.hint)
                            }
                        }
                        .gfCard()
                    } else {
                        Button("Play Match") {
                            if sel.isInvolved && moments.isEmpty {
                                moments = gameState.generateCareerKeyMoments(for: p)
                                if moments.isEmpty { playFullFixture(fixture) }
                            } else {
                                playFullFixture(fixture)
                            }
                        }
                        .buttonStyle(.gfPrimary)
                    }
                } else {
                    Button("Back to Hub") { gameState.currentScreen = .dashboard }
                        .buttonStyle(.gfPrimary)
                }
            }
            .padding(14)
        }
        .stadiumBackground()
        .navigationTitle("Match Day")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func playFullFixture(_ fixture: Fixture) {
        if let idx = gameState.season.fixtures.firstIndex(where: { $0.id == fixture.id }) {
            var copy = gameState.season.fixtures[idx]
            gameState.simulateMatch(fixture: &copy)
            gameState.season.fixtures[idx] = copy
            if let res = copy.result {
                gameState.recordCareerMatchResult(fixture: copy, result: res)
                finishedResult = res
            }
        }
    }
}
