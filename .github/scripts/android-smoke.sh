#!/bin/sh
# Test aplikacji na emulatorze z limitem czasu; przy błędzie pokazuje log aplikacji i zostawia zrzut ekranu.
timeout 480 flutter test integration_test/app_smoke_test.dart -d emulator-5554 --reporter expanded && exit 0
code=$?
adb exec-out screencap -p > emulator.png
adb logcat -d -t 4000 | grep -E ' flutter |AndroidRuntime|ActivityManager.*dudenest|ANR|libc    |DEBUG   ' | tail -120
exit $code
