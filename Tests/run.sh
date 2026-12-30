#!/usr/bin/env bash
# Builds each Tests/*.c together with every Core/*.c and runs it under the address and undefined-behaviour sanitizers.
# On macOS also run the Foundation tests of native player calls and skip messages.
#   Tests/run.sh             all tests
#   Tests/run.sh test_logic  only Tests/test_logic*.c
# Environment: CC (default: first of gcc, clang that has the sanitizer runtime), DISTRO (WSL distribution, default Debian).
# Works from Git Bash (it re-runs itself in WSL) and from Linux or macOS. Exit status: 0 passed or no tests, 1 failed, 2 setup error.
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*)
    self=$(cygpath -m "$here/run.sh" | sed -E 's|^([A-Za-z]):|/mnt/\L\1|')
    vars=(); [ -n "${CC:-}" ] && vars+=("CC=$CC")
    export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'
    exec wsl.exe -d "${DISTRO:-Debian}" --exec env ${vars[@]+"${vars[@]}"} bash "$self" "$@" ;;
esac
cd "$here/.." || exit 2
shopt -s nullglob
tests=()
patterns=("$@")
if [ $# = 0 ]; then patterns=(""); fi
for p in "${patterns[@]}"; do
    tests+=(Tests/"$p"*.c)
    if [ "$(uname -s)" = Darwin ]; then tests+=(Tests/"$p"*.m); fi
done
if [ ${#tests[@]} = 0 ]; then
    [ $# = 0 ] && { echo "tests: no Tests/*.c"; exit 0; }
    echo "tests: nothing matches $*" >&2; exit 2
fi

out=$(mktemp -d) || exit 2
trap 'rm -rf "$out"' EXIT
san=(-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer)
echo 'int main(void) { return 0; }' > "$out/probe.c"
cc=
for c in ${CC:-gcc clang}; do "$c" "${san[@]}" -o "$out/probe" "$out/probe.c" 2>/dev/null && { cc=$c; break; }; done
[ -n "$cc" ] || { echo "tests: no compiler here can link the sanitizers (tried ${CC:-gcc clang})" >&2; exit 2; }

failed=0; core=(Core/*.c)
limit=(); command -v timeout >/dev/null && limit=(timeout 50) # a Mac has none
compile_test() {
    local flags=(-std=gnu17 -g -O1 -Wall -Wextra -Werror "${san[@]}" -ICore)
    if [[ $1 == Tests/test_skip_messages.m ]]; then
        "$cc" "${flags[@]}" -fobjc-arc -fblocks -framework Foundation -IModules -o "$2" "$1" Modules/SegmentsMessages.m
    elif [[ $1 == Tests/test_native_retry.m ]]; then
        "$cc" "${flags[@]}" -c Core/poyo_recovery.c -o "$out/recovery.o" &&
        "$cc" "${flags[@]}" -fobjc-arc -fblocks -framework Foundation -IModules -o "$2" \
            "$1" Modules/PlayerNativeRetry.m "$out/recovery.o"
    else
        "$cc" "${flags[@]}" -o "$2" "$1" ${core[@]+"${core[@]}"} -lm
    fi
}
for t in "${tests[@]}"; do
    exe=$out/$(basename "${t%.*}")
    if ! compile_test "$t" "$exe"; then
        echo "$t: BUILD FAILED"; failed=$((failed + 1))
    elif UBSAN_OPTIONS=print_stacktrace=1 ${limit[@]+"${limit[@]}"} "$exe"; then echo "$t: ok"
    else echo "$t: FAILED (exit $?)"; failed=$((failed + 1)); fi
done
echo "tests: $((${#tests[@]} - failed)) of ${#tests[@]} passed"
[ $failed = 0 ]
