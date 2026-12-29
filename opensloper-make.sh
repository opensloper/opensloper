#!/usr/bin/env bash
# Build, test, check, format, package and document OpenSloper.
#
#   ./opensloper-make.sh COMMAND [OPTIONS]
#
# Run ./opensloper-make.sh help for the commands. Toolchain overrides
# (LAZBUILD, LAZARUS_PCP, LCL_WIDGETSET, JCF_SOURCE, PASDOC, TEST_JOBS,
# BUILD_JOBS, FORMAT_JOBS) can go in build.local.sh; see
# build.local.sh.example. File arguments are relative to the repository root,
# where every command runs.
set -euo pipefail
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$SELF")"

if [ -f build.local.sh ]; then
  . ./build.local.sh
fi
LAZBUILD="${LAZBUILD:-lazbuild}"

# lazbuild, with the configuration folder LAZARUS_PCP when it is set. A
# function, not an option list: macOS's bash 3.2 treats an empty list as unset
# under set -u
run_lazbuild() {
  if [ -n "${LAZARUS_PCP:-}" ]; then
    "$LAZBUILD" --pcp="$LAZARUS_PCP" "$@"
  else
    "$LAZBUILD" "$@"
  fi
}

usage() {
  cat <<'EOF'
Usage: ./opensloper-make.sh COMMAND [OPTIONS]

Commands:
  test [--rebuild] [--jobs=N] [RUNNER OPTIONS]
                         build and run the tests, with the heaptrc leak check
                         (run before every commit); the build is skipped
                         while nothing it is made from has changed, unless
                         --rebuild; the suites run in parallel, a process
                         each, N at a time (TEST_JOBS, else the number of
                         processors), or in one process with --jobs=1 or
                         any runner option; LEAK_CHECK=warn reports leaks
                         without failing (the macOS CI only)
  build [APP...] [--jobs=N] [LAZBUILD OPTIONS]
                         build the GUI apps and the CLI into release/, or
                         only the APPs named: cli, design, publish,
                         measurements, drape, or tests (the test program,
                         not run); e.g. build cli design,
                         build --build-mode=Release; the apps build in
                         parallel, N at a time (BUILD_JOBS, else the number
                         of processors), or one after another with --jobs=1
  web [--strip-names] [FPC OPTIONS]
                         build the web engine for wasm32-wasip1 into
                         web/engine/out with the FPC trunk cross-compiler
                         (see web/engine/README.md), then, when npm is set
                         up, check, test and bundle the TypeScript: the design
                         app into web/out/design; --strip-names takes the
                         function names out of the .wasm files
  check [FILE...]        check the coding standards the formatter cannot
                         (errors fail, warnings advise; run before every commit);
                         with no files, also tsc, Oxlint and Prettier on the
                         TypeScript in web
  format [--check] [--jobs=N] [FILE...]
                         format the sources with jcfsettings.cfg, N files at
                         a time (FORMAT_JOBS, else the number of processors),
                         and with no files the TypeScript with Prettier;
                         --check lists the files that need it and changes
                         nothing
  coverage [--rebuild] [--jobs=N] [RUNNER OPTIONS]
                         line coverage of the tests into release/coverage:
                         the Pascal tests run under kcov (pascal/index.html),
                         a process per suite, N at a time (TEST_JOBS, else
                         the number of processors), their reports merged,
                         or in one process with --jobs=1 or any runner
                         option, so --suite=TTestFacing covers one suite;
                         the web unit tests with Node's coverage
                         (web/lcov.info); reports only, leaks and thresholds
                         are not checked
  pr-check               format, check, test and build, as before a pull
                         request; stops at the first that fails, and lists
                         the files format changed, to commit
  docs [--serve] [--offline] [--dev] [--reinstall] [--pictures]
                         regenerate docs/reference/ and build the site into
                         release/site_docs, named with APP_VERSION; --serve
                         previews it, --offline also builds the copy the
                         downloads ship into release/site_offline, --dev
                         builds it instead as the development docs (named
                         with the commit, for /dev/) into release/site_dev,
                         --reinstall makes the Python venv again,
                         --pictures also makes the pictures the tours name
                         from the web app (build it first with web)
  devdocs                build the developer documentation of the code with
                         PasDoc into release/dev_docs (PASDOC names pasdoc
                         when it is not on PATH); Pages publishes it under /dev/pasdoc/
  package                pack the built apps for this platform into release/dist:
                         the archive and the installer (.deb, .dmg or setup.exe)
  release [VERSION]      print a release's notes: its CHANGELOG.md section, else
                         its commits since the last release; between releases
                         (VERSION+dev) the Unreleased section
  version                print the current version
  bump major|minor|patch|VERSION|dev
                         choose the release's version from the last release:
                         sets APP_VERSION and names CHANGELOG.md's Unreleased
                         section with it; dev, after the release, sets
                         VERSION+dev and starts an empty Unreleased section;
                         commits nothing (the release workflow tags the release)
  help                   show this help
EOF
}

# APP_VERSION in Sloper.Core.Version
app_version() {
  local version
  version=$(sed -n "s/^ *APP_VERSION = '\(.*\)';.*/\1/p" src/core/sloper.core.version.pas)
  if [ -z "$version" ]; then
    echo "APP_VERSION not found in src/core/sloper.core.version.pas" >&2
    exit 1
  fi
  echo "$version"
}

cmd_version() {
  app_version;
}

