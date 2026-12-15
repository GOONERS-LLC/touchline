//
//  ClubHubView.swift
//  Touchline
//
//  The Club screen: four tabs across the top (Squad, Training, Finances,
//  Trophies), each with a row of sub-tabs under it. It holds the screens
//  that used to sit as separate tiles on Home.
//

import SwiftUI

struct ClubHubView: View {
    @Environment(GameState.self) private var gameState

    enum Area: String, CaseIterable {
        case squad = "Squad", training = "Training", finances = "Finances", trophies = "Trophies"
    }

    enum Page: String, CaseIterable {
        // Squad
        case lineup = "Lineup", players = "Players", contracts = "Contracts", loans = "Loans"
        case youth = "Youth", staff = "Staff"
        // Training
        case session = "Training", teamTalk = "Team Talk", facilities = "Facilities", stadium = "Stadium"
        // Finances
        case money = "Overview", tickets = "Tickets", board = "Board"
        // Trophies
        case cabinet = "Cabinet", records = "Records", legends = "Legends"
        case champions = "Champions", awards = "Awards", goals = "Goals"

        var area: Area {
            switch self {
            case .lineup, .players, .contracts, .loans, .youth, .staff: return .squad
            case .session, .teamTalk, .facilities, .stadium: return .training
            case .money, .tickets, .board: return .finances
            case .cabinet, .records, .legends, .champions, .awards, .goals: return .trophies
            }
        }
    }

    /// The sub-tab last open in each area, so coming back from a player's
    /// profile lands where you were.
    nonisolated(unsafe) private static var remembered: [Area: Page] = [:]

    @State private var area: Area
    @State private var page: Page

    /// Opens an area on its last-used sub-tab, or on `page` when given.
    init(area: Area, page: Page? = nil) {
        let start = page ?? ClubHubView.remembered[area] ?? ClubHubView.pages(area)[0]
        _area = State(initialValue: start.area)
        _page = State(initialValue: start)
    }

    static func pages(_ area: Area) -> [Page] { Page.allCases.filter { $0.area == area } }

    var body: some View {
        VStack(spacing: 0) {
            GFTabs(selection: Binding(get: { area }, set: { newArea in
                       area = newArea
                       page = ClubHubView.remembered[newArea] ?? ClubHubView.pages(newArea)[0]
                   }),
                   options: Area.allCases.map { ($0, $0.rawValue) })
            GFTabs(selection: Binding(get: { page }, set: { newPage in
                       page = newPage
                       ClubHubView.remembered[newPage.area] = newPage
                   }),
                   options: ClubHubView.pages(area).map { ($0, $0.rawValue) }, compact: true)
                .padding(.top, 2)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.inClubHub, true)
        }
        .hubScreen(area.rawValue)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .lineup: SquadView(fixedSection: .lineup)
        case .players: SquadView(fixedSection: .players)
        case .contracts: SquadView(fixedSection: .contracts)
        case .loans: SquadView(fixedSection: .loans)
        case .youth: YouthAcademyView()
        case .staff: StaffView()
        case .session: TrainingView(part: .session)
        case .teamTalk: TrainingView(part: .teamTalk)
        case .facilities: TrainingView(part: .facilities)
        case .stadium: FinancesView(part: .stadium)
        case .money: FinancesView(part: .overview)
        case .tickets: FinancesView(part: .tickets)
        case .board: ManagerStatusView()
        case .cabinet: TrophyCabinetView()
        case .records: HistoryView(fixedSection: .records)
        case .legends: HistoryView(fixedSection: .legends)
        case .champions: HistoryView(fixedSection: .champions)
        case .awards: HistoryView(fixedSection: .awards)
        case .goals: HistoryView(fixedSection: .achievements)
        }
    }
}

// MARK: - Competitions and Manager

/// Competitions from Home: the table, fixtures, Europe and the news as tabs
/// across the top.
struct CompetitionsHubView: View {
    enum Tab: String, CaseIterable { case table = "Table", fixtures = "Fixtures", europe = "Continental", news = "News" }
    @State private var tab: Tab = .table

    var body: some View {
        VStack(spacing: 0) {
            GFTabs(selection: $tab)
            Group {
                switch tab {
                case .table: StandingsView()
                case .fixtures: MatchHistoryView()
                case .europe: EuropeanCompetitionsView()
                case .news: NewsFeedView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.inClubHub, true)
        }
        .hubScreen("Competitions")
    }
}

/// The manager's own screens from Home: profile and job offers as tabs.
struct ManagerHubView: View {
    @Environment(GameState.self) private var gameState
    enum Tab: String, CaseIterable { case profile = "Profile", jobs = "Job Offers" }
    @State private var tab: Tab = .profile

    var body: some View {
        VStack(spacing: 0) {
            GFTabs(selection: $tab, options: [
                (Tab.profile, "Profile"),
                (Tab.jobs, gameState.jobOffers.isEmpty ? "Job Offers" : "Job Offers (\(gameState.jobOffers.count))")
            ])
            Group {
                switch tab {
                case .profile: ManagerProfileView(fromManagerHub: true)
                case .jobs: JobOffersView(fromManagerHub: true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.inClubHub, true)
        }
        .hubScreen("Manager")
    }
}
