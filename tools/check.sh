#!/usr/bin/env bash
# Compile check without an Apple SDK: Logos, then clang for arm64-apple-ios15.0 against tools/stubs.
#   tools/check.sh                 Core, every module, then cross-file symbol checks
#   tools/check.sh Player Shell    only Modules/Player*, Modules/Shell* (plus Core)
# Environment: YOUTUBE_HEADER, PS_HEADER (header folders; default tools/deps/YouTubeHeader and PSHeader), LOGOS (logos.pl),
#   CLANG, JOBS (at most 8), NOTES=1 (keep clang notes), STRICT=1 (also undeclared selectors and nullability, not fatal),
#   DISTRO (WSL distribution, default Debian).
# Works from Git Bash (it re-runs itself in WSL) and from Linux. Exit status: 0 clean, 1 problems, 2 setup error.
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*)
    wsl_path() { cygpath -m "$1" | sed -E 's|^([A-Za-z]):|/mnt/\L\1|'; }
    vars=()
    for v in LOGOS CLANG JOBS NOTES STRICT; do [ -n "${!v:-}" ] && vars+=("$v=${!v}"); done
    for v in YOUTUBE_HEADER PS_HEADER; do [ -n "${!v:-}" ] && vars+=("$v=$(wsl_path "${!v}")"); done
    self=$(wsl_path "$here/check.sh")
    export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'
    exec wsl.exe -d "${DISTRO:-Debian}" --exec env ${vars[@]+"${vars[@]}"} bash "$self" "$@" ;;
esac

root=$(dirname "$here"); cd "$root" || exit 2
clang=${CLANG:-clang}; logos=${LOGOS:-/root/logos/bin/logos.pl}; jobs=${JOBS:-8}
[ "$jobs" -ge 1 ] 2>/dev/null && [ "$jobs" -le 8 ] || jobs=8
yt=${YOUTUBE_HEADER:-$here/deps/YouTubeHeader}; ps=${PS_HEADER:-$here/deps/PSHeader}
die() { echo "check: $*" >&2; exit 2; }
command -v "$clang" >/dev/null || die "clang not found (set CLANG)"
[ -f "$logos" ] || die "logos.pl not found at $logos (set LOGOS)"
[ -d "$yt" ] || die "YouTubeHeader not found at $yt (set YOUTUBE_HEADER)"
[ -d "$ps" ] || die "PSHeader not found at $ps (set PS_HEADER)"

# Headers are read from a local copy keyed by content listing: /mnt/c is slow. Concurrent runs are safe because of the rename.
key=$(find "$here/check.sh" "$here/stubs" "$yt/" "$ps/" -type f -printf '%p %s %T@\n' | sort | cksum | cut -d' ' -f1)
cache=${TMPDIR:-/tmp}/poyotube-check-$(id -u); inc=$cache/$key
if [ ! -d "$inc" ]; then
    mkdir -p "$cache" && tmp=$(mktemp -d "$cache/new.XXXXXX") || die "cannot write $cache"
    cp -r "$here/stubs" "$tmp/stubs" && mkdir "$tmp/deps" && cp -r "$yt/." "$tmp/deps/YouTubeHeader" && cp -r "$ps/." "$tmp/deps/PSHeader" || die "cannot copy headers"
    cat "$tmp"/deps/YouTubeHeader/*.h | grep -oE '^@interface +[A-Za-z_0-9]+' | awk '{print $2}' | sort -u > "$tmp/app-classes"
    find "$tmp/stubs" -type f -exec cat {} + | grep -oE '[A-Za-z_][A-Za-z_0-9]*' | sort -u > "$tmp/stub-words"
    # "class framework" and "word framework", for the missing-framework warning; Foundation and UIKit are always linked.
    for d in "$tmp"/stubs/[A-Z]*/; do
        d=$(basename "$d"); case $d in Foundation|CoreFoundation|UIKit|CommonCrypto) continue ;; esac
        cat "$tmp/stubs/$d"/*.h | grep -oE '(@interface +)?[A-Za-z_][A-Za-z_0-9]*' | awk -v d="$d" '/^@/ { print "C", $2, d; next } { print "S", $1, d }'
    done | sort -u > "$tmp/frameworks"
    mv -T "$tmp" "$inc" 2>/dev/null || rm -rf "$tmp"
    find "$cache" -mindepth 1 -maxdepth 1 -type d -mmin +1440 ! -path "$inc" -exec rm -rf {} + 2>/dev/null
fi
out=$(mktemp -d "$cache/run.XXXXXX") || die "cannot write $cache"
trap 'rm -rf "$out"' EXIT

# Same project flags as the real build, plus Theos' own -Wall -Werror.
read -r -a cflags < <(sed -n 's/^PoyoTube_CFLAGS *[:+]*= *//p' Makefile | tr -d '\r')
flags=(-target arm64-apple-ios15.0 -nostdlibinc -isystem "$inc/stubs" -isystem "$inc/deps" -IModules -Wall -Werror
       -fblocks -ferror-limit=40 -fno-caret-diagnostics -fno-color-diagnostics "${cflags[@]}")
[ -n "${STRICT:-}" ] && flags+=(-Wundeclared-selector -Wnullable-to-nonnull-conversion -Wno-error=undeclared-selector -Wno-error=nullable-to-nonnull-conversion)

compile() { # source, basename for outputs
    local f=$1 o=$out/$2 src=$1 lang=objective-c rc=0
    case $f in
        *.x) src=$o.m; perl "$logos" -c generator=internal -c warnings=error "$f" > "$src" 2> "$o.log" || rc=1 ;;
        *.c) lang=c ;;
    esac
    # Assembly output rather than -fsyntax-only: it runs the whole front end and gives us the symbols.
    if [ $rc = 0 ]; then
        if [ $lang = c ]; then "$clang" "${flags[@]/#-fobjc-arc/-std=gnu17}" -x c -S -o "$o.s" "$src" 2>> "$o.log" || rc=1
        else "$clang" "${flags[@]}" -x objective-c -S -o "$o.s" "$src" 2>> "$o.log" || rc=1; fi
    fi
    [ $rc = 0 ] || : > "$o.failed"
}