# bump: choose a release's version, or go back to development after it.
# major, minor, patch or VERSION sets APP_VERSION from the last release's
# (0.10.0+dev -> 0.10.1 with patch) and names CHANGELOG.md's Unreleased
# section with it and today's date. dev, once the release is out, sets
# APP_VERSION to the release with +dev (0.10.1+dev) and starts an empty
# Unreleased section. Leaves the commit to you.
cmd_bump() {
  local current released next major minor patch
  if [ $# -ne 1 ]; then
    echo "Usage: ./opensloper-make.sh bump major|minor|patch|VERSION|dev" >&2
    exit 2
  fi
  if ! git diff-index --quiet HEAD --; then
    echo "There are uncommitted changes: commit or stash them before bumping the version" >&2
    exit 1
  fi
  current=$(app_version)
  if ! [[ $current =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)(\+dev)?$ ]]; then
    echo "APP_VERSION $current is not MAJOR.MINOR.PATCH or MAJOR.MINOR.PATCH+dev" >&2
    exit 1
  fi
  major=${BASH_REMATCH[1]}
  minor=${BASH_REMATCH[2]}
  patch=${BASH_REMATCH[3]}
  released="$major.$minor.$patch"

  if [ "$1" = dev ]; then
    if [ "$current" != "$released" ]; then
      echo "The version is already a development version: $current" >&2
      exit 1
    fi
    next="$released+dev"
  else
    case "$1" in
      major) next="$((major + 1)).0.0" ;;
      minor) next="$major.$((minor + 1)).0" ;;
      patch) next="$major.$minor.$((patch + 1))" ;;
      *)
        if ! [[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
          echo "Not major, minor, patch, dev or a MAJOR.MINOR.PATCH version: $1" >&2
          exit 2
        fi
        next="$1"
        ;;
    esac
    if [ "$next" = "$released" ]; then
      echo "$released is released already" >&2
      exit 1
    fi
    if awk -v version="$next" '/^## / && $2 == version { found = 1 } END { exit !found }' CHANGELOG.md; then
      echo "CHANGELOG.md already has a section for $next" >&2
      exit 1
    fi
  fi

  sed -i.bak "s/^\( *APP_VERSION = '\)$current\(';.*\)/\1$next\2/" src/core/sloper.core.version.pas
  rm -f src/core/sloper.core.version.pas.bak
  if [ "$1" = dev ]; then
    # An empty Unreleased section before the first version heading
    awk '
      /^## Unreleased *$/ { found = 1 }
      !found && !done && /^## / { print "## Unreleased\n"; done = 1 }
      { print }
    ' CHANGELOG.md > CHANGELOG.md.new
  else
    # Unreleased becomes the version's section, or one is started before the
    # first version heading when there is none
    awk -v heading="## $next — $(date +%Y-%m-%d)" '
      !done && /^## Unreleased *$/ { print heading; done = 1; next }
      !done && /^## / { print heading "\n"; done = 1 }
      { print }
    ' CHANGELOG.md > CHANGELOG.md.new
  fi
  mv CHANGELOG.md.new CHANGELOG.md

  if [ "$(app_version)" != "$next" ]; then
    echo "APP_VERSION was not changed" >&2
    exit 1
  fi
  echo "Version $current -> $next: src/core/sloper.core.version.pas and CHANGELOG.md changed, not committed"
}

# The test program, and the stamp of its last build: test and coverage skip
# the build while the stamp still matches, so a run after no change starts at
# once (issue #410). The stamp holds the fingerprint of what the program was
# built from and a hash of the program, so one built another way is rebuilt.
TEST_PROGRAM=tests/opensloper_tests
TEST_STAMP=tests/lib/opensloper_tests.stamp

# SHA-1 of the files named, or of standard input: sha1sum, or macOS's shasum
if command -v sha1sum > /dev/null; then
  SHA1=(sha1sum)
else
  SHA1=(shasum -a 1)
fi

# What the test program is built from: the build line, the toolchain and every
# source under src and tests, the submodules' too
test_fingerprint() {
  {
    echo "lazbuild -q -B tests/opensloper_tests.lpi LAZBUILD=$LAZBUILD LAZARUS_PCP=${LAZARUS_PCP:-}"
    "$LAZBUILD" --version 2> /dev/null | head -1 || true
    fpc -iV 2> /dev/null || true
    find src tests -type f \( -name '*.pas' -o -name '*.pp' -o -name '*.inc' -o -name '*.lpr' -o -name '*.lpi' \
      -o -name '*.lpk' \) -not -path '*/lib/*' -not -path '*/backup/*' -print0 | sort -z | xargs -0 "${SHA1[@]}"
  } | "${SHA1[@]}" | cut -c1-40
}

# A hash of the test program, or nothing when it is not built
test_program_hash() {
  local program=$TEST_PROGRAM
  [ -f "$program.exe" ] && program=$program.exe
  [ -f "$program" ] && "${SHA1[@]}" < "$program" | cut -c1-40
}

# Builds the test program with -B, unless the stamp shows nothing has changed
# since the last build (REBUILD=1 forces it). -B: lazbuild compares file times
# to the second, so an edit made in the same second as the last build could
# otherwise be skipped.
build_test_program() {
  local fingerprint stamp
  fingerprint=$(test_fingerprint)
  if [ "${REBUILD:-0}" != 1 ] && [ -f "$TEST_STAMP" ]; then
    stamp="$fingerprint $(test_program_hash || true)"
    if [ "$(cat "$TEST_STAMP")" = "$stamp" ]; then
      echo "The test program is up to date: not rebuilt (--rebuild to force)"
      return
    fi
  fi
  rm -f "$TEST_STAMP"
  run_lazbuild -q -B tests/opensloper_tests.lpi
  mkdir -p "$(dirname "$TEST_STAMP")"
  echo "$fingerprint $(test_program_hash)" > "$TEST_STAMP"
}

# The Pascal sources the formatter and the standards check look at:
# src/packages/ and the Lazarus-generated package unit osclipper2.pas are left alone
source_files() {
  git ls-files --cached --others --exclude-standard '*.pas' '*.lpr' '*.pp' |
    grep -v '^src/packages/' | grep -v '^src/core/clipper2/osclipper2.pas$'
}

# test: build and run the test suite
cmd_test() {
  # --rebuild and --jobs are the script's; the other options are the test
  # runner's, and with any of them the tests run in one process
  local arg REBUILD=0 jobs=
  for arg in "$@"; do
    shift
    case "$arg" in
      --rebuild) REBUILD=1 ;;
      --jobs=*) jobs=${arg#--jobs=} ;;
      *) set -- "$@" "$arg" ;;
    esac
  done
  # TEST_JOBS (build.local.sh) sets the default: 1 on a machine whose cores
  # slow each other down, as a low-power one can
  [ -z "$jobs" ] && jobs=${TEST_JOBS:-$(cpu_count)}
  if ! [[ "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    echo "--jobs and TEST_JOBS need a number of processes, such as 4" >&2
    exit 1
  fi
  git submodule update --init --recursive
  build_test_program

  if [ $# -gt 0 ] || [ "$jobs" -eq 1 ]; then
    test_in_one_process "$@"
  else
    test_in_parallel "$jobs"
  fi
}

# The number of processors, for the test processes run at once
cpu_count() {
  nproc 2> /dev/null || sysctl -n hw.ncpu 2> /dev/null || echo 2
}

# The whole suite, or what the runner options choose, in one test process
test_in_one_process() {
  HEAPLOG="$(mktemp)"
  RESULTS="$(mktemp)"
  trap 'rm -f "$HEAPLOG" "$RESULTS"' EXIT
  rm -f "$HEAPLOG"
  local status
  set +e
  HEAPTRC="log=$HEAPLOG" ./tests/opensloper_tests --all --format=plain "$@" 2>&1 | tee "$RESULTS"
  status=${PIPESTATUS[0]}
  set -e

  if [ "$status" -ne 0 ]; then
    echo "Tests failed (exit $status)" >&2
    exit "$status"
  fi
  # The runner can stop early (an exception outside a test) and still exit 0,
  # so require its summary too
  if ! grep -q '^Number of errors: *0$' "$RESULTS" || ! grep -q '^Number of failures: *0$' "$RESULTS"; then
    echo "Tests did not finish or did not pass" >&2
    exit 1
  fi
  if ! grep -q '^0 unfreed memory blocks' "$HEAPLOG" 2> /dev/null; then
    if leaks_allowed "$(grep -m1 'unfreed memory blocks' "$HEAPLOG" 2> /dev/null || true)"; then
      return 0
    fi
    cat "$HEAPLOG" >&2 2> /dev/null || echo "No heaptrc report was written" >&2
    echo "heaptrc reported memory leaks" >&2
    exit 1
  fi
  echo "All tests passed, no leaks."
}

# LEAK_CHECK=warn: FPC 3.2.4rc1 on Apple silicon leaves some dynamic-array
# temporaries unfreed (in BGRABitmap and the nesting), which FPC 3.2.2 frees,
# so the macOS CI reports leaks without failing (issue #406). True, after the
# warning, when leaks are allowed; LEAKS is heaptrc's count.
leaks_allowed() {
  local leaks=$1
  [ "${LEAK_CHECK:-fail}" = warn ] && [ -n "$leaks" ] || return 1
  echo "Warning: heaptrc reported memory leaks ($leaks); LEAK_CHECK=warn, so the tests pass" >&2
  if [ -n "${GITHUB_ACTIONS:-}" ]; then
    echo "::warning::heaptrc reported memory leaks: $leaks"
  fi
  echo "All tests passed, with leaks."
}

# The test suites, as the tests register them, slowest first by the times of
# the last parallel run (TEST_TIMES), then in name order
TEST_TIMES=tests/lib/suite-times.txt
test_suites() {
  grep -ho 'RegisterTest(T[A-Za-z0-9]*)' tests/*.pas | sed 's/RegisterTest(\(.*\))/\1/' | sort -u |
    awk -v times="$TEST_TIMES" 'BEGIN { while ((getline line < times) > 0) { split(line, f, " "); t[f[1]] = f[2] } }
      { print (($1 in t) ? t[$1] : 0), $1 }' | sort -k1,1nr -k2,2 | cut -d' ' -f2
}

# One suite in its own test process, for test_in_parallel: its output, its
# heaptrc log, and its exit status and time in seconds, in the folder given
run_test_suite() {
  local suite=$1 folder=$2 start status=0
  start=$(date +%s)
  HEAPTRC="log=$folder/$suite.heap" ./tests/opensloper_tests --suite="$suite" --format=plain > "$folder/$suite.out" 2>&1 ||
    status=$?
  echo "$status $(($(date +%s) - start))" > "$folder/$suite.status"
}

# Every suite in its own test process, JOBS at a time (issue #414). Their
# output is printed in turn, then the totals, in the runner's own words
test_in_parallel() {
  local jobs=$1 folder suite status seconds line
  local run=0 errors=0 failures=0 started
  local unfinished="" leaked="" leak_total=0
  folder=$(mktemp -d)
  # Expanded now: the variable is gone by the time the script exits
  trap "rm -rf '$folder'" EXIT
  started=$(date +%s)
  test_suites > "$folder/suites"
  echo "Running $(wc -l < "$folder/suites" | tr -d ' ') suites, $jobs at a time"
  export -f run_test_suite
  xargs -P "$jobs" -I{} bash -c 'run_test_suite "$1" "$2"' _ {} "$folder" < "$folder/suites"

  : > "$folder/times"
  while IFS= read -r suite; do
    grep -v '^Number of \|^$' "$folder/$suite.out" || true
    read -r status seconds < "$folder/$suite.status"
    echo "$suite $seconds" >> "$folder/times"
    line=$(grep -m1 '^Number of run tests:' "$folder/$suite.out" || true)
    if [ -z "$line" ] || [ "$status" -ne 0 ]; then
      unfinished="$unfinished $suite"
      continue
    fi
    run=$((run + ${line##*: }))
    line=$(grep -m1 '^Number of errors:' "$folder/$suite.out")
    errors=$((errors + ${line##* }))
    line=$(grep -m1 '^Number of failures:' "$folder/$suite.out")
    failures=$((failures + ${line##* }))
    if ! grep -q '^0 unfreed memory blocks' "$folder/$suite.heap" 2> /dev/null; then
      leaked="$leaked $suite"
      line=$(grep -m1 'unfreed memory blocks' "$folder/$suite.heap" 2> /dev/null || echo 0)
      leak_total=$((leak_total + ${line%% *}))
    fi
  done < "$folder/suites"
  mkdir -p "$(dirname "$TEST_TIMES")"
  cp "$folder/times" "$TEST_TIMES"

  echo "Number of run tests: $run"
  echo "Number of errors:    $errors"
  echo "Number of failures:  $failures"
  echo "Time: $(($(date +%s) - started)) s, $jobs processes"
  if [ -n "$unfinished" ]; then
    echo "Tests failed or did not finish in:$unfinished" >&2
    exit 1
  fi
  if [ "$errors" -ne 0 ] || [ "$failures" -ne 0 ]; then
    echo "Tests did not pass" >&2
    exit 1
  fi
  if [ -n "$leaked" ]; then
    if leaks_allowed "$leak_total unfreed memory blocks in$leaked"; then
      return 0
    fi
    for suite in $leaked; do
      echo "heaptrc report of $suite:" >&2
      cat "$folder/$suite.heap" >&2 2> /dev/null || echo "No heaptrc report was written" >&2
    done
    echo "heaptrc reported memory leaks in:$leaked" >&2
    exit 1
  fi
  echo "All tests passed, no leaks."
}

# coverage: which source lines the tests run (issue #391). FPC has no
# coverage of its own, so kcov runs the test program and counts lines from its
# DWARF debug information; only src/ outside the submodules is reported. The
# suites run as the test command runs them, a kcov process each, JOBS at a
# time, and kcov merges their reports. The web unit tests use Node's built-in
# coverage, through npm run coverage. The results are a report, not a check:
# failures are listed but leaks are not.
cmd_coverage() {
  local out=release/coverage
  if ! command -v kcov > /dev/null; then
    echo "kcov is not installed (Arch/Manjaro: pacman -S kcov; Debian/Ubuntu: apt install kcov)" >&2
    exit 1
  fi
  local arg REBUILD=0 jobs=
  for arg in "$@"; do
    shift
    case "$arg" in
      --rebuild) REBUILD=1 ;;
      --jobs=*) jobs=${arg#--jobs=} ;;
      *) set -- "$@" "$arg" ;;
    esac
  done
  [ -z "$jobs" ] && jobs=${TEST_JOBS:-$(cpu_count)}
  if ! [[ "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    echo "--jobs and TEST_JOBS need a number of processes, such as 4" >&2
    exit 1
  fi
  git submodule update --init --recursive
  build_test_program
  rm -rf "$out"
  mkdir -p "$out/web"

  local report
  if [ $# -gt 0 ] || [ "$jobs" -eq 1 ]; then
    coverage_in_one_process "$out" "$@"
    report=$out/pascal/opensloper_tests/coverage.json
  else
    coverage_in_parallel "$out" "$jobs"
    report=$out/pascal/kcov-merged/coverage.json
  fi
  perl -MJSON::PP -e '
    local $/; open my $f, "<", $ARGV[0] or die "No kcov report: $ARGV[0]\n";
    my $r = decode_json(<$f>);
    printf "Pascal: %s%% of %d lines\n", $r->{percent_covered}, $r->{total_lines};
    my @files = sort { $a->{percent_covered} <=> $b->{percent_covered} } @{$r->{files}};
    print "Least covered units:\n";
    for my $u (@files[0 .. ($#files < 14 ? $#files : 14)]) {
      (my $name = $u->{file}) =~ s{.*/src/}{src/};
      printf "  %6s%%  %5d lines  %s\n", $u->{percent_covered}, $u->{total_lines}, $name;
    }' "$report"
  echo "Pascal report: $out/pascal/index.html (only the units the test program links)"

  warn_stale_engine
  # Each passing test's line is left out: the counts and the table remain
  typescript_step coverage | grep -v '^✔' || echo "Note: the web unit tests failed; see above" >&2
  [ -f "$out/web/lcov.info" ] && echo "Web report: $out/web/lcov.info"
  return 0
}

# kcov into the folder given, running the test program with the options
# given: src/ only, without the submodules. heaptrc's report would only add
# noise here: leaks are the test command's.
kcov_tests() {
  local folder=$1
  shift
  HEAPTRC="log=/dev/null" kcov --include-path="$PWD/src" --exclude-path="$PWD/src/packages" "$folder" \
    ./tests/opensloper_tests --format=plain "$@"
}

# The whole suite, or what the runner options choose, under one kcov into
# OUT/pascal
coverage_in_one_process() {
  local out=$1 status
  shift
  set +e
  kcov_tests "$out/pascal" --all "$@" > "$out/pascal-tests.txt" 2>&1
  status=$?
  set -e
  grep -E '^Number of (run tests|errors|failures):' "$out/pascal-tests.txt" || true
  if [ "$status" -ne 0 ]; then
    echo "Note: some tests failed (exit $status), so coverage may be low; see $out/pascal-tests.txt" >&2
  fi
}

