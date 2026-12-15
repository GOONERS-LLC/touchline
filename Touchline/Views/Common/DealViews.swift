//
//  DealViews.swift
//  Touchline
//
//  Screens for the finer points of a deal: the pre-contract offer, the
//  unveiling, scouting trips, and two players side by side.
//

import SwiftUI

// MARK: - Unveiling

struct UnveilingView: View {
    @Environment(GameState.self) private var gameState
    let playerId: UUID
    let message: String
    let onDone: () -> Void
    @State private var number: Int?

    var body: some View {
        ScrollView {
            if let player = gameState.userClub?.player(withId: playerId) {
                let reaction = gameState.unveilingReaction(for: player)
                VStack(spacing: 16) {
                    GFScreenTitle(title: "Welcome, \(player.fullName)", subtitle: gameState.userClub?.name)
                    FaceView(player: player, size: 120, style: .full)
                        .frame(width: 180, height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(reaction.text).font(.body)
                        if reaction.shirtSales > 0 {
                            Text("Shirts with his name brought in \(Player.formatCurrency(reaction.shirtSales)) today.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let settling = player.settlingIn {
                            Text("He is new to the country and needs about \(settling.weeksLeft) weeks to settle. Until then he plays a little below his level.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gfCard()
                    Menu {
                        ForEach(choices(player), id: \.self) { n in
                            Button("Number \(n)") { number = n }
                        }
                    } label: {
                        GFValuePill(title: "Shirt number", value: number.map { "\($0)" } ?? "Choose")
                    }
                    .accessibilityLabel("Shirt number: \(number.map { "\($0)" } ?? "not chosen")")
                    .accessibilityHint("Choose from the free numbers")
                    Text(message).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Done") {
                        gameState.unveil(playerId: playerId, number: number)
                        try? SaveManager.shared.autoSave(gameState: gameState)
                        onDone()
                    }
                    .buttonStyle(.gfPrimary)
                }
                .padding()
                .onAppear { if number == nil { number = choices(player).first } }
            } else {
                VStack(spacing: 16) {
                    Text(message).multilineTextAlignment(.center)
                    Button("Done", action: onDone).buttonStyle(.gfPrimary)
                }
                .padding()
            }
        }
        .stadiumBackground()
        .interactiveDismissDisabled()
    }

    /// His position's usual numbers first, then the rest that are free.
    private func choices(_ player: Player) -> [Int] {
        let free = gameState.freeNumbers()
        let classic = GameState.classicNumbers(for: player.primaryPosition).filter { free.contains($0) }
        return Array((classic + free.filter { !classic.contains($0) }).prefix(40))
    }
}

// MARK: - Pre-contract

struct PreContractView: View {
    @Environment(GameState.self) private var gameState
    @Environment(\.dismiss) private var dismiss
    let playerId: UUID
    @State private var wage: Double = 0
    @State private var years = 3
    @State private var reply: NegotiationReply?
    @AccessibilityFocusState private var replyFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                if let lookup = gameState.player(withId: playerId) {
                    let demand = gameState.preContractDemand(for: lookup.player, at: lookup.club)
                    let done = reply?.kind == .completed || reply?.kind == .walkedAway
                    VStack(spacing: 14) {
                        GFScreenTitle(title: lookup.player.fullName, subtitle: "Joins in the summer, no transfer fee")
                        Text("His contract with \(lookup.club?.name ?? "his club") ends this summer. His agent asks for \(Player.formatCurrency(demand)) a week, more than usual because there is no fee.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        VStack(spacing: 10) {
                            Text("WEEKLY WAGE").font(.gfLabel(14))
                            GFValueSlider(value: $wage, step: max(50, (Double(demand) / 40 / 50).rounded() * 50),
                                          range: Double(demand) * 0.5...Double(demand) * 1.5, label: "Weekly wage") {
                                "\(Player.formatCurrency(Int($0)))/w"
                            }
                            Text("CONTRACT").font(.gfLabel(14))
                            GFValueStepper(value: Binding(get: { Double(years) }, set: { years = Int($0) }),
                                           step: 1, range: 1...5, label: "Contract length") {
                                "\(Int($0)) YEAR\(Int($0) == 1 ? "" : "S")"
                            }
                        }
                        .gfCard(padding: 14)
                        if let reply {
                            Text(reply.message)
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .gfCard(padding: 12)
                                .accessibilityFocused($replyFocused)
                        }
                        if let counter = reply?.counter, !done {
                            Button("Accept \(Player.formatCurrency(counter))/w") { wage = Double(counter); offer() }
                                .buttonStyle(.gfSolid)
                        }
                        Button(done ? "Done" : "Offer Pre-Contract") { if done { dismiss() } else { offer() } }
                            .buttonStyle(.gfPrimary)
                    }
                    .padding()
                    .onAppear { if wage == 0 { wage = Double(demand) } }
                }
            }
            .stadiumBackground()
            .navigationTitle("Pre-Contract")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }

    private func offer() {
        reply = gameState.offerPreContract(playerId: playerId, wage: Int(wage), years: years)
        replyFocused = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { replyFocused = true }
        try? SaveManager.shared.autoSave(gameState: gameState)
    }
}

// MARK: - Scouting

struct ScoutingView: View {
    @Environment(GameState.self) private var gameState
    @State private var country: LeagueCountry = .england
    @State private var category: PositionCategory?
    @State private var problem: String?

