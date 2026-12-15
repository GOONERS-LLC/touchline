//
//  MatchPlanViews.swift
//  Touchline
//
//  The three saved tactics, the man-marking order and the pre-match comment.
//

import SwiftUI

// MARK: - Saved tactics

struct TacticSlotsCard: View {
    @Environment(GameState.self) private var gameState
    let club: Club
    @State private var savingSlot: Int?
    @State private var newName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GFSectionHeader(title: "My Tactics", icon: "square.stack.3d.up.fill")
            Text("Set the formation and instructions below, then save them here. Using a slot keeps the same eleven.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let now = gameState.tacticsImpact(of: club.tactics) {
                impactLine("In use now", now)
            }
            ForEach(0..<gameState.extras.tacticSlots.count, id: \.self) { index in
                slotRow(index)
            }
        }
        .gfCard(padding: 18)
        .alert("Name this tactic", isPresented: Binding(get: { savingSlot != nil }, set: { if !$0 { savingSlot = nil } })) {
            TextField("Name", text: $newName)
            Button("Save") {
                if let index = savingSlot { gameState.saveTacticSlot(index, name: newName) }
                savingSlot = nil
            }
            Button("Cancel", role: .cancel) { savingSlot = nil }
        } message: {
            Text("Saves the formation, mentality, pressing, passing, width and tempo you are using now.")
        }
    }

    @ViewBuilder
    private func slotRow(_ index: Int) -> some View {
        let slot = gameState.extras.tacticSlots[index]
        let inUse = slot?.matches(club.tactics) ?? false
        VStack(alignment: .leading, spacing: 8) {
            if let slot {
                VStack(alignment: .leading, spacing: 4) {
                    Text(slot.name).font(.subheadline.weight(.bold))
                    Text("\(slot.formation.rawValue), \(slot.mentality.displayName), \(slot.pressing.displayName), \(slot.passingStyle.displayName) passing, \(slot.width.displayName) width, \(slot.tempo.displayName) tempo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                if let impact = gameState.tacticsImpact(of: plan(slot)) {
                    impactLine(nil, impact)
                }
            } else {
                Text("Slot \(index + 1): empty").font(.subheadline).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                Button(inUse ? "In Use" : "Use") {
                    gameState.useTacticSlot(index)
                    if let slot { AccessibilityNotification.Announcement("\(slot.name) in use").post() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(slot == nil || inUse)
                .accessibilityLabel(slot.map { inUse ? "\($0.name) is in use" : "Use \($0.name)" } ?? "Use slot \(index + 1), empty")
                Button(slot == nil ? "Save Here" : "Save Over") {
                    newName = slot?.name ?? "Tactic \(index + 1)"
                    savingSlot = index
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(slot.map { "Replace \($0.name) with the tactics in use now" } ?? "Save the tactics in use now to slot \(index + 1)")
            }
            .font(.caption)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(inUse ? Color.white.opacity(0.12) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    private func plan(_ slot: TacticSlot) -> Tactics {
        var tactics = club.tactics
        slot.apply(to: &tactics)
        return tactics
    }

    private func impactLine(_ title: String?, _ impact: MatchEngine.TacticsImpact) -> some View {
        let text = "\(impact.fit.displayName): \(Self.phrase(impact.goalsFor, "scored")), \(Self.phrase(impact.goalsAgainst, "conceded"))"
        return VStack(alignment: .leading, spacing: 2) {
            Text(title.map { "\($0). \(text)" } ?? text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(impact.gain >= 0.04 ? Color.gfMint : impact.gain <= -0.04 ? Color.gfCoral : Color.white.opacity(0.85))
            Text("Per match against this opponent, compared with playing balanced.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// "0.12 more goals scored".
    static func phrase(_ change: Double, _ what: String) -> String {
        if abs(change) < 0.005 { return "no change in goals \(what)" }
        return String(format: "%.2f", abs(change)) + (change > 0 ? " more" : " fewer") + " goals \(what)"
    }
}

// MARK: - Man-marking

struct MarkingCard: View {
    @Environment(GameState.self) private var gameState
    let fixture: Fixture
    @State private var target: Player?

    private func percent(_ grip: Double) -> Int { Int((grip * 100).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GFSectionHeader(title: "Man-Marking", icon: "figure.2")
            if let order = gameState.markingOrder(for: fixture),
               let marker = gameState.player(withId: order.markerId)?.player,
               let marked = gameState.player(withId: order.targetId)?.player {
                let grip = MatchEngine.markingGrip(marker: marker, target: marked)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(marker.fullName) marks \(marked.fullName)").font(.subheadline.weight(.bold))
                    Text("\(marked.lastName) loses about \(percent(grip))% of his influence and gets fewer shots. \(marker.lastName) plays 5% below his level and tires faster.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !(gameState.userClub?.tactics.startingXI.contains(marker.id) ?? false) {
                        Text("\(marker.lastName) is not in your eleven, so nobody is marking him.")
                            .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    }
                }
                .accessibilityElement(children: .combine)
                Button("Stop Marking") { gameState.clearMarking() }
                    .buttonStyle(.bordered)
                    .font(.caption)
            } else {
                Text("Pick one opponent to follow everywhere. It only counts while both players are on the pitch.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(gameState.markingTargets(in: fixture)) { player in
                Button { target = player } label: {
                    HStack {
                        Text("\(player.fullName), \(player.primaryPosition.abbreviation)").font(.subheadline)
                        Spacer()
                        Text("\(player.overall)").font(.subheadline.weight(.bold).monospacedDigit())
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mark \(player.fullName), \(player.primaryPosition.displayName), rated \(player.overall)")
                .accessibilityHint("Choose who follows him")
            }
        }
        .gfCard(padding: 18)
        .confirmationDialog(target.map { "Who marks \($0.fullName)?" } ?? "Who marks him?",
                            isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }),
                            titleVisibility: .visible, presenting: target) { marked in
            ForEach(Array(gameState.markers(for: marked).enumerated()), id: \.element.player.id) { offset, option in
                Button("\(option.player.fullName): cuts him by \(percent(option.grip))%\(offset == 0 ? " (best)" : "")") {
                    gameState.setMarking(markerId: option.player.id, targetId: marked.id, fixture: fixture)
                    target = nil
                }
            }
            Button("Cancel", role: .cancel) { target = nil }
        }
    }
}

// MARK: - Mind games

struct MindGamesCard: View {
    @Environment(GameState.self) private var gameState
    let fixture: Fixture

    private var opponent: Club? {
        guard let uid = gameState.userClubId else { return nil }
        return gameState.club(withId: fixture.homeClubId == uid ? fixture.awayClubId : fixture.homeClubId)
    }

    var body: some View {
        if let opponent, gameState.gameMode == .manageClub, gameState.allowsMindGames(fixture) {
            VStack(alignment: .leading, spacing: 10) {
                GFSectionHeader(title: "Mind Games", icon: "quote.bubble.fill")
                if let result = gameState.mindGameResult(for: fixture) {
                    Text(result.message)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("The press ask about \(opponent.manager). \(gameState.temper(ofManagerOf: opponent).hint) If it works, \(opponent.name) start about 2% weaker. If it backfires, about 1.5% stronger. You can stay silent.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(MindGameLine.allCases) { line in
                        Button {
                            if let result = gameState.playMindGame(line, for: fixture) {
                                AccessibilityNotification.Announcement(result.message).post()
                            }
                        } label: {
                            GFChoiceRow(title: line.title, detail: "\u{201C}\(line.quote)\u{201D}")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .gfCard(padding: 18)
        }
    }
}
