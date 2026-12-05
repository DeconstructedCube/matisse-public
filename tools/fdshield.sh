#!/system/bin/sh
# fdshield.sh — Reserve low file descriptors (3..60) with the target KO file
# so that preload.so's internal pipe/clone setup does not close the pre-opened KO fd.
KO="${KO_PATH:-/data/local/tmp/kernelsu_gki209.ko}"
if [ -r "$KO" ]; then
  exec 3<"$KO"  4<"$KO"  5<"$KO"  6<"$KO"  7<"$KO"  8<"$KO"  9<"$KO"  10<"$KO"
  exec 11<"$KO" 12<"$KO" 13<"$KO" 14<"$KO" 15<"$KO" 16<"$KO" 17<"$KO" 18<"$KO"
  exec 19<"$KO" 20<"$KO" 21<"$KO" 22<"$KO" 23<"$KO" 24<"$KO" 25<"$KO" 26<"$KO"
  exec 27<"$KO" 28<"$KO" 29<"$KO" 30<"$KO" 31<"$KO" 32<"$KO" 33<"$KO" 34<"$KO"
  exec 35<"$KO" 36<"$KO" 37<"$KO" 38<"$KO" 39<"$KO" 40<"$KO" 41<"$KO" 42<"$KO"
  exec 43<"$KO" 44<"$KO" 45<"$KO" 46<"$KO" 47<"$KO" 48<"$KO" 49<"$KO" 50<"$KO"
  exec 51<"$KO" 52<"$KO" 53<"$KO" 54<"$KO" 55<"$KO" 56<"$KO" 57<"$KO" 58<"$KO"
  exec 59<"$KO" 60<"$KO"
fi
exec "$@"
