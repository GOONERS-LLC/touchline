//
//  ContractControls.swift
//  Touchline
//
//  Controls shared by the transfer and renewal screens: a real slider for
//  money (drag it, or tap the arrows for one step) that VoiceOver reads as
//  one adjustable control, and the list of bonuses that suit a player.
//

import SwiftUI

/// A money slider: drag to set, arrows for one step. VoiceOver hears one
/// control ("Weekly wage, £45K a week") and swipes up or down a step.
struct GFValueSlider: View {
    @Binding var value: Double
    let step: Double
    let range: ClosedRange<Double>
    let label: String
    let format: (Double) -> String

    var body: some View {
        VStack(spacing: 6) {
            Text(format(value))
                .font(.gfDisplay(20).monospacedDigit())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.gfNavy))
                .overlay(Capsule().stroke(Color.white.opacity(0.3)))
            HStack(spacing: 4) {
                Button { nudge(-1) } label: {
                    Image(systemName: "minus").font(.headline.weight(.bold)).frame(width: 40, height: 40)
                }
                Slider(value: Binding(get: { min(range.upperBound, max(range.lowerBound, value)) },
                                      set: { value = snap($0) }),
                       in: range)
                    .tint(Color.gfMint)
                Button { nudge(1) } label: {
                    Image(systemName: "plus").font(.headline.weight(.bold)).frame(width: 40, height: 40)
                }
            }
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(format(value))
        .accessibilityHint("Swipe up or down to change by \(format(step)).")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: nudge(1)
            case .decrement: nudge(-1)
            @unknown default: break
            }
        }
    }

    private func snap(_ raw: Double) -> Double {
        min(range.upperBound, max(range.lowerBound, (raw / step).rounded() * step))
    }

    /// Moves to the next round step, so an odd figure (his counter) snaps
    /// onto the grid instead of staying off it.
    private func nudge(_ direction: Double) {
        let next = direction > 0 ? (value / step).rounded(.down) * step + step
                                 : (value / step).rounded(.up) * step - step
        value = min(range.upperBound, max(range.lowerBound, next))
    }
}

/// "Add bonuses": the bonuses that suit this player, each with a slider.
/// A bonus at zero is not offered.
struct BonusPicker: View {
    @Environment(GameState.self) private var gameState
    let player: Player
    let wage: Int
    let club: Club?
    @Binding var amounts: [BonusKind: Double]
    @State private var expanded = false

    var body: some View {
        let options = gameState.bonusOptions(for: player, wage: wage, at: club)
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation { expanded.toggle() }
            } label: {
                HStack {
                    Text("ADD BONUSES").font(.gfLabel(14))
                    Spacer()
                    Text(summary(options)).font(.caption).foregroundStyle(.secondary)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").accessibilityHidden(true)
                }
                .foregroundStyle(.white)
            }
            .accessibilityLabel("Add bonuses")
            .accessibilityValue(summary(options))
            .accessibilityHint(expanded ? "Double tap to hide the bonuses." : "Double tap to show bonuses that suit him.")

            if expanded {
                ForEach(options) { option in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(option.kind.rawValue.uppercased()) BONUS").font(.gfLabel(13))
                            .accessibilityAddTraits(.isHeader)
                        Text(option.reason).font(.caption).foregroundStyle(.secondary)
                        GFValueSlider(value: binding(option.kind), step: Double(option.step),
                                      range: 0...Double(option.maximum),
                                      label: "\(option.kind.rawValue) bonus") { v in
                            Int(v) == 0 ? "NONE" : "\(Player.formatCurrency(Int(v))) \(option.kind.perWhat)"
                        }
                        if let amount = amounts[option.kind], amount > 0 {
                            Text("About \(Player.formatCurrency(Int(amount * option.expectedPerSeason))) a season (\(Int(option.expectedPerSeason.rounded())) expected)")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Button("Suggest \(Player.formatCurrency(option.suggested))") {
                                amounts[option.kind] = Double(option.suggested)
                            }
                            .font(.caption.weight(.semibold))
                            .accessibilityLabel("Offer the suggested \(option.kind.rawValue.lowercased()) bonus of \(Player.formatCurrency(option.suggested)) \(option.kind.perWhat)")
                        }
                    }
                    .padding(.vertical, 4)
                }
                Text("He counts a bonus at about three quarters of what it should earn him, so each one lowers the wage he asks for. They are paid from the bank after every match.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func binding(_ kind: BonusKind) -> Binding<Double> {
        Binding(get: { amounts[kind] ?? 0 }, set: { amounts[kind] = $0 })
    }

    private func summary(_ options: [BonusOption]) -> String {
        let chosen = options.filter { (amounts[$0.kind] ?? 0) > 0 }
        guard !chosen.isEmpty else { return "None" }
        let season = chosen.reduce(0.0) { $0 + (amounts[$1.kind] ?? 0) * $1.expectedPerSeason }
        return "\(chosen.count) · about \(Player.formatCurrency(Int(season)))/season"
    }
}

extension Dictionary where Key == BonusKind, Value == Double {
    /// The bonuses as contract terms (zero amounts left out).
    var contractBonuses: [ContractBonus] {
        BonusKind.allCases.compactMap { kind in
            guard let v = self[kind], v > 0 else { return nil }
            return ContractBonus(kind: kind, amount: Int(v))
        }
    }
}
