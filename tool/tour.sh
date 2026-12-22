#!/bin/bash
# Runs the tour on a device and keeps a picture of the real screen per page.
# tool/tour.sh <ios|android> <device id> <name>
set -uo pipefail
mkdir -p tour

# Takes a picture for every "SHOT" that comes in.
take_pictures() {
  while IFS= read -r line; do
    [[ $line =~ SHOT\ ([a-z0-9-]+) ]] || continue
    sleep 1
    file="tour/$2-${BASH_REMATCH[1]}.png"
    if [[ $1 == ios ]]; then
      xcrun simctl io "$3" screenshot "$file" </dev/null >/dev/null 2>&1
    else
      adb -s "$3" exec-out screencap -p </dev/null >"$file"
    fi
  done
}

# What the app prints does not reach the output of "flutter drive" on iOS, and
# that of "flutter test" only at the end. So this listens to the device.
if [[ $1 == ios ]]; then
  xcrun simctl spawn "$2" log stream --style compact \
    --predicate 'eventMessage CONTAINS "SHOT "' > >(take_pictures "$1" "$3" "$2") &
else
  adb -s "$2" logcat -c
  adb -s "$2" logcat -s flutter > >(take_pictures "$1" "$3" "$2") &
fi
log=$!
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/tour_test.dart -d "$2"
result=$?
kill "$log"
exit "$result"
