/// The maps to fight in. They all share one floor height, so the only rule that differs is where the walls are.
enum Arena: Int, CaseIterable {
    case vatWorks, alchemistLab, undercityAlley, sludgeWorks, mutantGreenhouse, sunsetRooftop, inkTemple

    var name: String {
        switch self {
        case .vatWorks: return "Vat works"
        case .alchemistLab: return "Alchemist lab"
        case .undercityAlley: return "Undercity alley"
        case .sludgeWorks: return "Sludge works"
        case .mutantGreenhouse: return "Mutant greenhouse"
        case .sunsetRooftop: return "Sunset rooftop"
        case .inkTemple: return "Ink temple"
        }
    }

    /// The pictures in the asset catalog are called Arena and Thumb followed by this.
    var picture: String {
        switch self {
        case .vatWorks: return "VatWorks"
        case .alchemistLab: return "AlchemistLab"
        case .undercityAlley: return "UndercityAlley"
        case .sludgeWorks: return "SludgeWorks"
        case .mutantGreenhouse: return "MutantGreenhouse"
        case .sunsetRooftop: return "SunsetRooftop"
        case .inkTemple: return "InkTemple"
        }
    }

    /// Where the walls are. The rooftop and the temple have none in the art, so theirs are invisible.
    var stage: Stage {
        switch self {
        case .sunsetRooftop, .inkTemple: return .open
        default: return .vatWorks
        }
    }

    /// The map `steps` further along, going around at the ends.
    func next(_ steps: Int) -> Arena {
        let n = Arena.allCases.count
        return Arena(rawValue: ((rawValue + steps) % n + n) % n)!
    }
}
