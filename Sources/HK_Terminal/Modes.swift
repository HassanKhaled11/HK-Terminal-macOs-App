import Foundation

enum PaneAxis: String, Codable, CaseIterable { case horizontal, vertical }

enum PaneKind: String, Codable, CaseIterable, Identifiable {
    case shell, sessionStats
    var id: String { rawValue }
    var label: String { self == .shell ? "Terminal" : "Session Stats" }
}

enum PanePlacement: String, Codable, CaseIterable, Identifiable {
    case main, pinned
    var id: String { rawValue }
    var label: String { self == .main ? "Main tab" : "Pinned (right side)" }
}

/// What a Session Stats pane can show about the coding terminal.
enum StatMetric: String, Codable, CaseIterable, Identifiable {
    case linesAdded, linesRemoved, netLines, filesChanged, linesTyped, outputLines, sessionTime
    var id: String { rawValue }
    var label: String {
        switch self {
        case .linesAdded: return "Lines added"
        case .linesRemoved: return "Lines removed"
        case .netLines: return "Net lines"
        case .filesChanged: return "Files changed"
        case .linesTyped: return "Commands entered"
        case .outputLines: return "Output lines"
        case .sessionTime: return "Session time"
        }
    }
    var usesGit: Bool { [.linesAdded, .linesRemoved, .netLines, .filesChanged].contains(self) }
}

/// One pane in a mode's saved layout.
struct PaneSpec: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""                       // blank = automatic (program title / folder)
    var kind: PaneKind = .shell
    var placement: PanePlacement = .main
    var command = ""                     // typed into the shell on start, e.g. "vim"
    var directory = ""                   // blank = home folder
    var isCodingTerminal = false         // the terminal Session Stats panes watch
    var metrics: [StatMetric] = StatMetric.allCases
}

/// A work mode: a saved layout of panes, plus an optional theme.
struct ModeLayout: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var symbol: String                   // SF Symbol name
    var themeID: String? = nil           // nil = keep current theme
    var mainAxis: PaneAxis = .horizontal
    var panes: [PaneSpec]

    static var defaults: [ModeLayout] {
        [
            ModeLayout(name: "Standard", symbol: "terminal",
                       panes: [PaneSpec(isCodingTerminal: true)]),
            ModeLayout(name: "Coding Mode", symbol: "chevron.left.forwardslash.chevron.right",
                       panes: [
                           PaneSpec(title: "Code", isCodingTerminal: true),
                           PaneSpec(title: "Session Stats", kind: .sessionStats, placement: .pinned),
                           PaneSpec(title: "vim", placement: .pinned, command: "vim"),
                       ]),
            ModeLayout(name: "Monitoring", symbol: "speedometer",
                       panes: [
                           PaneSpec(isCodingTerminal: true),
                           PaneSpec(title: "CPU", placement: .pinned, command: "top -o cpu"),
                       ]),
            ModeLayout(name: "Retro", symbol: "tv", themeID: TerminalTheme.vt100.id,
                       panes: [PaneSpec(isCodingTerminal: true)]),
        ]
    }
}
