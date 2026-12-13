//
//  DevelopmentPlanView.swift
//  Touchline
//
//  Sets a player's development plan: an attribute focus for his monthly
//  training, or a new position to learn. Shows the positions he already
//  plays and his progress towards any he is learning.
//

import SwiftUI

struct DevelopmentPlanView: View {
    @Environment(GameState.self) private var gameState
    @Environment(\.dismiss) private var dismiss
    let playerId: UUID

    private var player: Player? { gameState.userClub?.player(withId: playerId) }

    var body: some View {
        List {
            if let player {
                Section(header: Text("Positions"),
                        footer: Text("He plays these naturally, with no out-of-position penalty. He learns a new one after about twelve matches of 45 minutes or more there, or about four months on a \"Learn a position\" plan, faster with both.")) {
                    Text(player.naturalPositions.map(\.displayName).joined(separator: ", "))
                    ForEach(learning(player)) { item in
                        LabeledContent("Learning \(item.position.displayName)",
                                       value: "\(item.progress) of \(Player.positionLearnPoints)")
                    }
                }

                Section(header: Text("Training focus"),
                        footer: Text("Each month a player with room to grow gains a point in one attribute of his focus: most often when he is young and the training ground is good. His overall rises when those attributes matter for his position.")) {
                    ForEach(DevelopmentFocus.allCases.filter { focusAllowed($0, for: player) }) { focus in
                        if focus == .newPosition {
                            Menu {
                                ForEach(Position.allCases.filter { $0 != .GK && !player.canPlay($0) }) { pos in
                                    Button("\(pos.displayName) (rated \(player.roleRating(at: pos)) there now)") {
                                        set(DevelopmentPlan(focus: .newPosition, targetPosition: pos))
                                    }
                                }
                            } label: {
                                row(focus, selected: player.developmentPlan?.focus == .newPosition,
                                    detail: player.developmentPlan?.targetPosition.map { "Learning \($0.displayName)" } ?? focus.summary)
                            }
                        } else {
                            Button { set(DevelopmentPlan(focus: focus)) } label: {
                                row(focus, selected: (player.developmentPlan?.focus ?? .balanced) == focus, detail: focus.summary)
                            }
                        }
                    }
                }
            } else {
                Text("Development plans are for your own players.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Development Plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left").accessibilityHidden(true)
                        Text("Back")
                    }
                }
            }
        }
    }

    private func row(_ focus: DevelopmentFocus, selected: Bool, detail: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(focus.rawValue).fontWeight(.semibold).foregroundStyle(.primary)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if selected {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor).accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func focusAllowed(_ focus: DevelopmentFocus, for player: Player) -> Bool {
        let keeper = player.primaryPosition == .GK
        switch focus {
        case .goalkeeping: return keeper
        case .newPosition, .finishing, .dribbling, .aerial, .defending, .playmaking: return !keeper
        default: return true
        }
    }

    private struct Learning: Identifiable {
        let position: Position
        let progress: Int
        var id: Position { position }
    }

    private func learning(_ player: Player) -> [Learning] {
        (player.positionTraining ?? [:])
            .compactMap { key, value in Position(rawValue: key).map { Learning(position: $0, progress: value) } }
            .sorted { $0.progress > $1.progress }
    }

    private func set(_ plan: DevelopmentPlan) {
        gameState.setDevelopmentPlan(playerId: playerId, plan: plan)
        try? SaveManager.shared.autoSave(gameState: gameState)
        let words = plan.targetPosition.map { "learning \($0.displayName)" } ?? plan.focus.rawValue
        UIAccessibility.post(notification: .announcement, argument: "Development plan set: \(words).")
    }
}
