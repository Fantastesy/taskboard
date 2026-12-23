#!/bin/bash
# Aufruf: bash linux/tests/unsichtbar/lauf.sh undo|eingabe|gross|lang|filter  (gleichzeitig startbar, je etwa 20 s, ohne den echten Desktop)
N=$1; H="$(cd "$(dirname "$0")" && pwd)"; R="$(cd "$H/../../.." && pwd)"; S="${TMPDIR:-/tmp}"; T="$(mktemp -d "$S/tb-$N-XXXX")"; echo "Ordner: $T"
mkdir -p $T/run $T/v/.obsidian $T/.config/taskboard $T/.local/share/plasma/plasmoids $T/.local/share/taskboard; chmod 700 $T/run
P=$T/.local/share/plasma/plasmoids/io.github.fantastesy.taskboard; cp -r $R/linux/kde/package $P
# nur in der Testkopie: eigene Befehlsdatei je Teil, schnellere Abfrage
sed -i "s#/tmp/taskboard-#$T/tb-#g; s/interval: 1500; running: root.testCmds/interval: 150; running: root.testCmds/" $P/contents/ui/main.qml
echo 2.3.0-test > $T/.local/share/taskboard/version.txt
printf 'VAULT=%s\nVAULT_NAME=v\nTODO_FILE=%s\nARCHIVE_FILE=%s\n' $T/v $T/v/Todo.md $T/v/Todo-Archiv.md > $T/.config/taskboard/config
D=$(date +%F); Y=$(date -d yesterday +%F)
cat > $T/v/Todo.md <<E
# Todo

- [ ] Training 🔁 wöchentlich ⏰ 16:30 📅 $Y ➕ 2026-11-09 %%tb:AAA1%%
- [ ] Kino #Privat 📅 $D ➕ 2026-12-01
- [ ] Referat: Buch lesen #Schule ➕ 2026-11-30 %%tb:BBB2%%
    - [x] Kapitel 1 ✅ 2026-12-20
    - [ ] Kapitel 2
    - [ ] Kapitel 3
    - Text im Vault
- [ ] Test Mathe #Schule
E
export HOME=$T XDG_CONFIG_HOME=$T/.config XDG_DATA_HOME=$T/.local/share XDG_CACHE_HOME=$T/.cache XDG_RUNTIME_DIR=$T/run QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 LANG=de_DE.UTF-8
unset WAYLAND_DISPLAY DISPLAY
touch $T/tb-test.enable
cat > $T/in.sh <<'E'
F=$HOME/v/Todo.md; A=$HOME/v/Todo-Archiv.md; O=$HOME/tb-test.out; C=$HOME/tb-test.cmd
plasmawindowed io.github.fantastesy.taskboard > $HOME/widget.log 2>&1 &
c(){ rm -f $O; printf '%s\n' "$1" > $C.n; mv $C.n $C; for _k in $(seq 60); do [ -e $C ] || break; sleep .1; done; sleep ${2:-.7}; }
q(){ c "$1" .1; for _k in $(seq 40); do [ -s $O ] && break; sleep .1; done; cat $O; echo; }
g(){ rm -f $HOME/tb-$1.png; c "grab=$1" .1; for _k in $(seq 40); do [ -s $HOME/tb-$1.png ] && break; sleep .1; done; sleep .3; cp $HOME/tb-$1.png $HOME/$2.png; }
ok(){ if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fi; }
bereit=0; for _k in $(seq 100); do grep -q 'error when loading' $HOME/widget.log && { grep 'error when loading' $HOME/widget.log; exit; }
  printf 'state\n' > $C; sleep .2; grep -q 'rows=4' $O 2>/dev/null && { bereit=1; break; }; done
[ $bereit = 1 ] || { echo "FAIL laedt nicht"; tail -5 $HOME/widget.log; exit; }
sleep 1; cp $F $HOME/vor
. $HOME/teil.sh
echo "Meldungen:"; grep -E 'taskboard.*(qml|js):' $HOME/widget.log | sort | uniq -c | head -15
E
cp $H/teil-$N.sh $T/teil.sh
timeout 75 dbus-run-session kwin_wayland --virtual --width 1500 --height 1300 --no-lockscreen --exit-with-session "bash $T/in.sh" 2>$T/kwin.log
