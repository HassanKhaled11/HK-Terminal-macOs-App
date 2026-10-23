import Combine
import Foundation

struct CodeStats: Equatable {
    var added = 0
    var removed = 0
    var files = 0
    var repoName: String? = nil      // nil = not inside a git repository
}

/// Live counters for one "coding terminal".
/// Line counts come from git: everything added/removed in the terminal's repository
/// since this widget started watching it (commits, staged, unstaged and new files).
final class SessionStatsModel: ObservableObject, Identifiable {
    let id = UUID()
    let title: String
    @Published var metrics: [StatMetric]
    @Published private(set) var stats = CodeStats()
    @Published private(set) var linesTyped = 0
    @Published private(set) var outputLines = 0
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var trackedTitle = "—"
    @Published private(set) var gitMissing = false

    private(set) weak var tracked: TerminalSession?
    private var started = Date()
    private var typedOffset = 0
    private var outputOffset = 0
    private var ticks = 0
    private var gitBusy = false
    private var timer: AnyCancellable?

    // Touched only on `queue`.
    private let queue = DispatchQueue(label: "hk.session-stats")
    private var baselines: [String: Baseline] = [:]
    private struct Baseline { let commit: String; let untrackedFiles: Int; let untrackedLines: Int }
    private static let emptyTree = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"
    private static let gitPath: String? = {
        let fm = FileManager.default
        for p in ["/opt/homebrew/bin/git", "/usr/local/bin/git"] where fm.isExecutableFile(atPath: p) { return p }
        // /usr/bin/git is only a shim: avoid triggering the "install developer tools" dialog.
        let hasCLT = fm.fileExists(atPath: "/Library/Developer/CommandLineTools/usr/bin/git")
            || fm.fileExists(atPath: "/Applications/Xcode.app/Contents/Developer/usr/bin/git")
        return hasCLT ? "/usr/bin/git" : nil
    }()

    init(title: String, metrics: [StatMetric], tracking session: TerminalSession?) {
        self.title = title
        self.metrics = metrics
        track(session)
        timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    var usesGit: Bool { metrics.contains { $0.usesGit } }

    func track(_ session: TerminalSession?) {
        tracked = session
        reset()
    }

    /// Starts counting from zero again.
    func reset() {
        started = Date()
        typedOffset = tracked?.linesTyped ?? 0
        outputOffset = tracked?.outputLines ?? 0
        stats = CodeStats()
        queue.async { self.baselines = [:] }
        tick()
    }

    func value(for metric: StatMetric) -> String {
        switch metric {
        case .linesAdded: return "+" + stats.added.formatted()
        case .linesRemoved: return "−" + stats.removed.formatted()
        case .netLines:
            let net = stats.added - stats.removed
            return (net > 0 ? "+" : "") + net.formatted()
        case .filesChanged: return stats.files.formatted()
        case .linesTyped: return linesTyped.formatted()
        case .outputLines: return outputLines.formatted()
        case .sessionTime:
            let s = Int(elapsed)
            return s >= 3600 ? String(format: "%dh %02dm", s / 3600, (s % 3600) / 60)
                             : String(format: "%dm %02ds", s / 60, s % 60)
        }
    }

    private func tick() {
        elapsed = Date().timeIntervalSince(started)
        guard let s = tracked, !s.hasExited else {
            trackedTitle = "Coding terminal closed"
            return
        }
        trackedTitle = s.title
        linesTyped = s.linesTyped - typedOffset
        outputLines = s.outputLines - outputOffset
        ticks += 1
        guard usesGit, ticks % 3 == 1, !gitBusy, let dir = s.directory else { return }
        guard let git = Self.gitPath else { gitMissing = true; return }
        gitBusy = true
        queue.async { [weak self] in
            let result = self?.computeStats(in: dir, git: git)
            DispatchQueue.main.async {
                self?.gitBusy = false
                if let result { self?.stats = result }
            }
        }
    }

    // MARK: git (runs on `queue`)

    private func computeStats(in dir: String, git: String) -> CodeStats {
        guard let root = run(git, ["-C", dir, "rev-parse", "--show-toplevel"])?
            .trimmingCharacters(in: .whitespacesAndNewlines), !root.isEmpty else { return CodeStats() }

        if baselines[root] == nil {
            let head = run(git, ["-C", root, "rev-parse", "--verify", "-q", "HEAD"])?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let u = untracked(root, git: git)
            baselines[root] = Baseline(commit: head.isEmpty ? Self.emptyTree : head,
                                       untrackedFiles: u.files, untrackedLines: u.lines)
        }
        let base = baselines[root]!
        var result = CodeStats(repoName: (root as NSString).lastPathComponent)
        if let out = run(git, ["-C", root, "diff", "--numstat", base.commit]) {
            for line in out.split(separator: "\n") {
                let parts = line.split(separator: "\t")
                guard parts.count >= 3 else { continue }
                result.added += Int(parts[0]) ?? 0      // "-" for binary files
                result.removed += Int(parts[1]) ?? 0
                result.files += 1
            }
        }
        let u = untracked(root, git: git)
        result.added += max(0, u.lines - base.untrackedLines)
        result.files += max(0, u.files - base.untrackedFiles)
        return result
    }

    /// New files git doesn't track yet (respecting .gitignore), counted line by line.
    private func untracked(_ root: String, git: String) -> (files: Int, lines: Int) {
        guard let out = run(git, ["-C", root, "ls-files", "--others", "--exclude-standard", "-z"]) else { return (0, 0) }
        let paths = out.split(separator: "\0").prefix(400)
        var lines = 0
        for p in paths {
            let url = URL(fileURLWithPath: root).appendingPathComponent(String(p))
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 2_000_000,
                  let data = try? Data(contentsOf: url), !data.contains(0) else { continue }
            lines += data.reduce(0) { $1 == 10 ? $0 + 1 : $0 }
        }
        return (paths.count, lines)
    }

    private func run(_ exe: String, _ args: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }
}
