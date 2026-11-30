#!/usr/bin/env bash
# Every UI test class must either run in one of the CI shards or be listed as one CI does not run.
# A class that is in neither list would silently never run. Both lists live in .github/workflows/ci.yml
# as `PersonalKakeiboUITests/<Class>`; this script compares them with the classes under Tests/UITests.
set -euo pipefail
cd "$(dirname "$0")/.."

classes=$(grep -hoE '^(final )?class [A-Za-z0-9_]+: XCTestCase' Tests/UITests/*.swift \
  | sed -E 's/^(final )?class ([A-Za-z0-9_]+):.*/\2/' | sort -u)
listed=$(grep -oE 'PersonalKakeiboUITests/[A-Za-z0-9_]+' .github/workflows/ci.yml | sed 's#.*/##' | sort -u)

status=0
missing=$(comm -23 <(echo "$classes") <(echo "$listed"))
if [ -n "$missing" ]; then
  echo "::error::These UI test classes are in no CI shard and not in the not-run list of ci.yml:"
  echo "$missing"
  status=1
fi
unknown=$(comm -13 <(echo "$classes") <(echo "$listed"))
if [ -n "$unknown" ]; then
  echo "::error::ci.yml names UI test classes that do not exist under Tests/UITests:"
  echo "$unknown"
  status=1
fi
[ $status -eq 0 ] && echo "All UI test classes are accounted for: $(echo "$classes" | wc -l | tr -d ' ') classes."
exit $status
