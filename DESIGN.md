# stroma: design and reasons

What the kit is for and why it is built the way it is. `README.md` is how to use it.

## The job

Small helpers that run all day in the background (a brightness cap, a reminder, a status gauge) keep needing the same
few things: a way to show something briefly without stealing focus, a consistent look, a log, a little saved state,
and a LaunchAgent that keeps them running. stroma is those pieces, and nothing a single helper needs alone.

## Decisions

- **Apple frameworks and tools only.** No third-party code, so a helper built on it has nothing to audit or update but
  the OS, and builds with nothing but Xcode or the Command Line Tools.
- **Nothing takes the keyboard or the mouse unless it must.** The banner and the gauge are non-activating panels that
  ignore the mouse; a gauge's button lives in a window of its own, so it alone takes clicks. A background helper that
  steals focus breaks whatever the person was typing.
- **The app becomes an accessory before any panel exists.** Panels made earlier cannot join another app's full-screen
  space, so the gauge would be hidden exactly when a full-screen app is in front.
- **One fixed size for the gauge.** Its text changes; its frame never does, so it never reflows or jumps while read.
- **System colors and fonts.** Dark mode, increased contrast and the person's accent color follow without code.
- **Shape, type and motion live in one token file; colors do not.** `tokens/house.tokens.json` (the Design Tokens
  Format Module 2025.10) holds the sizes, corner radius, type and durations, so a native helper and a web page that
  should look alike read the same numbers. A small Swift script writes it out as `Sources/Stroma/Tokens.swift` and
  `tokens/house.css`; both are committed, so nothing reads JSON at run time and a mistake shows when building, and a
  test fails when either is out of date. Colors stay out because a system color ("the user's accent") is a name macOS
  resolves when it draws, not a value a file can hold, and a web page read on another device has no such accent. A
  program that cannot depend on this package keeps a copy of `Tokens.swift`; its first line says where it came from.
  A general converter (Style Dictionary) was not used: it writes Swift for UIKit and SwiftUI, not AppKit, and a Node
  tool for a dozen values adds more than it saves.
- **Every change is animated, and halved under Reduce Motion.** A helper that appears and changes in the corner of the
  eye should never jump.
- **The LaunchAgent script maps each option to one launchd key and adds nothing unasked.** What is in the plist is
  what the caller wrote. It writes the plist readable by others (644), as launchd expects, and if a new plist will not
  load it puts the old one back and reloads it, so a bad install never leaves a job stopped.
- **Callers pass anything personal.** The kit names no label, path or person: the label, the log path and the program
  come from the helper's installer.

## Not yet measured

How the frosted gauge reads over very busy or very dark backgrounds on displays other than the one it was tuned on.
