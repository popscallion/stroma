#!/usr/bin/env bash
# launchd-agent.sh: write, load, unload and inspect one per-user LaunchAgent, with macOS's own tools only (plutil,
# launchctl). Part of stroma (../README.md); it knows nothing about any one repo, so a tool carved out of it can carry
# this file as it is.
#
#   launchd-agent.sh plist     LABEL [options] -- PROGRAM [ARG...]   print the plist (XML) and change nothing
#   launchd-agent.sh install   LABEL [options] -- PROGRAM [ARG...]   write ~/Library/LaunchAgents/LABEL.plist, then
#                                                                    replace the loaded job with it; if the new one will
#                                                                    not load, the old plist is put back and reloaded
#   launchd-agent.sh uninstall LABEL                                 stop LABEL and remove its plist
#   launchd-agent.sh status    LABEL                                 "running (pid N)", "loaded, last exit N", or
#                                                                    "not loaded"
#
# Options (each maps to one launchd key, may be given once, and nothing is added that is not asked for):
#   --every SECONDS    StartInterval          --at HH:MM        StartCalendarInterval (daily)
#   --at-load          RunAtLoad              --keep-alive      KeepAlive (and RunAtLoad)
#   --throttle SECONDS ThrottleInterval       --aqua            LimitLoadToSessionType Aqua (the graphical login only)
#   --background       ProcessType Background --low-io          LowPriorityIO
#   --nice 0-20        Nice                   --env NAME=VALUE  EnvironmentVariables (repeatable, one per NAME)
#   --log /ABS/FILE    StandardOutPath and StandardErrorPath; moved to FILE.1 at install when over 1 MB (only then:
#                      a helper that writes a lot between installs rotates its own log)
# Exit: 0 done; 1 launchd or the plist refused; 2 bad arguments (nothing changed).
set -u
die() { echo "✗ $1" >&2; exit "${2:-2}"; }
[ $# -ge 2 ] || die "usage: launchd-agent.sh plist|install|uninstall|status LABEL [options] -- PROGRAM [ARG...]"
verb=$1 label=$2; shift 2
[[ "$label" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "a label starts with a letter or digit and holds letters, digits, dots, dashes and underscores: '$label'"
dir="$HOME/Library/LaunchAgents" plist="$HOME/Library/LaunchAgents/$label.plist" domain="gui/$(id -u)" svc="gui/$(id -u)/$label"

case "$verb" in
uninstall|status) [ $# -eq 0 ] || die "$verb takes only a label";;
plist|install) ;;
*) die "unknown verb: $verb";;
esac
if [ "$verb" = uninstall ]; then
    if launchctl print "$svc" >/dev/null 2>&1; then
        launchctl bootout "$svc" 2>/dev/null || die "launchctl could not stop $label" 1
    fi
    rm -f "$plist"; echo "✓ $label removed"; exit 0
fi
if [ "$verb" = status ]; then
    out=$(launchctl print "$svc" 2>/dev/null) || { echo "not loaded"; exit 0; }
    pid=$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*pid = \([0-9][0-9]*\)$/\1/p' | head -1)
    code=$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*last exit code = \(.*\)$/\1/p' | head -1)
    if [ -n "$pid" ]; then echo "running (pid $pid)"; else echo "loaded, last exit ${code:-unknown}"; fi
    exit 0
fi

tmp=$(mktemp -t launchd-agent) || die "no temporary file" 1
old=$(mktemp -t launchd-agent-old) || die "no temporary file" 1
trap 'rm -f "$tmp" "$old"' EXIT
p() { plutil "$@" "$tmp" >/dev/null 2>&1 || die "plutil refused: $*" 1; }
plutil -create xml1 "$tmp" >/dev/null || die "plutil could not create a plist" 1
p -insert Label -string "$label"
seen=" " log=""
once() { case "$seen" in *" $1 "*) die "$1 given twice";; esac; seen="$seen$1 "; }
val() { [ $# -ge 2 ] && [ -n "$2" ] && [[ "$2" != --* ]] || die "$1 needs a value"; }
num() { [[ "$2" =~ ^[0-9]{1,9}$ ]] && [ "$2" -ge "$3" ] && [ "$2" -le "$4" ] || die "$1 takes a whole number from $3 to $4: '$2'"; }
while [ $# -gt 0 ]; do
    case "$1" in
    --) shift; break;;
    --every) once "$1"; val "$@"; num "$1" "$2" 1 31536000; p -insert StartInterval -integer "$2"; shift;;
    --at) once "$1"; val "$@"
          [[ "$2" =~ ^([0-9]{1,2}):([0-9]{2})$ ]] || die "--at takes HH:MM: '$2'"
          h=$((10#${BASH_REMATCH[1]})) m=$((10#${BASH_REMATCH[2]}))
          [ "$h" -le 23 ] && [ "$m" -le 59 ] || die "--at takes a time of day: '$2'"
          p -insert StartCalendarInterval -dictionary
          p -insert StartCalendarInterval.Hour -integer "$h"; p -insert StartCalendarInterval.Minute -integer "$m"; shift;;
    --at-load) once "$1"; p -replace RunAtLoad -bool true;;
    --keep-alive) once "$1"; p -replace RunAtLoad -bool true; p -insert KeepAlive -bool true;;
    --throttle) once "$1"; val "$@"; num "$1" "$2" 1 86400; p -insert ThrottleInterval -integer "$2"; shift;;
    --aqua) once "$1"; p -insert LimitLoadToSessionType -string Aqua;;
    --background) once "$1"; p -insert ProcessType -string Background;;
    --low-io) once "$1"; p -insert LowPriorityIO -bool true;;
    --nice) once "$1"; val "$@"; num "$1" "$2" 0 20; p -insert Nice -integer "$2"; shift;;
    --env) [ $# -ge 2 ] && [[ "$2" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] || die "--env takes NAME=VALUE"
           n=${BASH_REMATCH[1]} v=${BASH_REMATCH[2]}; once "--env $n"
           [[ "$seen" == *" --env-made "* ]] || { p -insert EnvironmentVariables -dictionary; seen="$seen--env-made "; }
           p -insert "EnvironmentVariables.$n" -string "$v"; shift;;
    --log) once "$1"; val "$@"; [[ "$2" == /* ]] || die "--log takes an absolute path: '$2'"; log=$2
           p -insert StandardOutPath -string "$log"; p -insert StandardErrorPath -string "$log"; shift;;
    *) die "unknown option: $1";;
    esac
    shift
done
[ $# -ge 1 ] && [ -n "$1" ] || die "no program after --"
p -insert ProgramArguments -array
for a in "$@"; do p -insert ProgramArguments -string "$a" -append; done
plutil -lint "$tmp" >/dev/null || die "the plist does not parse" 1
if [ "$verb" = plist ]; then cat "$tmp"; exit 0; fi

# install: keep the old plist so a refused load can be undone
mkdir -p "$dir" || die "cannot make $dir" 1
had_old=""; [ -e "$plist" ] && cp "$plist" "$old" && had_old=1
if [ -n "$log" ]; then
    mkdir -p "$(dirname "$log")"
    [ -f "$log" ] && [ "$(stat -f %z "$log")" -gt 1048576 ] && mv "$log" "$log.1"
fi
load() {   # bootout (waiting for it to finish), enable, bootstrap; a just-stopped job can refuse for a moment (error 5)
    if launchctl print "$svc" >/dev/null 2>&1; then
        launchctl bootout "$svc" 2>/dev/null
        for _ in 1 2 3 4 5 6 7 8 9 10; do launchctl print "$svc" >/dev/null 2>&1 || break; sleep 0.5; done
    fi
    launchctl enable "$svc" 2>/dev/null
    for _ in 1 2 3 4 5; do launchctl bootstrap "$domain" "$plist" 2>/dev/null && return 0; sleep 1; done
    return 1
}
rm -f "$plist"   # a symlink left by an older installer must not be written through
cp "$tmp" "$plist" && chmod 644 "$plist" || die "cannot write $plist" 1
if load; then echo "✓ $label installed ($plist)"; exit 0; fi
if [ -n "$had_old" ]; then
    cp "$old" "$plist"
    load && die "launchctl would not load the new $label; the old one is back and running" 1
    die "launchctl would not load the new $label, nor the old one put back: it is stopped ($plist)" 1
fi
rm -f "$plist"
die "launchctl would not load $label" 1
