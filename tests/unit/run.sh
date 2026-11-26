#!/bin/bash
cd "$(dirname "$0")" || exit 1
status=0
for f in test_*.sh; do
  echo "# $f"
  /bin/bash "$f" || status=1
done
[ "$status" -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$status"
