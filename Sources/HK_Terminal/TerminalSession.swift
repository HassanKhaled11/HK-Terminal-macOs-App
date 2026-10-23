import AppKit
import Darwin
import SwiftTerm

/// Terminal view that also counts what goes in and out, for Session Stats.
final class HKTerminalView: LocalProcessTerminalView {
    var onEnter: ((Int) -> Void)?
    var onNewlines: ((Int) -> Void)?

    override func send(source: TerminalView, data: ArraySlice<UInt8>) {
        let n = data.reduce(0) { $1 == 13 ? $0 + 1 : $0 }
        if n > 0 { onEnter?(n) }
        super.send(source: source, data: data)
    }

    override func dataReceived(slice: ArraySlice<UInt8>) {
        let n = slice.reduce(0) { $1 == 10 ? $0 + 1 : $0 }
        if n > 0 { onNewlines?(n) }
        super.dataReceived(slice: slice)
    }
}

/// One shell process and its terminal view. The same view object is moved
/// wherever the session is shown: a tab, the pinned column, or a pop-out window.
final class TerminalSession: ObservableObject, Identifiable, LocalProcessTerminalViewDelegate {
    let id = UUID()
    let view: HKTerminalView
    let customTitle: String?
    @Published private(set) var programTitle: String? = nil
    @Published private(set) var directory: String? = nil
    var onExit: ((TerminalSession) -> Void)?
    private(set) var hasExited = false
    private let shellPath: String

    // Plain (not @Published) so heavy output doesn't redraw the UI; Session Stats polls them.
    private(set) var linesTyped = 0
    private(set) var outputLines = 0

    /// A mode-given name wins, then a title set by the program (e.g. vim), then the folder name.
    var title: String {
        if let t = customTitle, !t.isEmpty { return t }
        if let t = programTitle, !t.isEmpty { return t }
        if let d = directory { return Self.folderName(d) }
        return (shellPath as NSString).lastPathComponent
    }

    init(theme: TerminalTheme, fontSize: CGFloat, opacity: CGFloat,
         workingDirectory: String?, command: String? = nil, customTitle: String? = nil) {
        shellPath = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        self.customTitle = customTitle
        view = HKTerminalView(frame: NSRect(x: 0, y: 0, width: 640, height: 400))
        theme.apply(to: view, fontSize: fontSize, opacity: opacity)
        view.processDelegate = self
        view.onEnter = { [weak self] n in Self.onMain { self?.linesTyped += n } }
        view.onNewlines = { [weak self] n in Self.onMain { self?.outputLines += n } }
        start(in: workingDirectory ?? NSHomeDirectory())
        if let command, !command.trimmingCharacters(in: .whitespaces).isEmpty { run(command) }
    }

    private func start(in directory: String) {
        var env = ProcessInfo.processInfo.environment
        env["TERM"] = "xterm-256color"
        env["COLORTERM"] = "truecolor"
        env["TERM_PROGRAM"] = "HK_Terminal"
        if env["LANG"] == nil { env["LANG"] = "en_US.UTF-8" }
        let loginName = "-" + (shellPath as NSString).lastPathComponent   // "-zsh" = login shell
        view.startProcess(executable: shellPath,
                          args: [],
                          environment: env.map { "\($0.key)=\($0.value)" },
                          execName: loginName,
                          currentDirectory: directory)
        self.directory = directory
    }

    /// Types a command into the shell. When the command quits you are back at the prompt.
    func run(_ command: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, !self.hasExited else { return }
            self.view.process?.send(data: ArraySlice(Array((command + "\r").utf8)))
        }
    }

    /// Hang up the shell (interactive shells ignore SIGTERM, so SIGHUP is used).
    func terminate() {
        guard !hasExited else { return }
        hasExited = true
        if let pid = view.process?.shellPid, pid > 0 { kill(pid, SIGHUP) }
    }

    /// Reads the shell's real working directory so titles, splits and stats follow `cd`.
    func refreshDirectory() {
        guard !hasExited, let pid = view.process?.shellPid, pid > 0 else { return }
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return }
        let path = withUnsafeBytes(of: info.pvi_cdir.vip_path) { raw in
            String(cString: raw.bindMemory(to: CChar.self).baseAddress!)
        }
        if !path.isEmpty, path != directory { directory = path }
    }

    private static func folderName(_ path: String) -> String {
        if path == NSHomeDirectory() { return "~" }
        let name = (path as NSString).lastPathComponent
        return name.isEmpty ? "/" : name
    }

    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    // MARK: LocalProcessTerminalViewDelegate

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}

    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {
        DispatchQueue.main.async { self.programTitle = title }
    }

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

    func processTerminated(source: TerminalView, exitCode: Int32?) {
        DispatchQueue.main.async {
            let alreadyHandled = self.hasExited
            self.hasExited = true
            if !alreadyHandled { self.onExit?(self) }
        }
    }
}
