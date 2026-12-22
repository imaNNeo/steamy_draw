#!/bin/bash
# Runs the tour on a device and keeps a picture of the real screen per page.
# tool/tour.sh <ios|android> <device id> <name>
set -uo pipefail
mkdir -p tour
# "flutter test" would print nothing before the end.
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/tour_test.dart -d "$2" 2>&1 | while IFS= read -r line; do
  echo "$line"
  if [[ $line =~ SHOT\ ([a-z0-9-]+) ]]; then
    sleep 1
    file="tour/$3-${BASH_REMATCH[1]}.png"
    if [[ $1 == ios ]]; then
      xcrun simctl io "$2" screenshot "$file" </dev/null >/dev/null 2>&1
    else
      adb -s "$2" exec-out screencap -p </dev/null >"$file"
    fi
  fi
done
exit "${PIPESTATUS[0]}"