# One suite under its own kcov, for coverage_in_parallel: its report in
# FOLDER/kcov/SUITE, its output and exit status beside it
run_coverage_suite() {
  local suite=$1 folder=$2 status=0
  kcov_tests "$folder/kcov/$suite" --suite="$suite" > "$folder/$suite.out" 2>&1 || status=$?
  echo "$status" > "$folder/$suite.status"
}

# Every suite under its own kcov, JOBS at a time, their reports merged into
# OUT/pascal and their output gathered in OUT/pascal-tests.txt
coverage_in_parallel() {
  local out=$1 jobs=$2 folder suite status line run=0 errors=0 failures=0 failed="" started
  folder=$(mktemp -d)
  trap "rm -rf '$folder'" EXIT
  started=$(date +%s)
  test_suites > "$folder/suites"
  echo "Covering $(wc -l < "$folder/suites" | tr -d ' ') suites, $jobs at a time"
  mkdir -p "$folder/kcov"
  export -f kcov_tests run_coverage_suite
  xargs -P "$jobs" -I{} bash -c 'run_coverage_suite "$1" "$2"' _ {} "$folder" < "$folder/suites"

  : > "$out/pascal-tests.txt"
  while IFS= read -r suite; do
    cat "$folder/$suite.out" >> "$out/pascal-tests.txt"
    read -r status < "$folder/$suite.status"
    line=$(grep -m1 '^Number of run tests:' "$folder/$suite.out" || true)
    if [ -z "$line" ] || [ "$status" -ne 0 ]; then
      failed="$failed $suite"
    fi
    [ -n "$line" ] || continue
    run=$((run + ${line##*: }))
    line=$(grep -m1 '^Number of errors:' "$folder/$suite.out" || echo 0)
    errors=$((errors + ${line##* }))
    line=$(grep -m1 '^Number of failures:' "$folder/$suite.out" || echo 0)
    failures=$((failures + ${line##* }))
  done < "$folder/suites"
  echo "Number of run tests: $run"
  echo "Number of errors:    $errors"
  echo "Number of failures:  $failures"
  echo "Time: $(($(date +%s) - started)) s, $jobs processes"
  if [ -n "$failed" ]; then
    echo "Note: tests failed or did not finish in:$failed, so coverage may be low; see $out/pascal-tests.txt" >&2
  fi
  kcov --merge "$out/pascal" "$folder"/kcov/* > /dev/null
}

# A note when the web engine the web unit tests run (some start
# engine_serve.wasm) is older than a source it is built from: those tests
# would then fail on what the engine lacks, not on the TypeScript
warn_stale_engine() {
  local wasm=web/engine/out/engine_serve.wasm newer
  [ -f "$wasm" ] || return 0
  newer=$(find src/core src/document src/editor src/api src/output web/engine -path web/engine/out -prune -o \
    -type f \( -name '*.pas' -o -name '*.pp' -o -name '*.inc' -o -name '*.lpr' \) -newer "$wasm" -print -quit)
  if [ -n "$newer" ]; then
    echo "Note: $wasm is older than its sources ($newer), so the web tests that run it may fail;" \
      "rebuild it with ./opensloper-make.sh web" >&2
  fi
}

# Qt6 needs its Pascal bindings (libQt6Pas), not just Qt6 itself
has_qt6pas() {
  if command -v ldconfig >/dev/null 2>&1 || [ -x /sbin/ldconfig ]; then
    "$(command -v ldconfig || echo /sbin/ldconfig)" -p 2>/dev/null | grep -q 'libQt6Pas\.so' && return 0
  fi
  compgen -G '/usr/lib*/libQt6Pas.so*' >/dev/null || compgen -G '/usr/lib/*/libQt6Pas.so*' >/dev/null ||
    compgen -G '/usr/local/lib*/libQt6Pas.so*' >/dev/null
}

# build: the GUI apps and the command-line tool, or only the apps named
# before any lazbuild options, which a quick check of one change can use. On
# Linux the widgetset is qt6 when libQt6Pas is installed, else qt5; it is cocoa
# on macOS and win32 on Windows (run from Git Bash). LCL_WIDGETSET chooses
# another. The apps build --jobs=N at a time (BUILD_JOBS, else the number of
# processors), each a lazbuild of its own; --jobs is the script's, the other
# options lazbuild's.
cmd_build() {
  local ws app arg jobs= gui=0 nolcl=0
  local apps=()
  while [ $# -gt 0 ] && [[ "$1" != -* ]]; do
    case "$1" in
      cli | design | publish | measurements | drape | tests) apps+=("$1") ;;
      *)
        echo "Unknown app to build: $1 (cli, design, publish, measurements, drape or tests)" >&2
        exit 1
        ;;
    esac
    shift
  done
  for arg in "$@"; do
    shift
    case "$arg" in
      --jobs=*) jobs=${arg#--jobs=} ;;
      *) set -- "$@" "$arg" ;;
    esac
  done
  # BUILD_JOBS (build.local.sh) sets the default: 1 on a machine short of
  # memory or cores, as each compiler takes some hundreds of megabytes
  [ -z "$jobs" ] && jobs=${BUILD_JOBS:-$(cpu_count)}
  if ! [[ "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    echo "--jobs and BUILD_JOBS need a number of processes, such as 4" >&2
    exit 1
  fi
  if [ ${#apps[@]} -eq 0 ]; then
    apps=(cli design publish measurements drape)
  fi
  case "$(uname -s)" in
    Darwin) ws="${LCL_WIDGETSET:-cocoa}" ;;
    MINGW* | MSYS* | CYGWIN*) ws="${LCL_WIDGETSET:-win32}" ;;
    *)
      if [ -n "${LCL_WIDGETSET:-}" ]; then
        ws="$LCL_WIDGETSET"
      elif has_qt6pas; then
        ws=qt6
      else
        ws=qt5
      fi
      ;;
  esac
  [ "$jobs" -gt ${#apps[@]} ] && jobs=${#apps[@]}
  echo "Building ${apps[*]}, GUI apps with the $ws widgetset, $jobs at a time"

  git submodule update --init --recursive

  if [ "$jobs" -eq 1 ]; then
    for app in "${apps[@]}"; do
      build_app "$app" "$ws" "$@"
    done
    return
  fi
  for app in "${apps[@]}"; do
    case "$app" in
      cli | tests) nolcl=1 ;;
      *) gui=1 ;;
    esac
  done
  build_shared_packages "$ws" "$gui" "$nolcl" "$@"
  build_in_parallel "$jobs" "$ws" "${apps[@]}" -- "$@"
}

# One app, with the widgetset WS and the lazbuild options that follow
build_app() {
  local app=$1 ws=$2
  shift 2
  case "$app" in
    cli) run_lazbuild -q src/cli/opensloper_cli.lpi "$@" ;;
    tests)
      # Built with other options, perhaps: test then builds it again
      rm -f "$TEST_STAMP"
      run_lazbuild -q tests/opensloper_tests.lpi "$@"
      ;;
    *) run_lazbuild -q --ws="$ws" "src/$app/opensloper_$app.lpi" "$@" ;;
  esac
}

# The packages the apps share, compiled before the apps build at once, so
# that no two lazbuilds write one package's units: OSClipper2, BGRABitmap for
# the GUI apps (GUI is 1) with the LCL it needs, and BGRABitmap without the
# LCL for the CLI and the tests (NOLCL is 1). An app's own packages, such as
# the design app's freetypelaz, build with it. Only the options that choose
# the toolchain pass to them, in their --option=value form: a build mode or
# -B is the apps'. Up to date, they take a second or two.
build_shared_packages() {
  local ws=$1 gui=$2 nolcl=$3 arg
  local bgra=src/packages/bgrabitmap/bgrabitmap
  shift 3
  for arg in "$@"; do
    shift
    case "$arg" in
      --pcp=* | --primary-config-path=* | --lazarusdir=* | --compiler=* | --cpu=* | --os=* | --operating-system=*)
        set -- "$@" "$arg"
        ;;
    esac
  done
  run_lazbuild -q src/core/clipper2/osclipper2.lpk "$@"
  if [ "$gui" -eq 1 ]; then
    run_lazbuild -q --ws="$ws" "$bgra/bgrabitmappack.lpk" "$@"
  fi
  if [ "$nolcl" -eq 1 ]; then
    run_lazbuild -q "$bgra/bgrabitmappack4nolcl_freetype.lpk" "$@"
  fi
}

# One app for build_in_parallel, its output into FOLDER/APP.log and, when it
# fails, its exit status into FOLDER/APP.failed
build_app_logged() {
  local app=$1 folder=$2 status=0
  shift 2
  build_app "$app" "$@" > "$folder/$app.log" 2>&1 || status=$?
  [ "$status" -eq 0 ] || echo "$status" > "$folder/$app.failed"
}

# The APPs before --, JOBS at a time, with the widgetset WS and the lazbuild
# options after --. Their output is printed in turn when all have finished,
# so one app's errors are not mixed with another's
build_in_parallel() {
  local jobs=$1 ws=$2 folder app started failed=""
  local apps=()
  shift 2
  while [ "$1" != -- ]; do
    apps+=("$1")
    shift
  done
  shift
  folder=$(mktemp -d)
  # Expanded now: the variable is gone by the time the script exits
  trap "rm -rf '$folder'" EXIT
  started=$(date +%s)
  export LAZBUILD LAZARUS_PCP TEST_STAMP
  export -f run_lazbuild build_app build_app_logged
  printf '%s\n' "${apps[@]}" |
    xargs -P "$jobs" -I{} bash -c 'app=$1; shift; build_app_logged "$app" "$@"' _ {} "$folder" "$ws" "$@"

  for app in "${apps[@]}"; do
    if [ -f "$folder/$app.failed" ]; then
      failed="$failed $app"
      echo "== $app failed (exit $(cat "$folder/$app.failed"))"
    else
      echo "== $app built"
    fi
    cat "$folder/$app.log"
  done
  echo "Time: $(($(date +%s) - started)) s, $jobs processes"
  if [ -n "$failed" ]; then
    echo "Build failed:$failed" >&2
    exit 1
  fi
}

# web: the web engine, through web/engine/build.sh. With --strip-names the
# .wasm files lose their name section, which the compiler's -Xs leaves in:
# about a tenth of the file, kept by default while the engine is young, as
# the names make a stack trace readable. See Engine size in
# documents/design/web-version.md.
cmd_web() {
  local strip=0
  if [ "${1:-}" = "--strip-names" ]; then
    strip=1
    shift
  fi
  web/engine/build.sh "$@"
  if [ "$strip" -eq 1 ]; then
    strip_wasm_names web/engine/out/engine_serve.wasm web/engine/out/browser/engine_lib.wasm
  fi
  typescript_step build || exit 1
}

# Rewrites each .wasm file without its custom sections (id 0), where the
# names are; every other section is copied as it is
strip_wasm_names() {
  perl -e '
    use strict;
    for my $file (@ARGV) {
      open(my $in, "<:raw", $file) or die "$file: $!\n";
      my $data = do { local $/; <$in> };
      close $in;
      die "$file: not a WebAssembly module\n" unless substr($data, 0, 4) eq "\0asm";
      my ($out, $pos) = (substr($data, 0, 8), 8);
      while ($pos < length $data) {
        my $start = $pos;
        my $id = ord substr($data, $pos++, 1);
        my ($size, $shift) = (0, 0);
        while (1) {
          my $byte = ord substr($data, $pos++, 1);
          $size |= ($byte & 0x7f) << $shift;
          $shift += 7;
          last if $byte < 0x80;
        }
        $pos += $size;
        $out .= substr($data, $start, $pos - $start) if $id != 0;
      }
      open(my $outfile, ">:raw", $file) or die "$file: $!\n";
      print $outfile $out;
      close $outfile;
      printf "%s: %d bytes, %d without names\n", $file, length $data, length $out;
    }
  ' "$@"
}

# The TypeScript in web, through the npm script named in $1 of
# its package.json (see the TypeScript section of documents/coding-standards.md).
# Skipped with a note where there is no such folder, no npm, or its packages
# are not installed; npm is looked for on the PATH, then in venv/bin, where
# nodeenv puts it.
typescript_step() {
  local dir=web npm=""
  [ -f "$dir/package.json" ] || return 0
  if command -v npm > /dev/null; then
    npm="$(command -v npm)"
  elif [ -x venv/bin/npm ]; then
    npm="$PWD/venv/bin/npm"
  fi
  if [ -z "$npm" ]; then
    echo "Note: npm not found, so the TypeScript in $dir is not checked (see web/engine/README.md)" >&2
    return 0
  fi
  if [ ! -d "$dir/node_modules" ]; then
    echo "Note: run npm ci in $dir first, so its TypeScript is checked" >&2
    return 0
  fi
  echo "TypeScript in $dir: npm run $1" >&2
  PATH="$(dirname "$npm"):$PATH" "$npm" --prefix "$dir" run --silent "$1"
}

# check: the coding standards that the formatter cannot enforce (see
# documents/coding-standards.md and CLAUDE.md), by the Perl program at the end
# of this file. CI runs it on every pull request. Errors fail the check (exit
# 1). Warnings are reported but do not fail it: they are heuristics a reviewer
# should look at. Under GitHub Actions both are also written as annotations,
# so they show on the pull request's diff.
cmd_check() {
  local files=("$@")
  if [ ${#files[@]} -eq 0 ]; then
    # A loop, not mapfile, which macOS's bash 3.2 lacks
    files=()
    while IFS= read -r f; do files+=("$f"); done < <(source_files)
    # Types, lint and layout of the TypeScript, when checking everything
    typescript_step check || exit 1
  fi
  exec perl -x "$SELF" "${files[@]}"
}

# The command-line formatter, JEDI Code Format, is built into lib/jcf on first
# use, from the Lazarus source in JCF_SOURCE (default: the Lazarus that
# LAZBUILD belongs to). CI uses the release Lazarus in .github/workflows/ci.yml;
# format with the same release so your files pass its check.
build_jcf() {
  local src
  echo "Building the formatter from $JCF_SOURCE" >&2
  src=lib/jcf-src
  rm -rf "$src" lib/jcf-pcp
  mkdir -p lib/jcf
  cp -r "$JCF_SOURCE" "$src"
  rm -rf "$src/lib"
  # Build against this copy's own jcfbase package, not the one installed in
  # the Lazarus that does the building
  sed -i 's|<PackageName Value="jcfbase"/>|&\n        <DefaultFilename Value="../../jcfbase.lpk" Prefer="True"/>|' \
    "$src/CommandLine/Lazarus/jcf.lpi"
  "$LAZBUILD" --pcp="$PWD/lib/jcf-pcp" --lazarusdir="$LAZARUS_DIR" -q \
    "$src/CommandLine/Lazarus/jcf.lpi" > lib/jcf/build.log 2>&1 ||
    { cat lib/jcf/build.log >&2; exit 1; }
  cp "$src"/lib/CommandLine-*/jcf "$JCF"
}

format_file() {
  local log
  log="$(mktemp)"
  if ! "$JCF" -clarify -inplace -y -config="$CONFIG" -F "$1" > "$log" 2>&1 ||
    grep -qiE 'exception|parse error' "$log"; then
    echo "Could not format ${2:-$1}:" >&2
    cat "$log" >&2
    rm -f "$log"
    return 1
  fi
  rm -f "$log"
}

# The Nth file of FOLDER/files, for format_in_parallel, formatted in place or,
# with check, a copy of it compared with it: FOLDER/N.needed when it needs
# formatting and FOLDER/N.failed, the formatter's errors, when it cannot be
# formatted. Each formatter gets its own temporary folder, as it writes its
# log there under one name
format_one() {
  local mode=$1 n=$2 folder=$3 f work
  f=$(sed -n "${n}p" "$folder/files")
  work="$folder/work.$n"
  mkdir "$work"
  if [ "$mode" = check ]; then
    cp "$f" "$work/check.pas"
    if TMPDIR="$work" format_file "$work/check.pas" "$f" 2> "$folder/$n.failed"; then
      rm -f "$folder/$n.failed"
      cmp -s "$f" "$work/check.pas" || : > "$folder/$n.needed"
    fi
  elif TMPDIR="$work" format_file "$f" 2> "$folder/$n.failed"; then
    rm -f "$folder/$n.failed"
  fi
  rm -rf "$work"
}

# The FILEs after MODE (check or format) and JOBS, JOBS at a time. With check,
# the files that need formatting are listed in their order, and the status
# is 1 when there are any; the errors of files the formatter could not read
# are printed after, and they make the status 1 too
format_in_parallel() {
  local mode=$1 jobs=$2 folder n f status=0
  shift 2
  [ $# -gt 0 ] || return 0
  folder=$(mktemp -d)
  # Expanded now: the variable is gone by the time the script exits
  trap "rm -rf '$folder'" EXIT
  printf '%s\n' "$@" > "$folder/files"
  export JCF CONFIG
  export -f format_file format_one
  seq 1 $# | xargs -P "$jobs" -I{} bash -c 'format_one "$1" "$2" "$3"' _ "$mode" {} "$folder"
  n=0
  for f in "$@"; do
    n=$((n + 1))
    if [ -f "$folder/$n.needed" ]; then
      echo "$f"
      status=1
    fi
  done
  n=0
  for f in "$@"; do
    n=$((n + 1))
    if [ -f "$folder/$n.failed" ]; then
      cat "$folder/$n.failed" >&2
      status=1
    fi
  done
  rm -rf "$folder"
  trap - EXIT
  return "$status"
}

# format: the Pascal sources, with the project settings in jcfsettings.cfg,
# --jobs=N files at a time (FORMAT_JOBS, else the number of processors), and,
# when given no files, the TypeScript with Prettier (see
# documents/coding-standards.md)
cmd_format() {
  JCF="${JCF:-lib/jcf/jcf}"
  LAZARUS_DIR="$(dirname "$(realpath "$(command -v "$LAZBUILD")")")"
  JCF_SOURCE="${JCF_SOURCE:-$LAZARUS_DIR/components/jcf2}"
  CONFIG="$PWD/jcfsettings.cfg"

  local check=0 files f needed arg jobs=
  for arg in "$@"; do
    shift
    case "$arg" in
      --check) check=1 ;;
      --jobs=*) jobs=${arg#--jobs=} ;;
      *) set -- "$@" "$arg" ;;
    esac
  done
  [ -z "$jobs" ] && jobs=${FORMAT_JOBS:-$(cpu_count)}
  if ! [[ "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    echo "--jobs and FORMAT_JOBS need a number of processes, such as 4" >&2
    exit 1
  fi

  [ -x "$JCF" ] || build_jcf

  files=("$@")
  local everything=0
  if [ ${#files[@]} -eq 0 ]; then
    # A loop, not mapfile, which macOS's bash 3.2 lacks
    files=()
    while IFS= read -r f; do files+=("$f"); done < <(source_files)
    everything=1
  fi

  if [ "$check" -eq 1 ]; then
    needed=0
    format_in_parallel check "$jobs" "${files[@]}" || needed=1
    if [ "$everything" -eq 1 ]; then
      typescript_step format:check || needed=1
    fi
    exit "$needed"
  fi

  format_in_parallel format "$jobs" "${files[@]}" || exit 1
  echo "Formatted ${#files[@]} files."
  if [ "$everything" -eq 1 ]; then
    typescript_step format
  fi
}

# Each source file's content hash and path, to see what formatting changed;
# git's hash works the same on every platform
source_hashes() {
  local list
  list="$(source_files | sort)"
  [ -n "$list" ] || return 0
  paste -d ' ' <(printf '%s\n' "$list" | git hash-object --stdin-paths) <(printf '%s\n' "$list")
}

# pr-check: what a pull request needs (CONTRIBUTING.md), in one go: format,
# check, test and build, each run as its own command, since several of them
# end the shell they run in. The first that fails stops it with its exit
# status. Formatting changes files in place, so the files it changed are
# listed at the end: they need committing, or CI's formatting check fails.
cmd_pr_check() {
  local step status before after changed
  if [ $# -gt 0 ]; then
    echo "pr-check takes no options" >&2
    exit 2
  fi
  before="$(mktemp)"
  after="$(mktemp)"
  # Expanded now: the trap runs after this function's locals are gone
  trap "rm -f '$before' '$after'" EXIT
  source_hashes > "$before"
  for step in format check test build; do
    echo "== pr-check: $step"
    set +e
    "$SELF" "$step"
    status=$?
    set -e
    if [ "$status" -ne 0 ]; then
      echo "pr-check: $step failed (exit $status)" >&2
      exit "$status"
    fi
  done
  source_hashes > "$after"
  # diff exits 1 when they differ, which pipefail would take as a failure
  changed="$({ diff "$before" "$after" || true; } | sed -n 's/^> [0-9a-f]* //p')"
  echo "== pr-check: format, check, test and build all passed"
  if [ -n "$changed" ]; then
    echo "Formatting changed these files; review and commit them:"
    echo "$changed" | sed 's/^/  /'
  fi
}

# docs: the user documentation, into release/site_docs.
#
# The reference pages in docs/reference/ and the file format schemas in
# docs/reference/schemas/ are generated by opensloper-cli doc from the program
# itself, as is the Python client docs/reference/opensloper.py; the bundled
# tours in data/tours/ are written from their tutorial pages, which hold them,
# and the tutorial pictures in docs/tutorials/images/ are drawn from the
# example patterns. They are committed, so the site builds without a Pascal toolchain
# (as the GitHub Pages workflow does); this command writes them again first
# when release/opensloper-cli has been built.
#
# The built site is named with APP_VERSION, so readers see which release it
# describes. --dev names it instead as the development docs, with the commit
# it was built from, for docs.opensloper.com/dev/ (see docs.yml).
#
# --offline also builds the copy of the site that package puts in each
# download as data/help, read from disk: pages are linked as .../index.html,
# search works without a server, and the web fonts give way to the system's.
# The pictures the bundled tours name, into docs/tutorials/images/, by
# web/tools/pictures.ts driving the built web app (opensloper-make.sh web)
# through each tour in headless Chromium (CHROMIUM overrides its path)
make_tour_pictures() {
  local npm=""
  if command -v npm > /dev/null; then
    npm="$(command -v npm)"
  elif [ -x venv/bin/npm ]; then
    npm="$PWD/venv/bin/npm"
  fi
  if [ -z "$npm" ] || [ ! -d web/node_modules ]; then
    echo "docs --pictures: needs npm, and npm ci run in web" >&2
    return 1
  fi
  if [ ! -f web/out/design/index.html ]; then
    echo "docs --pictures: build the web app first: ./opensloper-make.sh web" >&2
    return 1
  fi
  echo "Tour pictures, from the web app"
  PATH="$(dirname "$npm"):$PATH" "$npm" --prefix web run --silent pictures
}

cmd_docs() {
  local cli=release/opensloper-cli serve=0 offline=0 dev=0 reinstall=0 pictures=0 arg topic
  for arg in "$@"; do
    case "$arg" in
      --serve) serve=1 ;;
      --offline) offline=1 ;;
      --dev) dev=1 ;;
      --reinstall) reinstall=1 ;;
      --pictures) pictures=1 ;;
      *)
        echo "docs: unknown option $arg" >&2
        exit 2
        ;;
    esac
  done

  if [ "$reinstall" -eq 1 ]; then
    echo "Reinstalling virtual environment..."
    rm -rf venv
  fi
  if [ ! -d "venv" ]; then
    echo "Creating virtual environment..."
    python3 -m venv venv
    # Upgrade pip inside the environment first to prevent installation issues
    ./venv/bin/pip install --upgrade pip
    ./venv/bin/pip install -r requirements.txt
  fi
  # A venv made before a requirement was added
  ./venv/bin/python -c "import jsonschema" 2>/dev/null || ./venv/bin/pip install -r requirements.txt

  if [ -x "$cli" ]; then
    # A topic ending in .schema.json is a file format's JSON Schema, as
    # DocTopicPath in Sloper.Docs.Reference says
    mkdir -p docs/reference/schemas
    for topic in $("$cli" doc); do
      case "$topic" in
        *.schema.json) "$cli" doc "$topic" -o "docs/reference/schemas/$topic" ;;
        *.py) "$cli" doc "$topic" -o "docs/reference/$topic" ;;
        *) "$cli" doc "$topic" -o "docs/reference/$topic.md" ;;
      esac
    done
    # The bundled tours, each from the tutorial page that holds it
    local page
    for page in docs/tutorials/*.md; do
      grep -q '^<!-- tour ' "$page" || continue
      "$cli" doc "$page" -o "data/tours/$(basename "$page" .md).tour.json" || exit 1
    done
    # The pictures the tours name, from the web app in a headless browser
    if [ "$pictures" -eq 1 ]; then
      make_tour_pictures || exit 1
    fi
    # Tutorial pictures, as listed in docs/tutorials/images.list
    mkdir -p docs/tutorials/images
    grep -v '^#' docs/tutorials/images.list | while read -r image pattern upto; do
      [ -z "$image" ] && continue
      local args=(export-draft "docs/$pattern" --labels -o "docs/tutorials/images/$image")
      [ "$upto" != "-" ] && args+=("--upto=$upto")
      "$cli" "${args[@]}" > /dev/null
    done
  else
    echo "Note: $cli is not built, so docs/reference/, the tours and the tutorial pictures are left as they are" \
      "(run ./opensloper-make.sh build first)"
  fi

  # The Python client must at least read as Python
  ./venv/bin/python -I -c "import ast, sys; ast.parse(open(sys.argv[1], encoding='utf-8').read(), sys.argv[1])" \
    docs/reference/opensloper.py

  # The examples and regression files against the file format schemas
  ./venv/bin/python -I check-schemas.py docs tests data

  if [ "$serve" -eq 1 ]; then
    ./venv/bin/zensical serve
    return
  fi

  # The configuration the site is built with: zensical.toml named with the
  # version, or as the development docs. Zensical takes the project root from
  # the configuration's folder, so it is written beside zensical.toml.
  local version commit stamp=(-e "s|^site_name = \"\(.*\)\"|site_name = \"\1 $(app_version)\"|")
  if [ "$dev" -eq 1 ]; then
    version=$(app_version)
    commit=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)
    stamp=(-e 's|^site_name = "\(.*\)"|site_name = "\1 (development)"|'
      -e 's|^site_url = "\(.*\)"|site_url = "\1dev/"|'
      -e 's|^site_dir = .*|site_dir = "release/site_dev"|'
      -e "s|^copyright = \"|copyright = \"Development docs, built from $commit after ${version%+dev}: they describe what is not released yet. <a href='/'>The released version's docs<\\/a>.<br>|")
  fi
  trap 'rm -f .zensical-build.toml .zensical-offline.toml' EXIT
  sed "${stamp[@]}" zensical.toml > .zensical-build.toml
  ./venv/bin/zensical build --clean --strict -f .zensical-build.toml

  if [ "$offline" -eq 1 ]; then
    sed -e 's|^site_dir = .*|site_dir = "release/site_offline"\nuse_directory_urls = false|' \
      -e 's|^\[project.theme\]$|&\nfont = false|' \
      -e '$a\\n[project.plugins.offline]' .zensical-build.toml > .zensical-offline.toml
    ./venv/bin/zensical build --clean --strict -f .zensical-offline.toml
    echo "Offline copy in release/site_offline"
  fi
  rm -f .zensical-build.toml .zensical-offline.toml
}

# devdocs: the developer documentation of the code, from the comments before
# each unit and declaration, as HTML in release/dev_docs. Only our own
# sources under src/ are read, not the submodules. The Pages workflow publishes
# it under /dev/pasdoc/; documents/pasdoc-introduction.txt is its first page.
cmd_devdocs() {
  local pasdoc="${PASDOC:-pasdoc}" out=release/dev_docs list defines=()
  if ! command -v "$pasdoc" > /dev/null 2>&1; then
    echo "devdocs: $pasdoc not found. Build PasDoc from https://github.com/pasdoc/pasdoc" \
      "(make build-fpc-release) and set PASDOC in build.local.sh to its bin/pasdoc" >&2
    exit 1
  fi
  # The platform's own branches of {$IFDEF} are the ones documented
  case "$(uname -s)" in
    Linux) defines=(--define UNIX --define LINUX) ;;
    Darwin) defines=(--define UNIX --define DARWIN) ;;
    *) defines=(--define MSWINDOWS --define WINDOWS) ;;
  esac
  rm -rf "$out"
  mkdir -p "$out"
  list="$out/.sources"
  source_files | grep '^src/.*\.pas$' > "$list"
  "$pasdoc" --format html --output "$out" --title "OpenSloper $(app_version)" \
    --introduction documents/pasdoc-introduction.txt --source "$list" \
    --define FPC "${defines[@]}" --write-uses-list --verbosity 1
  rm -f "$list"
  echo "Developer documentation in $out/index.html"
}

# package: the apps that build put in release/ for this platform, as
#   release/dist/opensloper-VERSION-linux-x86_64.tar.gz    (Linux)
#   release/dist/opensloper_VERSION_amd64.deb              (Linux, with dpkg-deb)
#   release/dist/opensloper-VERSION-macos-arm64.dmg        (macOS: OpenSloper.app)
#   release/dist/opensloper-VERSION-windows-x86_64.zip     (Windows, from Git Bash)
#   release/dist/opensloper-VERSION-windows-x86_64-setup.exe  (Windows, with Inno Setup)
# VERSION is APP_VERSION in Sloper.Core.Version. Each has the offline user
# guide in data/help when docs --offline has built it into release/site_offline.
# STRIP names the strip program when it is not on PATH (as on Windows), and
# ISCC the Inno Setup compiler when it is not in its usual place.
# On Linux, BUNDLE_LIBS lists libraries to ship in lib/ beside the programs
# (the release workflow ships the Qt6 Pascal bindings, libQt6Pas.so.6, which
# few distributions package); the GUI programs then look there first.
# The Windows and macOS downloads ship OpenSSL 3 for the Claude assistant,
# with Mozilla's root certificates from curl.se, which OpenSSL there cannot
# read from the system: on Windows the DLLs in OPENSSL_DLL_DIR (default the
# first of /mingw64/bin, the openssl on PATH and C:/Program Files/OpenSSL*
# that has them), on macOS the dylibs of OPENSSL_PREFIX
# (default Homebrew's openssl@3). Linux uses the system's OpenSSL.
# Homebrew builds its OpenSSL for the Mac's own macOS, so package stops on a
# Mac later than MACOS_MINIMUM unless OPENSSL_PREFIX names one built for that
# version, as the release workflow makes.

# The earliest macOS the download runs on, as its Info.plist, the release notes
# (release.yml) and docs/getting-started/index.md say
MACOS_MINIMUM=11.0

# The bundle's file types: the design app opens them all, and hands
# measurement files, layouts and drape files to the apps beside it
plist_document_type() {
  cat <<EOF
    <dict>
      <key>CFBundleTypeName</key><string>$1</string>
      <key>CFBundleTypeRole</key><string>Editor</string>
      <key>LSHandlerRank</key><string>Owner</string>
      <key>CFBundleTypeIconFile</key><string>OpenSloper</string>
      <key>LSItemContentTypes</key><array><string>io.github.opensloper.opensloper.$2</string></array>
    </dict>
EOF
}

plist_exported_type() {
  cat <<EOF
    <dict>
      <key>UTTypeIdentifier</key><string>io.github.opensloper.opensloper.$2</string>
      <key>UTTypeDescription</key><string>$1</string>
      <key>UTTypeConformsTo</key><array><string>public.json</string></array>
      <key>UTTypeIconFile</key><string>OpenSloper</string>
      <key>UTTypeTagSpecification</key>
      <dict><key>public.filename-extension</key><array><string>$3</string></array></dict>
    </dict>
EOF
}

# The programs lose their debug information; the build keeps it for debugging
strip_programs() {
  local strip="${STRIP:-strip}" program
  if ! command -v "$strip" >/dev/null 2>&1; then
    echo "No $strip found, so the programs keep their debug information" >&2
    return
  fi
  for program in "$@"; do
    "$strip" "$program"
  done
}

# What the download says about running it, beside the programs
write_readme() {
  local file=$1 platform=$2
  {
    echo "OpenSloper $VERSION for $platform"
    echo
    echo "Parametric sewing pattern drafting. https://github.com/opensloper/opensloper"
    echo "Free software under the GNU General Public License version 3 or later (LICENSE)."
    echo
    case "$platform" in
      Linux)
        echo "Run opensloper-design (the pattern editor), opensloper-measurements,"
        echo "opensloper-publish or opensloper-drape from this folder; keep the data"
        echo "folder beside them."
        echo "opensloper-cli is the command-line tool."
        echo
        if [ -n "${BUNDLE_LIBS:-}" ]; then
          echo "The apps use Qt 6.4 or later, which most desktops have; its Pascal"
          echo "bindings are in the lib folder. Should Qt 6 be missing:"
          echo "  Debian, Ubuntu: sudo apt install libqt6printsupport6 qt6-qpa-plugins"
          echo "  Fedora: sudo dnf install qt6-qtbase-gui"
          echo "  Arch: sudo pacman -S qt6-base"
        else
          echo "The apps use Qt and need its Pascal bindings, libQt5Pas or libQt6Pas,"
          echo "from your distribution (libqt5pas1 or libqt6pas6 on Debian and Ubuntu)."
        fi
        echo
        echo "share/applications holds menu entries, share/icons the icons and share/mime"
        echo "the file types; copy them to ~/.local/share/applications,"
        echo "~/.local/share/icons/hicolor/scalable/apps and ~/.local/share/mime/packages"
        echo "(then run update-mime-database ~/.local/share/mime), with the programs on"
        echo "your PATH, to start OpenSloper from the desktop menu and open its files."
        echo "On Debian and Ubuntu the .deb download does all this."
        echo
        echo "To keep settings and recent files in this folder rather than your home"
        echo "folder, to run from a USB stick, put an empty file named portable.ini here."
        echo
        echo "The Claude assistant needs OpenSSL 3 (libssl3), which most systems have;"
        echo "opensloper-cli check-connection says whether it can reach the API."
        ;;
      macOS)
        echo "Drag OpenSloper.app to Applications and open it: it is the pattern editor,"
        echo "and its File menu opens the measurements editor and the publish and drape"
        echo "windows."
        echo "It is not signed by Apple. If macOS says it cannot be opened or is damaged,"
        echo "run this once in Terminal:"
        echo "  xattr -cr /Applications/OpenSloper.app"
        echo "The command-line tool is OpenSloper.app/Contents/MacOS/opensloper-cli."
        echo "Built for Apple silicon (arm64)."
        ;;
      Windows)
        echo "Run opensloper-design.exe (the pattern editor), opensloper-measurements.exe,"
        echo "opensloper-publish.exe or opensloper-drape.exe from this folder; keep the"
        echo "data folder beside them. opensloper-cli.exe is the command-line tool. The setup.exe download"
        echo "installs the same programs, with Start menu entries and file types."
        echo
        echo "To keep settings and recent files in this folder rather than in AppData,"
        echo "to run from a USB stick, put an empty file named portable.ini here."
        echo
        echo "opensloper-cli.exe check-connection says whether the Claude assistant can"
        echo "reach the API. THIRD-PARTY.txt lists the parts that are not OpenSloper's."
        echo
        echo "The programs are not signed, so Windows SmartScreen may ask before the"
        echo "first run: choose More info, then Run anyway."
        ;;
    esac
  } > "$file"
}

CA_BUNDLE_URL=https://curl.se/ca/cacert.pem

# Mozilla's root certificates as curl publishes them, checked against the
# checksum published beside them, into a download's data folder
fetch_ca_bundle() {
  local data=$1 expected actual
  curl -sfL "$CA_BUNDLE_URL" -o "$data/cacert.pem"
  expected=$(curl -sfL "$CA_BUNDLE_URL.sha256" | cut -d' ' -f1)
  if command -v sha256sum >/dev/null; then
    actual=$(sha256sum "$data/cacert.pem" | cut -d' ' -f1)
  else
    actual=$(shasum -a 256 "$data/cacert.pem" | cut -d' ' -f1)
  fi
  if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
    echo "The certificates from $CA_BUNDLE_URL do not match their checksum" >&2
    exit 1
  fi
}

# What a Windows or macOS download ships that is not OpenSloper's, with the
# licence OpenSSL asks to go with it
write_third_party() {
  local folder=$1 where=$2
  cp resources/licenses/Apache-2.0.txt "$folder/OpenSSL-LICENSE.txt"
  {
    echo "Besides OpenSloper itself, this download contains:"
    echo
    echo "OpenSSL 3 ($where), which the Claude assistant reaches the API with."
    echo "  Copyright the OpenSSL Project Authors. Apache License 2.0, in"
    echo "  OpenSSL-LICENSE.txt. https://www.openssl.org"
    echo
    echo "Mozilla's root certificates (data/cacert.pem), as published by the curl"
    echo "  project, which the assistant trusts in place of the system's. Mozilla"
    echo "  Public License 2.0. https://curl.se/docs/caextract.html"
  } > "$folder/THIRD-PARTY.txt"
}

# The OpenSSL 3 DLLs, beside the programs: from OPENSSL_DLL_DIR when it is
# set, else the first of Git for Windows' MinGW folder, the folder of the
# openssl on PATH and the usual install folders that has both
copy_openssl_windows() {
  local root=$1 dir found= openssl_bin candidates=()
  if [ -n "${OPENSSL_DLL_DIR:-}" ]; then
    candidates=("$OPENSSL_DLL_DIR")
  else
    candidates=(/mingw64/bin)
    openssl_bin=$(command -v openssl 2>/dev/null || true)
    [ -n "$openssl_bin" ] && candidates+=("$(dirname "$openssl_bin")")
    candidates+=("/c/Program Files/OpenSSL/bin" "/c/Program Files/OpenSSL-Win64/bin"
      "/c/Program Files/OpenSSL" "/c/Program Files/OpenSSL-Win64")
  fi
  for dir in "${candidates[@]}"; do
    if [ -f "$dir/libssl-3-x64.dll" ] && [ -f "$dir/libcrypto-3-x64.dll" ]; then
      found=$dir
      break
    fi
  done
  if [ -z "$found" ]; then
    echo "No libssl-3-x64.dll and libcrypto-3-x64.dll in any of:" >&2
    printf '  %s\n' "${candidates[@]}" >&2
    echo "Set OPENSSL_DLL_DIR to the folder of the OpenSSL 3 DLLs" >&2
    exit 1
  fi
  echo "OpenSSL DLLs from $found"
  cp "$found/libssl-3-x64.dll" "$found/libcrypto-3-x64.dll" "$root/"
}

# The OpenSSL 3 dylibs, in the bundle's Frameworks, finding each other there
# rather than where Homebrew put them; the bundle is signed after
copy_openssl_macos() {
  local bundle=$1 prefix=${OPENSSL_PREFIX:-} frameworks crypto
  [ -n "$prefix" ] || prefix=$(brew --prefix openssl@3 2>/dev/null || true)
  if [ ! -f "$prefix/lib/libssl.3.dylib" ]; then
    echo "No OpenSSL 3 in ${prefix:-Homebrew}; run brew install openssl@3, or set OPENSSL_PREFIX" >&2
    exit 1
  fi
  frameworks="$bundle/Contents/Frameworks"
  mkdir -p "$frameworks"
  cp -L "$prefix/lib/libssl.3.dylib" "$prefix/lib/libcrypto.3.dylib" "$frameworks/"
  chmod u+w "$frameworks"/*.dylib
  install_name_tool -id @loader_path/libcrypto.3.dylib "$frameworks/libcrypto.3.dylib"
  install_name_tool -id @loader_path/libssl.3.dylib "$frameworks/libssl.3.dylib"
  crypto=$(otool -L "$frameworks/libssl.3.dylib" | awk 'NR > 1 && /libcrypto/ {print $1; exit}')
  install_name_tool -change "$crypto" @loader_path/libcrypto.3.dylib "$frameworks/libssl.3.dylib"
  # otool names each file on a line of its own, and its libraries indented
  if otool -L "$frameworks"/*.dylib | grep -E '^[[:space:]]' | grep -vE '^[[:space:]]+(@loader_path|/usr/lib|/System)/'; then
    echo "The bundled OpenSSL still names libraries outside the bundle" >&2
    exit 1
  fi
}

# Stops when a program or library in the bundle needs a later macOS than
# MACOS_MINIMUM, or does not say which it needs
check_macos_minimum() {
  local bundle=$1 file needs failed=
  for file in "$bundle"/Contents/MacOS/* "$bundle"/Contents/Frameworks/*; do
    # LC_BUILD_VERSION has the version as minos, the older LC_VERSION_MIN_MACOSX as version
    needs=$(otool -l "$file" | awk '
      $1 == "cmd" {command = $2}
      command == "LC_BUILD_VERSION" && $1 == "minos" && !found {print $2; found = 1}
      command == "LC_VERSION_MIN_MACOSX" && $1 == "version" && !found {print $2; found = 1}')
    echo "$(basename "$file") needs macOS ${needs:-(not stated)}"
    if ! awk -v needs="$needs" -v minimum="$MACOS_MINIMUM" 'BEGIN {
      split(needs, n, "."); split(minimum, m, ".")
      exit !(needs != "" && (n[1] + 0 < m[1] + 0 || (n[1] + 0 == m[1] + 0 && n[2] + 0 <= m[2] + 0)))
    }'; then
      echo "$(basename "$file") must run on macOS $MACOS_MINIMUM, the earliest the download is for" >&2
      failed=yes
    fi
  done
  if [ -n "$failed" ]; then
    echo "For OpenSSL, set OPENSSL_PREFIX to one built with MACOSX_DEPLOYMENT_TARGET=$MACOS_MINIMUM" >&2
    exit 1
  fi
}

# The offline user guide, into a download's data folder
copy_user_guide() {
  local data=$1
  if [ -f release/site_offline/index.html ]; then
    cp -R release/site_offline "$data/help"
  else
    echo "No offline user guide in release/site_offline (run docs --offline), so" \
      "the apps' Help menu opens the website" >&2
  fi
}

# The user guide's examples, into a download's data folder with their licence,
# without the fit views, which only the web's drape viewer opens
copy_examples() {
  local data=$1
  cp -R docs/examples "$data/examples"
  find "$data/examples" -name '*.fitview.json' -delete
  cp docs/LICENSE "$data/examples/LICENSE"
}

# The .deb: the programs and data in /usr/lib/opensloper, linked from
# /usr/bin (the programs find their data from their real path), with the menu
# entries, icons and file types under /usr/share, which dpkg's triggers
# register. It needs the Qt6 Pascal bindings bundled (BUNDLE_LIBS), which
# Debian and Ubuntu package only from 2026, and Qt 6 itself from the system.
package_deb() {
  local root=$1 arch=$2 deb=release/stage/deb app size
  case "$arch" in
    x86_64) arch=amd64 ;;
  esac
  if ! command -v dpkg-deb >/dev/null; then
    echo "No dpkg-deb, so no .deb" >&2
    return
  fi
  if [ -z "${BUNDLE_LIBS:-}" ]; then
    echo "No .deb without the Qt6 Pascal bindings in BUNDLE_LIBS" >&2
    return
  fi
  rm -rf "$deb"
  mkdir -p "$deb/DEBIAN" "$deb/usr/lib/opensloper" "$deb/usr/bin" "$deb/usr/share/applications" \
    "$deb/usr/share/icons/hicolor/scalable/apps" "$deb/usr/share/mime/packages" "$deb/usr/share/doc/opensloper"
  for app in opensloper-design opensloper-publish opensloper-measurements opensloper-drape opensloper-cli; do
    cp -p "$root/$app" "$deb/usr/lib/opensloper/"
    ln -s "../lib/opensloper/$app" "$deb/usr/bin/$app"
  done
  cp -R "$root/lib" "$root/data" "$deb/usr/lib/opensloper/"
  cp "$root"/share/applications/*.desktop "$deb/usr/share/applications/"
  cp "$root"/share/icons/*.svg "$deb/usr/share/icons/hicolor/scalable/apps/"
  cp "$root"/share/mime/packages/opensloper.xml "$deb/usr/share/mime/packages/"
  {
    echo "Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/"
    echo "Upstream-Name: OpenSloper"
    echo "Source: https://github.com/opensloper/opensloper"
    echo
    echo "Files: *"
    echo "Copyright: 2026 The OpenSloper authors"
    echo "License: GPL-3.0-or-later"
    echo " On Debian systems the licence is in /usr/share/common-licenses/GPL-3."
  } > "$deb/usr/share/doc/opensloper/copyright"
  gzip -9n < CHANGELOG.md > "$deb/usr/share/doc/opensloper/changelog.gz"
  size=$(du -sk "$deb/usr" | cut -f1)
  # Ubuntu 24.04 and Debian 13 name the Qt 6 libraries with t64
  cat > "$deb/DEBIAN/control" <<EOF
Package: opensloper
Version: $VERSION
Architecture: $arch
Maintainer: The OpenSloper authors <contact@opensloper.com>
Installed-Size: $size
Depends: libc6, libssl3t64 | libssl3, libqt6core6t64 (>= 6.4) | libqt6core6 (>= 6.4), libqt6gui6t64 | libqt6gui6, libqt6widgets6t64 | libqt6widgets6, libqt6printsupport6t64 | libqt6printsupport6, qt6-qpa-plugins
Recommends: libsecret-1-0
Section: graphics
Priority: optional
Homepage: https://github.com/opensloper/opensloper
Description: parametric sewing pattern drafting
 OpenSloper drafts sewing patterns from body measurements and formulas, so
 a pattern redrafts itself for every size. It has four apps: the pattern
 editor, a measurements editor, a publish app that lays out, tiles and
 prints the pieces, and a drape app that places them on a dress form for
 draping in Blender, with opensloper-cli for the command line.
EOF
  dpkg-deb --root-owner-group --build "$deb" "release/dist/opensloper_${VERSION}_$arch.deb" >/dev/null
  echo "release/dist/opensloper_${VERSION}_$arch.deb"
}

# The macOS disk image: the bundle beside a link to Applications to drag it to
package_dmg() {
  local folder=$1 name=$2 try
  ln -s /Applications "$folder/Applications"
  # hdiutil can fail for a moment while macOS still uses the image it makes
  # ("Resource busy"), so it gets three tries, and its errors are shown
  for try in 1 2 3; do
    rm -f "release/dist/$name.dmg"
    if hdiutil create -volname "OpenSloper $VERSION" -srcfolder "$folder" -fs HFS+ -format UDZO \
      "release/dist/$name.dmg"; then
      break
    fi
    if [ "$try" -eq 3 ]; then
      echo "hdiutil could not make release/dist/$name.dmg" >&2
      return 1
    fi
    echo "hdiutil failed (try $try of 3), trying again" >&2
    sleep $((try * 5))
  done
  rm "$folder/Applications"
  echo "release/dist/$name.dmg"
}

# The Windows installer, from the folder the .zip is made of
package_setup() {
  local root=$1 name=$2 iscc="${ISCC:-C:/Program Files (x86)/Inno Setup 6/ISCC.exe}"
  if [ ! -x "$iscc" ] && ! command -v "$iscc" >/dev/null 2>&1; then
    echo "No Inno Setup compiler ($iscc), so no installer" >&2
    return
  fi
  # Git Bash would take the /-options for paths and rewrite them
  MSYS2_ARG_CONV_EXCL='*' "$iscc" /Q "/DAppVersion=$VERSION" "/DSourceDir=$(cygpath -aw "$root")" \
    "/DOutputDir=$(cygpath -aw release/dist)" "/DOutputName=$name-setup" resources/windows/opensloper.iss
  echo "release/dist/$name-setup.exe"
}

cmd_package() {
  if [ $# -gt 0 ]; then
    echo "package takes no arguments" >&2
    exit 2
  fi
  VERSION=$(app_version)
  local apps=(opensloper-design opensloper-publish opensloper-measurements opensloper-drape opensloper-cli)
  local dist=release/dist stage=release/stage arch name root bundle app lib size iconset
  rm -rf "$stage"
  mkdir -p "$dist" "$stage"

  case "$(uname -m)" in
    x86_64 | amd64) arch=x86_64 ;;
    arm64 | aarch64) arch=arm64 ;;
    *) arch=$(uname -m) ;;
  esac

  case "$(uname -s)" in
    Linux)
      name="opensloper-$VERSION-linux-$arch"
      root="$stage/$name"
      mkdir -p "$root/share/applications" "$root/share/icons" "$root/share/mime/packages"
      for app in "${apps[@]}"; do
        cp "release/$app" "$root/"
      done
      strip_programs "${apps[@]/#/$root/}"
      if [ -n "${BUNDLE_LIBS:-}" ]; then
        mkdir -p "$root/lib"
        for lib in $BUNDLE_LIBS; do
          cp -L "$lib" "$root/lib/"
        done
        for app in opensloper-design opensloper-publish opensloper-measurements opensloper-drape; do
          patchelf --set-rpath '$ORIGIN/lib' "$root/$app"
        done
      fi
      cp -R data "$root/data"
      copy_user_guide "$root/data"
      copy_examples "$root/data"
      cp resources/linux/*.desktop "$root/share/applications/"
      cp resources/linux/opensloper.xml "$root/share/mime/packages/"
      # Named as the desktop entries' Icon lines name them
      cp resources/opensloper-design.svg resources/opensloper-publish.svg resources/opensloper-measure.svg resources/opensloper-drape.svg \
        "$root/share/icons/"
      cp LICENSE CHANGELOG.md "$root/"
      write_readme "$root/README.txt" Linux
      tar -C "$stage" -czf "$dist/$name.tar.gz" "$name"
      echo "$dist/$name.tar.gz"
      package_deb "$root" "$arch"
      ;;
    Darwin)
      # One bundle: the design app opens the other two as programs beside it
      name="opensloper-$VERSION-macos-$arch"
      bundle="$stage/$name/OpenSloper.app"
      mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
      for app in "${apps[@]}"; do
        cp "release/$app" "$bundle/Contents/MacOS/"
      done
      # Code signing takes only programs in MacOS, so the data is a resource
      cp -R data "$bundle/Contents/Resources/data"
      copy_user_guide "$bundle/Contents/Resources/data"
      copy_examples "$bundle/Contents/Resources/data"
      fetch_ca_bundle "$bundle/Contents/Resources/data"
      copy_openssl_macos "$bundle"
      check_macos_minimum "$bundle"
      if command -v rsvg-convert >/dev/null && command -v iconutil >/dev/null; then
        iconset="$stage/OpenSloper.iconset"
        mkdir -p "$iconset"
        for size in 16 32 128 256 512; do
          rsvg-convert -w $size -h $size resources/opensloper-design.svg -o "$iconset/icon_${size}x${size}.png"
          rsvg-convert -w $((size * 2)) -h $((size * 2)) resources/opensloper-design.svg \
            -o "$iconset/icon_${size}x${size}@2x.png"
        done
        iconutil -c icns "$iconset" -o "$bundle/Contents/Resources/OpenSloper.icns"
      else
        echo "No rsvg-convert or iconutil, so the bundle has no icon" >&2
      fi
      # No NSPrincipalClass: the LCL then makes its own TCocoaApplication, and
      # naming NSApplication there gives it one without the LCL's methods
      cat > "$bundle/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>OpenSloper</string>
  <key>CFBundleDisplayName</key><string>OpenSloper</string>
  <key>CFBundleIdentifier</key><string>io.github.opensloper.opensloper</string>
  <key>CFBundleExecutable</key><string>opensloper-design</string>
  <key>CFBundleIconFile</key><string>OpenSloper</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>${VERSION%+dev}</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>LSMinimumSystemVersion</key><string>$MACOS_MINIMUM</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleDocumentTypes</key>
  <array>
$(plist_document_type "OpenSloper pattern" pattern)
$(plist_document_type "OpenSloper measurements" measurements)
$(plist_document_type "OpenSloper layout" layout)
$(plist_document_type "OpenSloper drape" drape)
  </array>
  <key>UTExportedTypeDeclarations</key>
  <array>
$(plist_exported_type "OpenSloper pattern" pattern sloper)
$(plist_exported_type "OpenSloper measurements" measurements slm)
$(plist_exported_type "OpenSloper layout" layout slayout)
$(plist_exported_type "OpenSloper drape" drape sdrape)
  </array>
</dict>
</plist>
EOF
      # Apple silicon runs only signed programs; an ad hoc signature is enough
      # to run once the download's quarantine is cleared
      codesign --force --deep --sign - "$bundle"
      cp LICENSE CHANGELOG.md "$stage/$name/"
      write_third_party "$stage/$name" "in OpenSloper.app/Contents/Frameworks"
      write_readme "$stage/$name/README.txt" macOS
      package_dmg "$stage/$name" "$name"
      ;;
    MINGW* | MSYS* | CYGWIN*)
      name="opensloper-$VERSION-windows-$arch"
      root="$stage/$name"
      mkdir -p "$root"
      local programs=()
      for app in "${apps[@]}"; do
        cp "release/$app.exe" "$root/"
        programs+=("$root/$app.exe")
      done
      strip_programs "${programs[@]}"
      cp -R data "$root/data"
      copy_user_guide "$root/data"
      copy_examples "$root/data"
      fetch_ca_bundle "$root/data"
      copy_openssl_windows "$root"
      write_third_party "$root" "libssl-3-x64.dll and libcrypto-3-x64.dll"
      cp LICENSE "$root/LICENSE.txt"
      cp CHANGELOG.md "$root/CHANGELOG.md"
      write_readme "$root/README.txt" Windows
      (cd "$stage" && 7z a -tzip -bso0 "../../$dist/$name.zip" "$name")
      echo "$dist/$name.zip"
      package_setup "$root" "$name"
      ;;
    *)
      echo "No packaging for $(uname -s)" >&2
      exit 1
      ;;
  esac
}

# release: the release notes of a version, by default APP_VERSION: its
# CHANGELOG.md section, without its heading, or when that is missing or empty,
# the subjects of the commits since the previous release's tag (vX.Y.Z), each
# with the issues it closes ("Closes #3").
cmd_release() {
  local version heading section previous count commit subject issues
  version="${1:-$(app_version)}"
  # Between releases the notes so far are the Unreleased section
  heading="$version"
  [[ $version == *+dev ]] && heading=Unreleased

  # From "## VERSION" (perhaps followed by " - date") to the next "## " heading,
  # with the blank lines at either end left out
  section=$(awk -v version="$heading" '
    /^## / {
      if (found) exit
      if ($2 == version) { found = 1; next }
    }
    found { print }
  ' CHANGELOG.md | sed -e '/./,$!d' | sed -e ':a' -e '/^\n*$/{$d;N;ba' -e '}')

  if grep -q '[^[:space:]]' <<< "$section"; then
    printf '%s\n' "$section"
    return
  fi

  # The newest release tag before this version's own, which moves with it
  previous=$(git describe --tags --abbrev=0 --match 'v[0-9]*' --exclude "v$version" HEAD 2>/dev/null || true)
  if [ -z "$previous" ]; then
    echo "The first release of OpenSloper."
    return
  fi

  echo "Changes since ${previous#v}:"
  echo
  count=0
  while IFS= read -r commit; do
    subject=$(git log -1 --format=%s "$commit")
    issues=$(git log -1 --format=%B "$commit" |
      grep -oiE '\b(close[sd]?|fix(e[sd])?|resolve[sd]?) #[0-9]+' | grep -oE '#[0-9]+' |
      sort -u -t'#' -k2n | paste -sd' ' - || true)
    if [ -n "$issues" ]; then
      echo "- $subject (${issues// /, })"
    else
      echo "- $subject"
    fi
    count=$((count + 1))
  done < <(git rev-list --no-merges --reverse "$previous..HEAD")
  [ "$count" -gt 0 ] || echo "- No changes"
}

COMMAND="${1:-}"
[ $# -gt 0 ] && shift
case "$COMMAND" in
  test) cmd_test "$@" ;;
  build) cmd_build "$@" ;;
  web) cmd_web "$@" ;;
  check) cmd_check "$@" ;;
  format) cmd_format "$@" ;;
  coverage) cmd_coverage "$@" ;;
  pr-check) cmd_pr_check "$@" ;;
  docs) cmd_docs "$@" ;;
  devdocs) cmd_devdocs "$@" ;;
  package) cmd_package "$@" ;;
  release) cmd_release "$@" ;;
  version) cmd_version "$@" ;;
  bump) cmd_bump "$@" ;;
  help | -h | --help) usage ;;
  "")
    usage >&2
    exit 2
    ;;
  *)
    echo "Unknown command: $COMMAND" >&2
    usage >&2
    exit 2
    ;;
esac
exit 0

# The standards check, run by "check" with perl -x, which starts at the line below
#!perl
use strict;
use warnings;

my $github = ($ENV{GITHUB_ACTIONS} // '') eq 'true';
my ($errors, $warnings) = (0, 0);

# Units that pull in the LCL (or a GUI library); not allowed below src/ui
my %lcl = map { lc($_) => 1 } qw(
  Forms Graphics Controls Dialogs StdCtrls ExtCtrls ComCtrls Menus ActnList
  ButtonPanel CheckLst Grids Spin Buttons Clipbrd ImgList ExtDlgs Interfaces
  LCLProc LCLType LCLIntf LMessages LResources BGRABitmap BGRABitmapTypes BGRASVG);

# Third-party drawing libraries, built without the LCL, that our own units in a
# thirdparty folder (src/output/thirdparty) may use; every other rule applies there
my %thirdparty = map { lc($_) => 1 } qw(BGRABitmap BGRABitmapTypes BGRASVG);

# Sloper areas each folder may use; folders not listed may use any area
my %allowed = (
  'src/core'     => [qw(Core)],
  'src/document' => [qw(Core Document)],
  'src/editor'   => [qw(Core Document Editor)],
  'src/api'      => [qw(Core Document Editor Output API)],
  'src/output'   => [qw(Core Output)],
  'src/cli'      => [qw(Core Document Output API Net Assistant CLI Docs)],
  'src/docs'     => [qw(Core Editor API CLI Docs)],
  'src/assistant' => [qw(Core Document Output API Net Assistant)],
  'src/net'      => [qw(Core API Net)],
);
my %no_lcl = map { $_ => 1 } qw(src/core src/document src/editor src/api src/output src/cli src/docs src/assistant src/net web/engine web/engine/stubs);

# Units where single-letter names match the maths (coding-standards.md)
my %math = map { $_ => 1 } qw(
  src/core/sloper.core.geometry.pas src/core/sloper.core.geometry3.pas src/core/sloper.core.bezier.pas
  src/core/sloper.core.numeric.pas);

sub report {
  my ($kind, $file, $line, $msg) = @_;
  if ($kind eq 'error') { $errors++ } else { $warnings++ }
  print "$file:$line: $kind: $msg\n";
  print "::${kind} file=${file},line=${line}::${msg}\n" if $github;
}

sub line_of { my ($text, $pos) = @_; return 1 + (substr($text, 0, $pos) =~ tr/\n//) }

# Blank out comments (and strings, when asked), keeping offsets and newlines,
# so later patterns only see code and still report the right line
sub blank {
  my ($tok, $strings) = @_;
  return $tok if $tok =~ /^'/ && !$strings;
  return "'" . (' ' x (length($tok) - 2)) . "'" if $tok =~ /^'/;
  $tok =~ s/[^\n]/ /g;
  return $tok;
}

sub strip {
  my ($text, $strings) = @_;
  $text =~ s!(\{[^}]*\}|\(\*.*?\*\)|//[^\n]*|'(?:[^'\n]|'')*')!blank($1, $strings)!gse;
  return $text;
}

for my $file (@ARGV) {
  open(my $fh, '<', $file) or do { report('error', $file, 1, "cannot read: $!"); next };
  local $/;
  my $raw = <$fh>;
  close $fh;
  my $nocomments = strip($raw, 0);
  my $code = strip($raw, 1);
  (my $dir = $file) =~ s{/[^/]*$}{};
  # A thirdparty folder belongs to its parent's area and layer
  my $in_thirdparty = $dir =~ s{/thirdparty$}{};
  my $is_test = $file =~ m{^tests/};

  # GPL header, then the compiler mode
  my $head = join("\n", grep { defined } (split /\n/, $raw)[0 .. 24]);
  report('error', $file, 1, 'missing the GPLv3 header from documents/gpl-header.txt')
    unless $head =~ /GNU General Public License/ && $head =~ /either version 3/;
  report('error', $file, 1, 'missing {$mode ObjFPC}{$H+}')
    if $file =~ /\.pas$/ && $raw !~ /\{\$mode\s+objfpc\}\s*\{\$H\+\}/i;

  # Unit name matches the file name and folder
  if ($file =~ /\.pas$/ && $code =~ /^\s*unit\s+([\w.]+)\s*;/mi) {
    my $unit = $1;
    (my $base = $file) =~ s{.*/}{};
    report('error', $file, line_of($code, $-[0]), "unit $unit should be in a file named " . lc($unit) . '.pas')
      unless lc($unit) . '.pas' eq $base;
    if ($dir =~ m{/stubs$}) {
      # A stand-in for a unit a build leaves out (web/engine/stubs): it keeps
      # that unit's name, so the unit must exist
      report('error', $file, line_of($code, $-[0]), "unit $unit stands in for no unit under src/")
        unless grep { -e "$_/$base" } glob('src/*'), glob('src/*/thirdparty');
    } else {
      my ($area) = $dir =~ m{^(?:src/)?([^/]+)$};
      report('error', $file, line_of($code, $-[0]), "unit $unit should be named Sloper.<Area>.<Name> for folder $dir")
        unless defined $area && $unit =~ /^Sloper\.\Q$area\E\./i;
    }
  }

  # Uses clauses: layering and Sloper.Core.CodePage first in programs
  my $first_uses = 1;
  my $uses_windows = 0;
  while ($code =~ /\buses\b(.*?);/gsi) {
    my ($list, $at) = ($1, $-[0]);
    my @units = map { s/\s+in\s+.*//sr =~ s/^\s+|\s+$//gr } split /,/, $list;
    if ($file =~ /\.lpr$/ && $first_uses) {
      my ($first) = grep { !/^(cthreads|cmem)$/i } @units;
      report('error', $file, line_of($code, $at), 'Sloper.Core.CodePage must be the first unit in a program\'s uses clause')
        unless defined $first && lc($first) eq 'sloper.core.codepage';
    }
    $first_uses = 0;
    for my $unit (@units) {
      $uses_windows = 1 if lc($unit) eq 'windows';
      report('error', $file, line_of($code, $at), "$dir must not use the LCL unit $unit")
        if $no_lcl{$dir} && $lcl{lc $unit} && !($in_thirdparty && $thirdparty{lc $unit});
      if ($allowed{$dir} && $unit =~ /^Sloper\.(\w+)\./i) {
        my $area = $1;
        report('error', $file, line_of($code, $at), "$dir must not use $unit (allowed: Sloper." .
          join(', Sloper.', @{ $allowed{$dir} }) . ')')
          unless grep { lc($_) eq lc($area) } @{ $allowed{$dir} };
      }
    }
  }

  # FreeAndNil, not .Free or .Destroy on a reference; an indexed or typecast
  # item (Controls[0].Free, TObject(List[Index]).Free) is the documented exception
  while ($code =~ /(?<![\w.)\]])([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)\.(Free|Destroy)\s*;/g) {
    next if substr($code, 0, $-[0]) =~ /\bdestructor\s+$/i;
    report('error', $file, line_of($code, $-[0]), "use FreeAndNil($1), not $1.$2");
  }

  # Assigned(), not comparisons with nil (default values such as "X: T = nil" are fine)
  while ($code =~ /(<>|(?<![:<>])=)\s*nil\b/gi) {
    my $pos = $-[0];
    my $before = substr($code, 0, $pos);
    next if $1 eq '=' && $before =~ /:\s*[\w.]+\s*$/;
    report('error', $file, line_of($code, $pos), 'test references with Assigned(), not a comparison with nil');
  }

  # The Windows unit's GetEnvironmentVariable(PChar, PChar, DWord) hides the
  # SysUtils one where both are used, which only a Windows build reports
  if ($uses_windows) {
    while ($code =~ /(?<![\w.])GetEnvironmentVariable\s*\(/gi) {
      report('error', $file, line_of($code, $-[0]),
        'call SysUtils.GetEnvironmentVariable in a unit that uses Windows, whose own GetEnvironmentVariable hides it');
    }
  }

  # Shortcuts use ssModifier. The one exception is CONTROL_KEY in
  # Sloper.UI.Commands, for the shortcuts the table writes with Ctrl, which
  # are the Control key on macOS too.
  while ($code =~ /\bssCtrl\b/g) {
    my $line = line_of($code, $-[0]);
    next if $file =~ m{(^|/)src/ui/sloper\.ui\.commands\.pas$} && (split /\n/, $code)[$line - 1] =~ /^\s*CONTROL_KEY = ssCtrl;/;
    report('error', $file, $line, 'use ssModifier for shortcuts, not ssCtrl');
  }

  next if $is_test;

  # User-visible text belongs in resourcestring sections
  while ($nocomments =~ /\b(?:ShowMessage|MessageDlg|QuestionDlg|MessageBox)\s*\(\s*'|\b(?:Caption|Hint)\s*:=\s*'[^']*[A-Za-z]{2}/g) {
    report('error', $file, line_of($nocomments, $-[0]), 'user-visible text should be a resourcestring');
  }

  # Descriptive names: single-letter variables, fields and parameters
  next if $math{$file};
  # The whole name list is matched, so a short name after a long one
  # (Centre, Direction, P: TVec2) is found too
  while ($code =~ /(?:^[ \t]*|[(;][ \t]*(?:const |var |out )?)((?:[A-Za-z_]\w*[ \t]*,[ \t]*)*[A-Za-z_]\w*)[ \t]*:(?!=)/mg) {
    my ($names, $pos) = ($1, $-[1]);
    # Coordinates read well as X, Y, Z
    my @short = grep { /^[A-Za-z]$/ && !/^[XYZ]$/i } split /[ \t]*,[ \t]*/, $names;
    next unless @short;
    report('warning', $file, line_of($code, $pos), 'single-letter name (' . join(', ', @short) . '); use a descriptive name');
  }
}

my $checked = scalar @ARGV;
print "Checked $checked files: $errors errors, $warnings warnings.\n";
exit($errors ? 1 : 0);