    var body: some View {
        List {
            Section {
                if let trip = gameState.extras.scoutTrips.first {
                    LabeledContent(trip.scoutName, value: "In \(trip.country.displayName), back in \(trip.weeksLeft) week\(trip.weeksLeft == 1 ? "" : "s")")
                } else if let scout = gameState.userClub?.bestScout {
                    LabeledContent("Scout", value: "\(scout.name), quality \(scout.quality) of 5")
                    Picker("Country", selection: $country) {
                        ForEach(gameState.scoutableCountries) { Text($0.displayName).tag($0) }
                    }
                    Picker("Position", selection: $category) {
                        Text("Any").tag(PositionCategory?.none)
                        ForEach(PositionCategory.allCases) { Text($0.displayName).tag(PositionCategory?.some($0)) }
                    }
                    Button("Send Him (\(Player.formatCurrency(gameState.scoutingTripCost)), \(gameState.scoutingWeeks(for: country)) weeks)") {
                        problem = gameState.sendScout(to: country, category: category)
                        if problem == nil {
                            AccessibilityNotification.Announcement("\(scout.name) has left for \(country.displayName).").post()
                            try? SaveManager.shared.autoSave(gameState: gameState)
                        }
                    }
                    if let problem { Text(problem).font(.caption).foregroundStyle(.orange) }
                } else {
                    Text("You have no scout. Hire one under Youth Academy.").font(.subheadline).foregroundStyle(.secondary)
                }
            } header: {
                Text("Scouting Trip")
            } footer: {
                Text("He looks for players who would improve your side, would join you and fit your budget. A better scout is quicker, finds more and judges them better. You learn the exact potential of everyone he names.")
            }
            ForEach(gameState.extras.scoutReports) { report in
                Section("\(report.country.displayName), \(DashboardView.shortDate(report.date))") {
                    let found = report.playerIds.compactMap { gameState.player(withId: $0) }
                    if found.isEmpty { Text("Nobody suitable.").foregroundStyle(.secondary) }
                    ForEach(found, id: \.player.id) { entry in
                        NavigationLink(destination: PlayerDetailView(playerId: entry.player.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(entry.player.fullName), \(entry.player.primaryPosition.abbreviation)").font(.subheadline.weight(.semibold))
                                Text("\(entry.club?.name ?? "Free agent") · age \(entry.player.age) · rated \(entry.player.overall), could reach \(entry.player.potential) · \(entry.player.formattedValue)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .stadiumBackground()
        .navigationTitle("Scouting")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let home = gameState.userClub?.leagueTier.country, country == .england { country = home }
        }
    }
}

// MARK: - Two players side by side

struct ComparePlayersView: View {
    @Environment(GameState.self) private var gameState
    @Environment(\.dismiss) private var dismiss
    let playerId: UUID
    @State private var otherId: UUID?

    /// Your players in his part of the pitch, then your shortlist.
    private func options(for player: Player) -> [Player] {
        let category = player.primaryPosition.category
        let mine = (gameState.userClub?.players ?? []).filter { $0.primaryPosition.category == category }.sorted { $0.overall > $1.overall }
        let wanted = gameState.shortlistedPlayers.map { $0.player }
        var seen: Set<UUID> = [player.id]
        return (mine + wanted).filter { seen.insert($0.id).inserted }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let player = gameState.player(withId: playerId)?.player {
                    let choices = options(for: player)
                    let other = choices.first { $0.id == otherId } ?? choices.first
                    VStack(spacing: 12) {
                        if let other {
                            Menu {
                                ForEach(choices) { p in
                                    Button("\(p.fullName) (\(p.primaryPosition.abbreviation), \(p.overall))") { otherId = p.id }
                                }
                            } label: {
                                Label("Compare with \(other.fullName)", systemImage: "chevron.up.chevron.down")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .accessibilityHint("Choose another of your players or anyone on your shortlist")
                            table(player, other)
                        } else {
                            ContentUnavailableView("Nobody to Compare", systemImage: "person.2",
                                                   description: Text("Add players to your shortlist to compare them."))
                        }
                    }
                    .padding()
                }
            }
            .stadiumBackground()
            .navigationTitle("Compare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func table(_ a: Player, _ b: Player) -> some View {
        let x = a.attributes, y = b.attributes
        let pa = gameState.potentialEstimate(for: a), pb = gameState.potentialEstimate(for: b)
        return VStack(spacing: 9) {
            HStack {
                Text(a.displayName).frame(maxWidth: .infinity, alignment: .leading)
                Text(b.displayName).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.subheadline.weight(.bold))
            .accessibilityHidden(true)
            Group {
                row("Rating", a.overall, b.overall, a, b)
                row("Potential", pa.upperBound, pb.upperBound, a, b, text: (range(pa), range(pb)))
                row("Age", a.age, b.age, a, b, lowerIsBetter: true)
                row("Value", a.value, b.value, a, b, text: (a.formattedValue, b.formattedValue), judged: false)
                row("Wage", a.wage, b.wage, a, b, text: (a.formattedWage, b.formattedWage), lowerIsBetter: true)
                row("Fitness", Int(a.matchFitness), Int(b.matchFitness), a, b)
            }
            Divider()
            if a.primaryPosition == .GK && b.primaryPosition == .GK {
                row("Reflexes", x.reflexes, y.reflexes, a, b)
                row("Handling", x.handling, y.handling, a, b)
                row("Positioning", x.gkPositioning, y.gkPositioning, a, b)
                row("One on ones", x.oneOnOnes, y.oneOnOnes, a, b)
            } else {
                Group {
                    row("Pace", x.pace, y.pace, a, b)
                    row("Shooting", x.shooting, y.shooting, a, b)
                    row("Passing", x.passing, y.passing, a, b)
                    row("Dribbling", x.dribbling, y.dribbling, a, b)
                    row("Crossing", x.crossing, y.crossing, a, b)
                }
                Group {
                    row("Tackling", x.tackling, y.tackling, a, b)
                    row("Marking", x.marking, y.marking, a, b)
                    row("Heading", x.heading, y.heading, a, b)
                }
            }
            Group {
                row("Strength", x.strength, y.strength, a, b)
                row("Stamina", x.stamina, y.stamina, a, b)
                row("Composure", x.composure, y.composure, a, b)
                row("Leadership", x.leadership, y.leadership, a, b)
            }
        }
        .gfCard()
    }

    private func range(_ r: ClosedRange<Int>) -> String { r.lowerBound == r.upperBound ? "\(r.lowerBound)" : "\(r.lowerBound) to \(r.upperBound)" }

    private func row(_ title: String, _ x: Int, _ y: Int, _ a: Player, _ b: Player, text: (String, String)? = nil,
                     lowerIsBetter: Bool = false, judged: Bool = true) -> some View {
        let left = text?.0 ?? "\(x)", right = text?.1 ?? "\(y)"
        let leftWins = judged && x != y && ((x > y) != lowerIsBetter)
        let rightWins = judged && x != y && !leftWins
        return HStack {
            Text(left).font(.gfLabel(15).monospacedDigit()).foregroundStyle(leftWins ? Color.gfMint : .white)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(title.uppercased()).font(.gfLabel(12)).foregroundStyle(.secondary)
            Text(right).font(.gfLabel(15).monospacedDigit()).foregroundStyle(rightWins ? Color.gfMint : .white)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(a.lastName) \(left), \(b.lastName) \(right)")
    }
}
