c mode=desktop 1; for i in $(seq 40); do echo "- [ ] Eintrag $i #Tag$((i%3))"; done >> $F; sleep 2.5; q state
c toggleside 1; g panel 1-lang; c scroll=400; g panel 2-geblaettert; c "quick=Test heute"; c done=2 1; g panel 3-undo
c "filter=#tag1"; g panel 4-filter
