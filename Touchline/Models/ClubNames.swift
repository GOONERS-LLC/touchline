//
//  ClubNames.swift
//  Touchline
//
//  Clubs go by the names fans use: "Bournemouth", not "AFC Bournemouth";
//  "Köln", not "1. FC Köln"; "Toronto", not "Toronto FC". A leading or
//  trailing FC, AFC, SC or CF (and "1. FC") is dropped. Names where the
//  letters are part of the name itself are left alone, and a few clubs get
//  the name they are known by.
//

import Foundation

extension Club {
    /// Names whose everyday form is not just the name without FC.
    private static let knownAs: [String: String] = [
        "Vitória SC": "Vitória de Guimarães",
        "Jong FC Utrecht": "Jong Utrecht",
        "Paris FC": "Paris FC",
        "Miami FC": "Miami FC",
        "Brooklyn FC": "Brooklyn FC",
        "Bucheon FC 1995": "Bucheon",
    ]

    private static let prefixes = ["1. FC ", "AFC ", "FC ", "SC ", "CF "]
    private static let suffixes = [" AFC", " FC", " SC", " CF"]

    /// The name fans use for a club.
    public static func commonName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let known = knownAs[trimmed] { return known }
        var result = trimmed
        for p in prefixes where result.hasPrefix(p) {
            let rest = String(result.dropFirst(p.count))
            if rest.count >= 3 { result = rest }
            break
        }
        for s in suffixes where result.hasSuffix(s) {
            let rest = String(result.dropLast(s.count))
            if rest.count >= 3 { result = rest }
            break
        }
        return result
    }
}
