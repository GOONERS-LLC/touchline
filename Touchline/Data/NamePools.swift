//
//  NamePools.swift
//  Touchline
//
//  Nationality-appropriate names for generated players (filler squads, youth
//  intakes and regens), so a generated Spanish second-division side is not
//  full of "James Smith"s.
//

import Foundation

public struct NamePool {
    public let nationality: String
    public let firstNames: [String]
    public let lastNames: [String]

    public func randomName() -> (first: String, last: String) {
        (firstNames.randomElement() ?? "Alex", lastNames.randomElement() ?? "Silva")
    }
}

public enum NamePools {

    public static let england = NamePool(nationality: "England",
        firstNames: ["James", "Jack", "Harry", "Oliver", "George", "Charlie", "Alfie", "Freddie", "Archie", "Theo",
                     "Tom", "Callum", "Josh", "Ben", "Lewis", "Ryan", "Jordan", "Kieran", "Connor", "Reece", "Tyrese", "Jayden"],
        lastNames: ["Smith", "Jones", "Taylor", "Brown", "Williams", "Wilson", "Davies", "Robinson", "Wright", "Thompson",
                    "Evans", "Walker", "Roberts", "Green", "Hall", "Wood", "Clarke", "Hughes", "Turner", "Cole", "Barnes", "Ward"])

    public static let scotland = NamePool(nationality: "Scotland",
        firstNames: ["Callum", "Lewis", "Ross", "Euan", "Fraser", "Jamie", "Kyle", "Liam", "Scott", "Craig", "Ryan", "Andrew", "Stuart", "Cameron"],
        lastNames: ["MacDonald", "Campbell", "Stewart", "Robertson", "Murray", "Fraser", "Ferguson", "McLean", "Reid", "Hamilton",
                    "Paterson", "McKenzie", "Grant", "Duncan", "Mackay", "Watt"])

    public static let spain = NamePool(nationality: "Spain",
        firstNames: ["Álvaro", "Pablo", "Sergio", "Javier", "Diego", "Adrián", "Iván", "Raúl", "Marcos", "Hugo", "Unai",
                     "Iker", "Rubén", "Jorge", "Alejandro", "Mario", "Daniel", "Carlos", "Víctor", "Íñigo"],
        lastNames: ["García", "Fernández", "González", "Rodríguez", "López", "Martínez", "Sánchez", "Pérez", "Gómez", "Martín",
                    "Jiménez", "Ruiz", "Hernández", "Díaz", "Moreno", "Muñoz", "Álvarez", "Romero", "Navarro", "Torres"])

    public static let italy = NamePool(nationality: "Italy",
        firstNames: ["Lorenzo", "Matteo", "Alessandro", "Andrea", "Francesco", "Riccardo", "Federico", "Davide", "Simone",
                     "Gabriele", "Luca", "Marco", "Giorgio", "Nicolò", "Tommaso", "Pietro", "Daniele", "Stefano"],
        lastNames: ["Rossi", "Russo", "Ferrari", "Esposito", "Bianchi", "Romano", "Colombo", "Ricci", "Marino", "Greco",
                    "Bruno", "Gallo", "Conti", "De Luca", "Costa", "Giordano", "Mancini", "Rizzo", "Lombardi", "Moretti"])

    public static let germany = NamePool(nationality: "Germany",
        firstNames: ["Lukas", "Leon", "Finn", "Jonas", "Paul", "Felix", "Maximilian", "Tim", "Niklas", "Jan", "Moritz",
                     "Florian", "Tobias", "Kevin", "Marvin", "Julian", "Fabian", "Dennis"],
        lastNames: ["Müller", "Schmidt", "Schneider", "Fischer", "Weber", "Meyer", "Wagner", "Becker", "Schulz", "Hoffmann",
                    "Koch", "Richter", "Klein", "Wolf", "Schröder", "Neumann", "Braun", "Zimmermann", "Krüger", "Hartmann"])