files=(); shopt -s nullglob
for f in Core/*.m Core/*.c; do files+=("$f"); done
if [ $# = 0 ]; then for f in Modules/*.x Modules/*.m; do files+=("$f"); done
else for p in "$@"; do
    n=${#files[@]}; for f in Modules/"$p"*.x Modules/"$p"*.m; do files+=("$f"); done
    [ $n -lt ${#files[@]} ] || die "no Modules/$p*.x or .m"
done; fi

n=0
for f in "${files[@]}"; do
    [ $n -lt "$jobs" ] || { wait -n; n=$((n - 1)); }
    compile "$f" "${f//\//_}" & n=$((n + 1))
done
wait

keep='(error|warning):'; [ -n "${NOTES:-}" ] && keep='(error|warning|note):'
bad=0
for f in "${files[@]}"; do
    o=$out/${f//\//_}
    [ -s "$o.log" ] && sed "s|$inc/||g; s|$out/||g" "$o.log" | grep -E "$keep"
    if [ -e "$o.failed" ]; then
        bad=$((bad + 1)); grep -qE "$keep" "$o.log" || { echo "$f: error: failed without a diagnostic:"; cat "$o.log"; }
    fi
done

# Symbols: "D name file" defined and external, "U name file" referenced and not defined in that file.
: > "$out/symbols"
for f in "${files[@]}"; do
    s=$out/${f//\//_}.s; [ -f "$s" ] || continue
    sed -E 's/;.*$//; s/"[^"]*"//g' "$s" | awk -v f="$f" '
        /^[ \t]*\.globl/ { g[$2] = 1; next }
        /^[ \t]*\.(weak_definition|weak_def_can_be_hidden)/ { w[$2] = 1; next }
        /^_[A-Za-z0-9_$.]+:/ { n = $1; sub(/:.*/, "", n); d[n] = 1; next }
        /^[ \t]*\.(comm|zerofill|tbss)/ { t = $0; gsub(/[ \t,]+/, " ", t); m = split(t, a, " "); for (i = 1; i <= m; i++) if (a[i] ~ /^_/ && a[i] !~ /^__(DATA|bss|common)/) d[a[i]] = 1 }
        { t = $0; while (match(t, /(^|[^A-Za-z0-9_$.])_[A-Za-z0-9_$.]+/)) { x = substr(t, RSTART, RLENGTH); sub(/^[^_]/, "", x); u[x] = 1; t = substr(t, RSTART + RLENGTH) } }
        END { for (x in g) if ((x in d) && !(x in w)) print "D", x, f; for (x in u) if (!(x in d)) print "U", x, f }' >> "$out/symbols"
done
awk '$1 == "D" { if ($2 in at) { print at[$2] ": error: symbol " substr($2, 2) " is also defined in " $3 } else at[$2] = $3 }' "$out/symbols" > "$out/link"
# Naming an app class directly makes the linker look for it; it must be reached through %c() or NSClassFromString.
awk -v full=$(( $# == 0 && bad == 0 )) -v C='_OBJC_CLASS_$_' '
    FILENAME == ARGV[1] { app[$1] = 1; next }
    FILENAME == ARGV[2] { known[$1] = 1; next }
    $1 == "D" { def[$2] = 1; next }
    { i = ++n; s[i] = $2; f[i] = $3 }
    END { for (i = 1; i <= n; i++) {
        if (s[i] in def) continue
        if (index(s[i], C) == 1) { c = substr(s[i], length(C) + 1)
            if (c in known) continue
            if ((c in app) || full) print f[i] ": error: links directly to class " c ", which this project does not define; use %c(" c ") or NSClassFromString"
        } else if (full && s[i] !~ /^_(_|objc_|OBJC_)/ && !(substr(s[i], 2) in known)) print f[i] ": error: undefined symbol " substr(s[i], 2)
    } }' "$inc/app-classes" "$inc/stub-words" "$out/symbols" | sort -u >> "$out/link"
cat "$out/link"
links=$(wc -l < "$out/link")
# Not fatal: with -fmodules the compiler links imported frameworks by itself, without it these fail to link.
frameworks=$(sed -n 's/^PoyoTube_FRAMEWORKS *[:+]*= *//p' Makefile | tr -d '\r' | tr '\n' ' ')
awk -v have="$frameworks" -v C='_OBJC_CLASS_$_' '
    BEGIN { n = split(have, a, " "); for (i = 1; i <= n; i++) ok[a[i]] = 1 }
    FNR == NR { k = $1 " " $2; if (!(k in fw) || ($3 in ok)) fw[k] = $3; next }
    $1 == "U" { s = index($2, C) == 1 ? "C " substr($2, length(C) + 1) : "S " substr($2, 2)
        if ((s in fw) && !(fw[s] in ok) && !((fw[s], $3) in seen)) { seen[fw[s], $3] = 1; print $3 ": warning: uses " substr(s, 3) " but " fw[s] " is not in PoyoTube_FRAMEWORKS" } }' "$inc/frameworks" "$out/symbols"

if [ $bad = 0 ] && [ "$links" = 0 ]; then echo "check: ${#files[@]} files OK"; exit 0; fi
echo "check: $bad of ${#files[@]} files failed, $links link problems"
[ $# = 0 ] && [ $bad -gt 0 ] && echo "check: undefined symbols are only checked once every file compiles"
exit 1
