#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/assert.sh"
. "$HERE/../../launcher/lib.sh"

test_verify_sha256_match() {
  printf 'aoe' > f
  local h; h=$(/usr/bin/shasum -a 256 f | cut -d' ' -f1)
  assert_ok aoe_verify_sha256 f "$h"
}

test_verify_sha256_mismatch() {
  printf 'aoe' > f
  assert_fail aoe_verify_sha256 f 0000000000000000000000000000000000000000000000000000000000000000
}

test_verify_sha256_missing_file() {
  assert_fail aoe_verify_sha256 nope 0000
}

run_tests