    public static let france = NamePool(nationality: "France",
        firstNames: ["Lucas", "Hugo", "Théo", "Mathis", "Enzo", "Louis", "Nathan", "Maxime", "Clément", "Antoine",
                     "Yanis", "Bastien", "Florian", "Kylian", "Rayan", "Quentin", "Romain", "Adrien"],
        lastNames: ["Martin", "Bernard", "Dubois", "Thomas", "Robert", "Richard", "Petit", "Durand", "Leroy", "Moreau",
                    "Simon", "Laurent", "Lefebvre", "Michel", "Garcia", "Fournier", "Girard", "Bonnet", "Mercier", "Diallo"])

    public static let portugal = NamePool(nationality: "Portugal",
        firstNames: ["João", "Rodrigo", "Tiago", "Diogo", "Gonçalo", "Rúben", "Pedro", "Francisco", "Miguel", "Afonso", "Rafael", "Bruno"],
        lastNames: ["Silva", "Santos", "Ferreira", "Pereira", "Oliveira", "Costa", "Rodrigues", "Martins", "Sousa", "Gomes", "Lopes", "Carvalho"])

    public static let netherlands = NamePool(nationality: "Netherlands",
        firstNames: ["Daan", "Sem", "Lars", "Thijs", "Jesse", "Bram", "Ruben", "Stijn", "Joey", "Milan", "Luuk", "Jens"],
        lastNames: ["de Jong", "Jansen", "de Vries", "van den Berg", "Bakker", "Visser", "Smit", "Meijer", "de Boer", "Mulder", "Dekker", "Bos"])

    public static let brazil = NamePool(nationality: "Brazil",
        firstNames: ["Gabriel", "Lucas", "Matheus", "Pedro", "Vinícius", "Rafael", "Felipe", "Gustavo", "Thiago", "Caio", "Igor", "Bruno"],
        lastNames: ["Silva", "Santos", "Oliveira", "Souza", "Lima", "Pereira", "Costa", "Ribeiro", "Almeida", "Carvalho", "Gomes", "Rocha"])

    public static let argentina = NamePool(nationality: "Argentina",
        firstNames: ["Santiago", "Matías", "Nicolás", "Facundo", "Agustín", "Tomás", "Lautaro", "Franco", "Joaquín", "Gonzalo", "Emiliano", "Thiago"],
        lastNames: ["González", "Rodríguez", "Gómez", "Fernández", "López", "Díaz", "Martínez", "Pérez", "Romero", "Sosa", "Álvarez", "Acosta"])

    /// Nationalities that commonly appear in other countries' squads.
    public static let international = NamePool(nationality: "Nigeria",
        firstNames: ["Samuel", "Emmanuel", "Moussa", "Ibrahim", "Kwame", "Yusuf", "Ismaïla", "Victor", "Christian", "Joseph"],
        lastNames: ["Mensah", "Okafor", "Diallo", "Traoré", "Koné", "Adeyemi", "Boateng", "Ndiaye", "Sarr", "Osei"])

    /// The home pool for a league country.
    public static func pool(for country: LeagueCountry) -> NamePool {
        switch country {
        case .england: return england
        case .scotland: return scotland
        case .spain: return spain
        case .italy: return italy
        case .germany, .austria, .switzerland: return germany
        case .france, .belgium: return france
        case .portugal: return portugal
        case .netherlands: return netherlands
        case .brazil: return brazil
        case .argentina: return argentina
        default: return further[country] ?? international
        }
    }

    /// Countries that share a language share its names.
    private static func pool(_ nationality: String, _ source: NamePool) -> NamePool {
        NamePool(nationality: nationality, firstNames: source.firstNames, lastNames: source.lastNames)
    }

    private static func pool(_ nationality: String, _ first: String, _ last: String) -> NamePool {
        NamePool(nationality: nationality, firstNames: first.components(separatedBy: " "), lastNames: last.components(separatedBy: " "))
    }

