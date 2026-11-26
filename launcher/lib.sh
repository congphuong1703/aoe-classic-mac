#!/bin/bash

aoe_verify_sha256() {
  [ -f "$1" ] || return 1
  local actual
  actual=$(/usr/bin/shasum -a 256 "$1" | cut -d' ' -f1)
  [ "$actual" = "$2" ]
}
