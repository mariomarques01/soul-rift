#!/bin/bash
# Testes em paralelo: regras + robô jogando partidas inteiras. GODOT=caminho do binário
G=${GODOT:-godot}; cd "$(dirname "$0")/.."; T=$(mktemp -d); run(){ n=$1; shift; timeout 200 $G --headless --path . --fixed-fps 60 "$@" > $T/$n.log 2>&1; echo $? > $T/$n.rc; }
run unit res://tests/unit.tscn &
i=0; for g in "crianca sem_rosto" "bruxa ceifador carcereiro" "necromante imitador" "rastejante devorador infernal" "observer bride"; do run hunt-${g%% *} res://tests/hunt.tscn -- $g & done
for a in "${BOTS[@]:-11 full}" "3 close" "5 early" "7 die" "21 full 3" "4 full 1 2" "9 full 4 2" "6 full 1 3" "8 full 4 3" "12 close 2 2" "14 full 2 4" "15 close 4 4"; do i=$((i+1)); run bot$i res://tests/bot.tscn -- $a & done; wait
bad=0; for f in $T/*.log; do n=$(basename $f .log); grep -hE "^(unit|bot|hunt|FALHOU|TRAVOU)" $f | head -12; if [ "$(cat $T/$n.rc)" != 0 ] || grep -q "SCRIPT ERROR" $f; then bad=1; echo "-- $n falhou (rc $(cat $T/$n.rc))"; grep -A4 "SCRIPT ERROR" $f | head -12; fi; done; exit $bad