    private static let arabic = pool("Egypt",
        "Mohamed Ahmed Mahmoud Omar Youssef Karim Hassan Ali Ibrahim Khaled Amr Tarek Mostafa Hamza Bilal Walid Nasser Salem",
        "Hassan Ibrahim Mansour Saleh Khalil Fathy Nasser Salem Farouk Hamdi Sabry Said Younes Rashid Kamal Amin Zaki Gaber")
    private static let maghrebi = pool("Morocco",
        "Yassine Ayoub Achraf Anas Hamza Zakaria Mehdi Bilal Ilyas Reda Soufiane Walid Amine Oussama Nabil Ismail",
        "Alaoui Bennani Amrani Haddad Cherif Benali Mansouri Ziani Belkacem Saidi Bouzid Hamdaoui Khelifi Brahimi Slimani Jebali")

    private static let further: [LeagueCountry: NamePool] = [
        .colombia: pool("Colombia", argentina), .uruguay: pool("Uruguay", argentina), .ecuador: pool("Ecuador", argentina),
        .peru: pool("Peru", argentina), .paraguay: pool("Paraguay", argentina), .chile: pool("Chile", argentina),
        .costaRica: pool("Costa Rica", argentina), .mexico: pool("Mexico", spain),
        .unitedStates: pool("United States", england), .australia: pool("Australia", england),
        .egypt: arabic, .saudiArabia: pool("Saudi Arabia", arabic), .qatar: pool("Qatar", arabic),
        .unitedArabEmirates: pool("United Arab Emirates", arabic),
        .morocco: maghrebi, .tunisia: pool("Tunisia", maghrebi), .algeria: pool("Algeria", maghrebi),
        .southAfrica: pool("South Africa",
            "Thabo Sipho Lebo Themba Bongani Teboho Siyabonga Kagiso Mpho Lucky Sibusiso Tshepo Evidence Grant",
            "Dlamini Nkosi Mokoena Khumalo Ndlovu Zulu Mabaso Sithole Molefe Mthembu Maseko Modise Shabalala Jali"),
        .iran: pool("Iran",
            "Ali Mohammad Reza Mehdi Amir Hossein Saeid Milad Omid Morteza Shahriar Arman Pouya Farhad",
            "Rezaei Hosseini Ahmadi Karimi Mohammadi Moradi Jafari Rahimi Hashemi Ebrahimi Akbari Sharifi Norouzi Kazemi"),
        .china: pool("China",
            "Wei Hao Lei Jun Chao Peng Yang Tao Bin Kai Ming Yu Xin Long",
            "Wang Li Zhang Liu Chen Yang Zhao Huang Wu Zhou Xu Sun Zhu Gao"),
        .japan: pool("Japan",
            "Haruto Yuto Sota Ren Takumi Daiki Kaito Shota Ryo Kenta Yuki Hiroki Koki Tatsuya",
            "Sato Suzuki Takahashi Tanaka Watanabe Ito Yamamoto Nakamura Kobayashi Kato Yoshida Yamada Sasaki Matsumoto"),
        .southKorea: pool("Korea, South",
            "Min-jun Ji-hoon Seung-woo Hyun-woo Jae-sung Dong-hyun Sang-min Tae-hwan Young-jae Jun-ho Seong-jin Woo-young",
            "Kim Lee Park Choi Jung Kang Cho Yoon Jang Lim Han Oh"),
        .turkey: pool("Türkiye",
            "Emre Burak Mert Kerem Yusuf Arda Can Ozan Hakan Umut Enes Furkan Berkay Salih",
            "Yılmaz Kaya Demir Çelik Şahin Yıldız Öztürk Aydın Arslan Doğan Kılıç Aslan Çetin Koç"),
        .greece: pool("Greece",
            "Giorgos Dimitris Kostas Nikos Giannis Christos Panagiotis Vasilis Thanasis Manolis Stavros Petros",
            "Papadopoulos Pappas Vlachos Georgiou Nikolaidis Makris Dimitriou Karagiannis Antoniou Ioannidis Lazaridis Kostopoulos"),
        .denmark: pool("Denmark",
            "Mikkel Frederik Rasmus Emil Mathias Oliver Kasper Jonas Christian Magnus Anders Victor",
            "Jensen Nielsen Hansen Pedersen Andersen Christensen Larsen Sørensen Rasmussen Olsen Madsen Kristensen"),
        .norway: pool("Norway",
            "Magnus Henrik Sander Kristian Ola Jonas Erik Martin Sondre Andreas Fredrik Tobias",
            "Hansen Johansen Olsen Larsen Andersen Nilsen Berg Haugen Hagen Solberg Moen Dahl"),
        .sweden: pool("Sweden",
            "Erik Oscar Viktor Anton Gustav Filip Emil Albin Ludvig Axel Hugo Isak",
            "Andersson Johansson Karlsson Nilsson Eriksson Larsson Olsson Persson Svensson Lindberg Lindström Berglund"),
        .poland: pool("Poland",
            "Jakub Kacper Mateusz Piotr Michał Bartosz Kamil Paweł Tomasz Dawid Szymon Filip",
            "Nowak Kowalski Wiśniewski Wójcik Kamiński Lewandowski Zieliński Szymański Woźniak Kozłowski Mazur Krawczyk"),
        .czechRepublic: pool("Czech Republic",
            "Jan Tomáš Jakub Lukáš Ondřej Petr Vojtěch Adam Matěj David Michal Filip",
            "Novák Svoboda Novotný Dvořák Černý Procházka Kučera Veselý Horák Němec Pokorný Marek"),
        .croatia: pool("Croatia",
            "Luka Ivan Marko Josip Ante Mateo Nikola Dominik Petar Filip Karlo Toni",
            "Horvat Kovačević Babić Marić Jurić Novak Knežević Vuković Perić Pavić Matić Tomić"),
        .serbia: pool("Serbia",
            "Nikola Marko Stefan Luka Aleksandar Miloš Filip Nemanja Uroš Dušan Vladimir Petar",
            "Jovanović Petrović Nikolić Marković Đorđević Stojanović Ilić Stanković Pavlović Milošević Savić Kostić"),
        .romania: pool("Romania",
            "Andrei Alexandru Mihai Ionuț Cristian Florin Răzvan Vlad Denis Ștefan Darius Bogdan",
            "Popescu Ionescu Popa Radu Dumitru Stan Stoica Gheorghe Matei Ciobanu Marin Rusu"),
        .russia: pool("Russia",
            "Aleksandr Dmitri Maksim Ivan Sergei Andrei Nikita Artyom Daniil Kirill Roman Ilya",
            "Ivanov Smirnov Kuznetsov Popov Sokolov Lebedev Kozlov Novikov Morozov Petrov Volkov Zaitsev"),
        .ukraine: pool("Ukraine",
            "Oleksandr Andriy Mykola Dmytro Vladyslav Bohdan Artem Serhiy Yuriy Taras Maksym Ivan",
            "Shevchenko Kovalenko Bondarenko Tkachenko Kravchenko Boyko Koval Melnyk Savchenko Rudenko Marchenko Lysenko"),
    ]

    }

    /// A believable name and nationality for a player at a club in `country`:
    /// mostly home-grown, with a share of foreign players as in real squads.
    public static func randomIdentity(for country: LeagueCountry) -> (first: String, last: String, nationality: String) {
        let home = pool(for: country)
        let foreignPools = [england, spain, france, portugal, brazil, argentina, netherlands, germany, italy, international]
            .filter { $0.nationality != home.nationality }
        let chosen = Double.random(in: 0..<1) < 0.75 ? home : (foreignPools.randomElement() ?? home)
        let name = chosen.randomName()
        if chosen.nationality == "Nigeria" {
            // The "international" pool spans several West African nations.
            let nations = ["Nigeria", "Ghana", "Senegal", "Ivory Coast", "Mali"]
            return (name.first, name.last, nations.randomElement() ?? "Nigeria")
        }
        return (name.first, name.last, chosen.nationality)
    }
}
