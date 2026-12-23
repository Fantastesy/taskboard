python3 -c "print('# Todo-Archiv\n\n## Dezember 2026\n\n'+'- [x] Grüße 🔁 alter Eintrag\n'*9000)" > $A; cp $A $HOME/avor
c done=3 1; c cleanup 2; ok "300-KB-Archiv geschrieben" 'grep -q "Test Mathe" $A && [ $(stat -c %s $A) -gt $(stat -c %s $HOME/avor) ] && ! grep -q Klausur $F'
c undo 2; ok "undo grosses Archiv" 'cmp $A $HOME/avor'
c mode=desktop; c toggleside 1; q state; g panel 8-seite; c toggleside 1; q state
c mode=sidebar; c toggleside 1; q state; c toggleside 1; q state
c settings 1; g settings 9-einst
