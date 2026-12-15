//
//  NationalCallUpView.swift
//  Touchline
//
//  Choosing the national squad from everyone who holds the nationality,
//  wherever they play.
//

import SwiftUI

struct NationalCallUpView: View {
    @Environment(GameState.self) private var gameState
    @Environment(\.dismiss) private var dismiss
    @State private var candidates: [Player] = []
    @State private var clubNames: [UUID: String] = [:]
    @State private var chosen: Set<UUID> = []
    @State private var category: PositionCategory = .goalkeeper

    private static let limit = GameState.nationalSquadSize

    private var squad: [Player] { candidates.filter { chosen.contains($0.id) } }
    private var keepers: Int { squad.filter { $0.primaryPosition == .GK }.count }
    private var isValid: Bool { squad.count >= 18 && squad.count <= Self.limit && keepers >= 2 }

    var body: some View {
        List {
            Section(footer: Text("Between 18 and \(Self.limit) players, with at least two goalkeepers. The best uninjured players are called up for you until you choose.")) {
                LabeledContent("Called up", value: "\(squad.count) of \(Self.limit)")
                LabeledContent("Goalkeepers", value: "\(keepers)")
                Picker("Position", selection: $category) {
                    ForEach(PositionCategory.allCases) { Text($0.displayName).tag($0) }
                }
            }
            Section {
                // The best sixty in each position, and anyone already chosen.
                let inPosition = candidates.filter { $0.primaryPosition.category == category }
                let listed = Set(inPosition.prefix(60).map(\.id)).union(chosen)
                ForEach(inPosition.filter { listed.contains($0.id) }) { player in
                    row(player)
                }
            }
        }
        .navigationTitle("Call-Ups")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    gameState.chooseNationalSquad(squad)
                    try? SaveManager.shared.autoSave(gameState: gameState)
                    dismiss()
                }
                .disabled(!isValid)
            }
        }
        .onAppear { load() }
    }

    private func row(_ player: Player) -> some View {
        let picked = chosen.contains(player.id)
        let club = clubNames[player.id] ?? "Plays abroad"
        return Button {
            if picked { chosen.remove(player.id) } else if chosen.count < Self.limit { chosen.insert(player.id) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle").accessibilityHidden(true)
                    .foregroundStyle(picked ? Color.gfMint : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.fullName).foregroundStyle(.primary)
                    Text("\(player.primaryPosition.abbreviation) · \(player.age) · \(club)\(player.isInjured ? " · Injured" : "")")
                        .font(.caption)
                        .foregroundStyle(player.isInjured ? Color.lossRed : .secondary)
                }
                Spacer()
                Text("\(player.overall)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)
            }
        }
        .disabled(player.isInjured && !picked)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(player.fullName), \(player.primaryPosition.displayName), age \(player.age), \(club), rated \(player.overall)\(player.isInjured ? ", injured" : "")")
        .accessibilityValue(picked ? "Called up" : "Not called up")
    }

    private func load() {
        guard candidates.isEmpty else { return }
        candidates = gameState.nationalCandidates
        let wanted = Set(candidates.map(\.id))
        for club in gameState.clubs {
            for player in club.players where wanted.contains(player.id) { clubNames[player.id] = club.name }
        }
        chosen = Set((gameState.managedNationalTeam?.players ?? []).map(\.id)).intersection(wanted)
    }
}
