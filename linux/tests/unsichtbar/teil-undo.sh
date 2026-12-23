c mode=desktop 1
c done=3; ok "abhaken" '! cmp -s $F $HOME/vor && grep -q "x\] Test Mathe" $F'; q state
c undo; ok "undo abhaken" 'cmp $F $HOME/vor'
c done=0 1.5; ok "Wiederholung weiter + Archiv" 'grep -q "x\] Training" $A && ! cmp -s $F $HOME/vor'; q state
c undo 1.5; ok "undo Wiederholung" 'cmp $F $HOME/vor && ! grep -q Training $A'
c delete=2 1; ok "loeschen" '! grep -q Referat $F && grep -q Referat $A'
c undo 1.5; ok "undo loeschen (nur Kennung weg)" 'sed "s/ %%tb:BBB2%%//" $HOME/vor | cmp - $F && ! grep -q Referat $A'
c delete=0 1; echo "- [ ] fremd" >> $F; c undo 1; ok "fremde Aenderung bleibt" 'grep -q fremd $F && ! grep -q "Training" $F'; q state
c toggleside 1; c done=1 1; X=$(q state); ok "Rueckgaengig-Knopf sichtbar" '[[ "$X" == *"undo:true archivieren:false"* ]]'
c undo 1; c done=1 1; sleep 12.5; X=$(q state); ok "nach 12 s: Erledigte archivieren sichtbar" '[[ "$X" == *"undo:false archivieren:true"* ]]'; g panel 1-archiv
