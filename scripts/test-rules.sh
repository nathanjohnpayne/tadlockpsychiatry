#!/usr/bin/env bash
# `npm run test:rules` — runs the Storage security-rules tests (tests/rules/)
# against the Firebase Storage emulator, which loads storage.rules from
# firebase.json. Uses a `demo-` project id so nothing can reach a real
# Firebase project.
#
# Requirements: the Firebase CLI on PATH and Java 25+ (the emulators are
# Java, and Firebase CLI 16 dropped older versions). Uses JAVA_HOME or the
# `java` on PATH when it is new enough, otherwise Homebrew's keg-only
# openjdk@25 / openjdk. Extra arguments are forwarded to vitest.
set -euo pipefail

# Firebase CLI 16 refuses to start the emulators on anything older.
JAVA_MIN_MAJOR=25

# True when the given java binary runs and is JAVA_MIN_MAJOR or newer. Running
# it also rules out the macOS /usr/bin/java stub, which exists but fails.
is_supported_java() {
  local banner major
  banner="$("$1" -version 2>&1)" || return 1
  major="$(sed -n 's/.* version "\([0-9][0-9]*\).*/\1/p' <<<"$banner" | head -n 1)"
  [[ -n "$major" && "$major" -ge "$JAVA_MIN_MAJOR" ]]
}

# On macOS and Linux the Firebase CLI runs the first `java` on PATH and ignores
# JAVA_HOME, so a chosen JDK always goes to the front of PATH.
use_java_home() {
  [[ -n "${1:-}" && -x "$1/bin/java" ]] && is_supported_java "$1/bin/java" || return 1
  export JAVA_HOME="$1"
  export PATH="$JAVA_HOME/bin:$PATH"
}

if ! use_java_home "${JAVA_HOME:-}" && ! is_supported_java java; then
  found=""
  if command -v brew >/dev/null 2>&1; then
    for formula in "openjdk@$JAVA_MIN_MAJOR" openjdk; do
      if use_java_home "$(brew --prefix "$formula" 2>/dev/null || true)"; then found=1; break; fi
    done
  fi
  if [[ -z "$found" ]]; then
    echo "ERROR: no Java $JAVA_MIN_MAJOR+ runtime found (needed by the Firebase emulators)." >&2
    echo "Install one (e.g. 'brew install openjdk@$JAVA_MIN_MAJOR') or set JAVA_HOME." >&2
    exit 1
  fi
fi

if ! command -v firebase >/dev/null 2>&1; then
  echo "ERROR: the Firebase CLI ('firebase') is not on PATH. Install firebase-tools." >&2
  exit 1
fi

cmd="npx vitest run --config vitest.rules.config.ts"
# The CLI runs this string with /bin/sh, so quote arguments the POSIX way
# (`printf %q` can emit Bash-only $'...').
escaped_quote="'\\''"
for arg in "$@"; do
  cmd+=" '${arg//\'/$escaped_quote}'"
done

exec firebase emulators:exec --project demo-tadlockpsychiatry --only storage "$cmd"
