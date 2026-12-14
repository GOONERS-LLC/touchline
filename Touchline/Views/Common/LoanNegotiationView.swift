//
//  LoanNegotiationView.swift
//  Touchline
//
//  Talks to borrow a player: wage share, loan fee, playing time, a recall
//  clause and a purchase clause, then the club's answer. Their reply is
//  read out by VoiceOver before the buttons, and their terms can be taken
//  as they are with one tap.
//

import SwiftUI

struct LoanNegotiationView: View {
    @Environment(GameState.self) private var gameState
    @Environment(\.dismiss) private var dismiss
    let playerId: UUID
    /// Set when a club asked to borrow one of your players: you set the terms.
    var lendOfferId: UUID? = nil
    private var lending: Bool { lendOfferId != nil }
    private var talksKey: UUID { lendOfferId ?? playerId }

    @State private var wageShare: Double = 75
    @State private var fee: Double = 0
    @State private var role: LoanRole = .regular
    @State private var recallClause = false
    @State private var terms: LoanTerms = .plain
    @State private var purchaseFee: Double = 0
    @State private var reply: LoanReply?
    @State private var done = false
    @AccessibilityFocusState private var replyFocused: Bool

    private var located: (player: Player, club: Club)? {
        gameState.player(withId: playerId).flatMap { found in found.club.map { (found.player, $0) } }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let found = located {
                    let player = found.player, club = found.club
                    let weekly = player.wage * Int(wageShare) / 100
                    Section {
                        LabeledContent("Player", value: "\(player.fullName), \(player.primaryPosition.abbreviation), \(player.overall)")
                        LabeledContent("Club", value: club.name)
                        LabeledContent("His wage", value: "\(Player.formatCurrency(player.wage))/w")
                        LabeledContent("Weeks left in the season", value: "\(gameState.loanWeeksLeft)")
                        if lending, let offer = gameState.pendingTransferOffers.first(where: { $0.id == lendOfferId }),
                           let host = gameState.club(withId: offer.toClubId) {
                            LabeledContent("Asking club", value: host.name)
                            LabeledContent("Their first offer", value: "\(gameState.loanRequestShare(offer, wage: player.wage))% of his wages")
                        }
                    }

                    Section(header: Text("Wages"),
                            footer: Text("\(lending ? "They pay" : "You pay") \(Player.formatCurrency(weekly)) a week, about \(Player.formatCurrency(weekly * gameState.loanWeeksLeft)) over the loan.")) {
                        GFValueSlider(value: $wageShare, step: 5, range: 0...100, label: lending ? "Share of his wages they pay" : "Share of his wages you pay") { "\(Int($0))%" }
                            .buttonStyle(.borderless)
                    }

                    Section(header: Text("Loan fee"),
                            footer: Text(lending ? "What they pay you up front. Smaller clubs have little to spare." : gameState.askedLoanFee(for: player) == 0
                                         ? "His club don't usually charge a fee for him. A fee can make up for a smaller wage share."
                                         : "His club usually ask about \(Player.formatCurrency(gameState.askedLoanFee(for: player))). A bigger fee can make up for a smaller wage share.")) {
                        GFValueSlider(value: $fee, step: 10_000, range: 0...feeCeiling(player), label: "Loan fee") {
                            $0 == 0 ? "No fee" : Player.formatCurrency(Int($0))
                        }
                        .buttonStyle(.borderless)
                    }

                    Section(header: Text(lending ? "Playing time they promise" : "Playing time you promise"), footer: Text(lending ? "If they promise games and don't give them, you can recall him in a window." : role.detail)) {
                        Picker("Promise", selection: $role) {
                            ForEach(LoanRole.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Playing time promised")
                        Toggle(lending ? "Recall clause" : "January recall clause", isOn: $recallClause)
                            .accessibilityHint(lending
                                ? "Lets you take him back while a window is open. They pay a little less for it."
                                : "Lets his club take him back in January if he is not getting the games you promised. They ask for less in return.")
                    }

                    Section(header: Text("Purchase clause"), footer: Text(clauseFooter(player))) {
                        Picker("Clause", selection: $terms) {
                            ForEach(LoanTerms.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Purchase clause")
                        if terms != .plain {
                            GFValueSlider(value: $purchaseFee, step: 50_000,
                                          range: purchaseRange(player), label: "Purchase fee") { Player.formatCurrency(Int($0)) }
                                .buttonStyle(.borderless)
                        }
                    }

                    if let reply {
                        Section("Their answer") {
                            Text(replyText(reply))
                                .font(.subheadline.weight(.semibold))
                                .accessibilityAddTraits(.isStaticText)
                                .accessibilityFocused($replyFocused)
                            if case .counter(let share, let theirFee, let theirPurchase, _) = reply {
                                Button("Accept Their Terms") {
                                    wageShare = Double(share)
                                    fee = Double(theirFee)
                                    if let theirPurchase { purchaseFee = Double(theirPurchase) }
                                    submit()
                                }
                                .fontWeight(.semibold)
                            }
                        }
                    }

                    Section {
                        Button(done ? "Close" : "Submit Offer") { done ? dismiss() : submit() }
                            .fontWeight(.bold)
                            .disabled(isWalkedAway)
                    }
                } else {
                    Text("That player is no longer available.")
                }
            }
            .navigationTitle("Loan Talks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear(perform: setUp)
            .onChange(of: terms) { _, _ in
                if let player = located?.player, let asked = gameState.askedPurchaseFee(for: player, terms: terms) {
                    purchaseFee = Double(asked)
                }
            }
        }
    }

    private var isWalkedAway: Bool { gameState.loanCounter(for: talksKey)?.walkedAway == true && !done }

    private func setUp() {
        guard let player = located?.player else { return }
        wageShare = Double(gameState.minimumWageShare(for: player))
        fee = Double(gameState.askedLoanFee(for: player))
        role = player.age <= 21 ? .starter : .regular
        if lending, let offer = gameState.pendingTransferOffers.first(where: { $0.id == lendOfferId }) {
            wageShare = Double(max(gameState.loanRequestShare(offer, wage: player.wage), 50))
            fee = 0
            role = .regular
            recallClause = true
        }
        // Talks already under way open on their last terms.
        if let last = gameState.loanCounter(for: talksKey) {
            wageShare = Double(last.wageShare)
            fee = Double(last.fee)
        }
    }

    private func feeCeiling(_ player: Player) -> Double {
        Double(max(500_000, gameState.askedLoanFee(for: player) * 3, player.value / 5) / 10_000 * 10_000)
    }

    private func purchaseRange(_ player: Player) -> ClosedRange<Double> {
        let value = max(100_000, player.value)
        return Double(value / 2 / 50_000 * 50_000)...Double(value * 2 / 50_000 * 50_000 + 50_000)
    }

    private func clauseFooter(_ player: Player) -> String {
        if lending {
            switch terms {
            case .plain: return "No clause: he comes back to you in the summer."
            case .option: return "They may sign him at this fee during the loan. Clubs pay a little more for the chance."
            case .obligation: return "They must sign him at this fee when the loan ends. Only clubs that want him and can afford it agree."
            }
        }
        switch terms {
        case .plain: return "No clause: he goes back in the summer."
        case .option:
            return "You may sign him at this fee during the loan. His club want at least \(Player.formatCurrency(gameState.askedPurchaseFee(for: player, terms: .option) ?? 0)), and lend him for a little less if you meet it."
        case .obligation:
            return "You must sign him at this fee when the loan ends. His club want at least \(Player.formatCurrency(gameState.askedPurchaseFee(for: player, terms: .obligation) ?? 0)), and lend him for much less if you meet it."
        }
    }

    private func replyText(_ reply: LoanReply) -> String {
        switch reply {
        case .agreed(let text): return text
        case .counter(_, _, _, let message): return message
        case .refused(let text): return text
        }
    }

    private func submit() {
        let offer = LoanProposal(wageShare: Int(wageShare), fee: Int(fee), role: role, recallClause: recallClause,
                                 terms: terms, purchaseFee: Int(purchaseFee))
        let answer = lendOfferId.map { gameState.respondToLoanRequest(offerId: $0, offer) }
            ?? gameState.proposeLoan(playerId: playerId, offer)
        reply = answer
        if case .agreed = answer {
            done = true
            try? SaveManager.shared.autoSave(gameState: gameState)
        }
        // VoiceOver reads their answer before anything else.
        replyFocused = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { replyFocused = true }
    }
}
