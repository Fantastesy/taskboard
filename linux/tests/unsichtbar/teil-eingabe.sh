c mode=desktop 1
q state; g list 1-start
c "quick=Zahnarzt morgen 15 Uhr #Privat"; ok "Schnell-Eingabe" 'grep -q "Zahnarzt #Privat ⏰ 15:00 📅 $(date -d tomorrow +%F)" $F'
c "filter=#schule"; q state; g list 3-filter
c "quick=Vokabeln am Freitag"; ok "im Tag-Filter angelegt" 'grep -q "Vokabeln #Schule 📅" $F'
c "filter="; q rows; c fold=4; c "quicktype=Müll jeden Dienstag um 7 #Privat"; g list 4-eingabe
c "quicktype="; c style=glass; g list 5-glas
c "tags=Schule:blau,Privat:pink"; c done=0 1; c undo 1; g list 6-tags
c quickmore="Film übermorgen 19:45 #Privat" 1; g form 7-form
