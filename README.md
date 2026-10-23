# HK_Terminal

A native macOS terminal (SwiftUI + [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm)) with tabs,
split and pinned panes, pop-out windows, work modes with saved layouts, a live Session Stats panel,
18 era themes with a colour editor, and wallpaper with adjustable transparency.

Requires macOS 13 or later and Xcode 15 or later.

## Run

    swift run          # quick try
    ./make-app.sh      # builds HK_Terminal.app with its icon; drag it into /Applications
    open Package.swift # develop in Xcode (⌘R)

## Work modes

Pick a mode from the **Mode** menu at the left of the toolbar, or in **Options → General**.
A mode opens its saved layout and reopens on the next launch. Edit modes in **Options → Modes**.

Each pane in a mode has:
- **Type:** *Terminal* or *Session Stats*.
- **Placement:** *Main tab* or *Pinned (right side)*. Pinned panes stack top to bottom in list order, so the first one sits in the top-right corner.
- **Run on start:** a command typed into the shell, e.g. `vim`, `npm run dev`, `top -o cpu`. When it quits you are back at the prompt.
- **Start folder** and an optional **Title**.
- **Coding terminal:** the terminal that Session Stats watches.

Built-in **Coding Mode**: a *Code* terminal in the main tab, with *Session Stats* pinned top right and *vim* pinned below it.
Other defaults are *Standard*, *Monitoring* (pins `top`) and *Retro* (switches to the VT100 theme). Restore them under Modes → Defaults.

## Session Stats

Counts from the moment the panel starts watching the coding terminal:

| Metric | Source |
|---|---|
| Lines added / removed / net, files changed | git, in whatever repository the coding terminal has `cd`'d into: commits, staged and unstaged edits, and new untracked files since the session started |
| Commands entered | Return presses typed in the coding terminal |
| Output lines | lines the terminal printed |
| Session time | time since the panel started or was reset |

The panel's ↻ button switches it to the focused terminal; ⟲ resets the counters. Add one anytime with ⇧⌘S.
Line counts need git (Xcode Command Line Tools or Homebrew git).

## Themes

Oldest first: Teletype ASR-33 (1963), DEC VT05 (1970), IBM 3270 (1971), Apple II (1977), DEC VT100 (1978),
IBM PC · MS-DOS (1981), ZX Spectrum (1982), Commodore 64 (1982), Amber Monochrome (1983), Macintosh (1984),
Turbo Pascal IDE (1987), NeXTSTEP (1989), Windows 3.1 (1992), Solaris CDE (1993), BeOS (1995),
Mac OS 8 Platinum (1997), Modern Dark, Modern Light.

In **Options → Themes** you can edit any theme's terminal colours, all 16 ANSI colours, window chrome colours,
font, chrome style (classic desktop, retro terminal, modern), pinstripes and CRT scanlines.
Edited built-ins show a • and can be reset to the original. Duplicate a theme to make your own.

## Shortcuts

⌘T new tab · ⌘1–9 go to tab · ⌘D / ⇧⌘D split right / down · ⇧⌘L flip split · ⇧⌘P pin pane ·
⇧⌘O pop out · ⇧⌘K keep window on top · ⇧⌘S add Session Stats · ⇧⌘M choose mode ·
⇧⌘W close pane · ⌥⌘W close tab

## Icon

`Icon/AppIcon.png` (1024 px) is used by `make-app.sh`. `Icon/make_icon.py` regenerates it (needs Pillow).
