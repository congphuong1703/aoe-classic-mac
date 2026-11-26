#!/bin/bash
AOE_TEST_FAILURES=0

assert_eq() {
  if [ "$1" != "$2" ]; then
    echo "  FAIL: $3 (expected [$1], got [$2])"
    AOE_TEST_FAILURES=$((AOE_TEST_FAILURES + 1))
  fi
}

assert_ok() {
  if ! "$@" >/dev/null 2>&1; then
    echo "  FAIL: expected success: $*"
    AOE_TEST_FAILURES=$((AOE_TEST_FAILURES + 1))
  fi
}

assert_fail() {
  if "$@" >/dev/null 2>&1; then
    echo "  FAIL: expected failure: $*"
    AOE_TEST_FAILURES=$((AOE_TEST_FAILURES + 1))
  fi
}

run_tests() {
  local t total=0
  for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
    T=$(mktemp -d)
    if ( cd "$T" && AOE_TEST_FAILURES=0 && $t && exit "$AOE_TEST_FAILURES" ); then
      echo "ok   $t"
    else
      echo "FAIL $t"
      total=$((total + 1))
    fi
    rm -rf "$T"
  done
  return "$total"
}
