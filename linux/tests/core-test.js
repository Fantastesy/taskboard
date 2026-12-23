// Tests fuer den JS-Kern (linux/kde/package/contents/code/todo.js) mit Node:
//   node linux/tests/core-test.js [pfad/zu/Todo.md]
// Die Datei wird nur gelesen, nie geschrieben.
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const src = fs.readFileSync(path.join(__dirname, '../kde/package/contents/code/todo.js'), 'utf8').replace(/^\.pragma library/, '');
const Core = {};
vm.createContext(Core);
vm.runInContext(src, Core);

let failed = 0;
function eq(name, got, want) {
    const ok = JSON.stringify(got) === JSON.stringify(want);
    if (!ok) failed++;
    console.log((ok ? 'ok   ' : 'FAIL ') + name + (ok ? '' : `\n     erwartet: ${JSON.stringify(want)}\n     bekommen: ${JSON.stringify(got)}`));
}

const NOW = new Date(2026, 10, 1, 14, 30); // So, 01.11.2026 14:30

// Datum / Regeln
eq('nextDate taeglich', Core.iso(Core.nextDate(Core.fromIso('2026-11-01'), 'täglich', NOW)), '2026-11-02');
eq('nextDate werktags (Fr->Mo)', Core.iso(Core.nextDate(Core.fromIso('2026-11-06'), 'werktags', NOW)), '2026-11-09');
eq('nextDate Mo,Mi,Fr ab So', Core.iso(Core.nextDate(Core.fromIso('2026-11-01'), 'Mo,Mi,Fr', NOW)), '2026-11-02');
eq('nextDate alle 2 Wochen', Core.iso(Core.nextDate(Core.fromIso('2026-11-01'), 'alle 2 Wochen', NOW)), '2026-11-15');
eq('nextDate monatlich', Core.iso(Core.nextDate(Core.fromIso('2026-10-15'), 'monatlich', NOW)), '2026-11-15');
eq('nextDate jaehrlich alt -> naechstes in Zukunft', Core.iso(Core.nextDate(Core.fromIso('2020-03-01'), 'jährlich', NOW)), '2027-03-01');
eq('ruleOf alle 2 Wochen', Core.ruleOf('Müll 🔁 alle 2 Wochen ⏰ 07:00 📅 2026-11-03'), 'alle 2 Wochen');
eq('timeOf', Core.timeOf('x ⏰ 7:05'), { h: 7, m: 5 });
eq('stripDue', Core.stripDue('Müll 🔁 alle 2 Wochen ⏰ 07:00 📅 2026-11-03'), 'Müll');
eq('taskText', Core.taskText('Lesen [[Buch|Das Buch]] https://www.example.com/a ➕ 2026-11-01'), 'Lesen Das Buch example.com ↗');
eq('convertDates', Core.convertDates('Steuer @fr @15:00', NOW), 'Steuer ⏰ 15:00 📅 2026-11-06'.replace('⏰ 15:00 📅 2026-11-06', '📅 2026-11-06 ⏰ 15:00'));
eq('dueLabel heute vorbei', Core.dueLabel(Core.fromIso('2026-11-01'), false, { h: 9, m: 0 }, NOW), { label: 'heute 09:00', state: 'over' });
eq('dueLabel morgen', Core.dueLabel(Core.fromIso('2026-11-02'), false, null, NOW), { label: 'morgen', state: 'due' });
eq('dueLabel mit Jahr, wenn weit weg', [Core.dueLabel(Core.fromIso('2028-04-01'), false, null, NOW).label, Core.dueLabel(Core.fromIso('2027-01-18'), false, null, NOW).label], ['01.04.2028', '18.01.']);
eq('summary', Core.summary({ date: '2026-11-04', time: '15:00', rule: 'wöchentlich' }, NOW), 'Jeden Mittwoch, ab 04.11. um 15:00 – mit Erinnerung.');

// Base64/UTF-8 Rundreise mit Emojis und Umlauten
const sample = '- [ ] Grüße 🔁 täglich 📅 2026-11-01 ✅ ➕\r\n';
eq('base64 Rundreise', Core.fromBase64(Core.toBase64(sample)), sample);
eq('base64 wie Node', Core.toBase64(sample), Buffer.from(sample, 'utf8').toString('base64'));

// Parse / Aendern / Speichern
const file = '# Todo\n\n- [ ] B ohne Datum ➕ 2026-10-01\n- [ ] A morgen 📅 2026-11-02\n    - [ ] Teil 1\n    - Notiz https://x.de\n- [x] erledigt ✅ 2026-10-30\n- [x] Gießen 🔁 täglich 📅 2026-10-31 ✅ 2026-11-01\n';
let m = Core.parse(file);
eq('Sortierung (seit 1.3.0: Reihenfolge der Datei, erledigte unten)', m.display.map(t => Core.taskText(t.text)), ['B ohne Datum', 'A morgen', 'erledigt', 'Gießen']);
eq('Zaehler', [m.openCount, m.doneCount], [2, 2]);
eq('Unteraufgaben/Notizen', [m.display[1].subs.length, m.display[1].notes], [1, ['Notiz https://x.de']]);
eq('Rundreise unveraendert', Core.serialize(m), file);

const roll = Core.rollRecurring(m, NOW);
eq('Wiederholung Archiv-Kopie', roll.blocks, [['- [x] Gießen 📅 2026-10-31 ✅ 2026-11-01']]);
Core.applyChanges(m, roll.changes);
eq('Wiederholung neu offen (wie todo.lua: naechster Termin ab heute)', m.lines[7], '- [ ] Gießen 🔁 täglich 📅 2026-11-01');

m = Core.parse(file);
Core.flip(m, m.display[0].line, NOW);
eq('abhaken', m.lines[2], '- [x] B ohne Datum ➕ 2026-10-01 ✅ 2026-11-01');
m = Core.parse(Core.serialize(m));
const cl = Core.cleanup(m, NOW);
eq('Archivieren Bloecke', cl.blocks.length, 3);
Core.removeLines(m, cl.remove);
eq('nach Archivieren', Core.serialize(m), '# Todo\n\n- [ ] A morgen 📅 2026-11-02\n    - [ ] Teil 1\n    - Notiz https://x.de\n');

m = Core.parse(file);
Core.addTask(m, { title: 'Neu', date: '', time: '15:00', rule: '', notes: ['n1'] }, NOW);
eq('neuer Punkt mit Datum: nach Faelligkeit einsortiert', m.lines.slice(3, 5), ['- [ ] Neu ⏰ 15:00 📅 2026-11-01 ➕ 2026-11-01', '    - n1']);

m = Core.parse(file);
const t = m.display[1];
Core.editTask(m, t, { title: 'A geaendert', date: '2026-11-05', time: '', rule: 'Mo,Mi', notes: ['neu'] });
eq('bearbeiten behaelt Unteraufgaben', m.lines.slice(2, 5), ['- [ ] A geaendert 🔁 Mo,Mi 📅 2026-11-05', '    - [ ] Teil 1', '    - neu']);

eq('Archiv neu', Core.appendArchive('', [['- [x] a']], NOW).split('\n').slice(-4), ['## November 2026', '', '- [x] a', '']);

const st = { notified: {}, snoozed: {} };
m = Core.parse('- [ ] Anruf ⏰ 14:00 📅 2026-11-01\n- [ ] Später ⏰ 18:00 📅 2026-11-01\n');
eq('Erinnerung faellig', Core.dueReminders(m, st, NOW).map(r => r.title), ['Anruf']);
eq('Erinnerung nur einmal', Core.dueReminders(m, st, NOW).length, 0);

eq('linkOf Pfad', Core.linkOf('/home/user/Dokumente/a b.pdf'), 'file:///home/user/Dokumente/a%20b.pdf');
eq('linkOf Wiki', Core.linkOf('siehe [[Rainmeter Todo-Skin]]', 'Vault'), 'obsidian://open?vault=Vault&file=Rainmeter%20Todo-Skin');

// Google-Kennung "%%tb:<id>%%" (Abgleich): unsichtbar, bleibt erhalten, kommt nicht ins Archiv
const gf = '- [ ] Müll 🔁 täglich %%tb:abc_1-2%%\n- [ ] Post #arbeit ➕ 2026-10-01 %%tb:X9%%\n    - [ ] Marke %%tb:S1%%\n    - Notiz\n- [x] Alt ✅ 2026-10-31 %%tb:D1%%\n';
let gm = Core.parse(gf);
eq('Kennung unsichtbar', gm.display.map(t => Core.taskText(t.text)), ['Müll', 'Post', 'Alt']);
eq('Regel direkt vor der Kennung', Core.ruleOf(gm.display[0].text), 'täglich');
eq('Formular ohne Kennung', [Core.formOf(gm.display[0]).title, Core.formOf(gm.display[0]).rule], ['Müll', 'täglich']);
eq('Unteraufgabe im Eingabefeld ohne Kennung', Core.childInput(gm, gm.display[1].subs[0].line), 'Marke');
Core.flip(gm, gm.display[1].line, NOW);
eq('abhaken behaelt Kennung', gm.lines[1], '- [x] Post #arbeit ➕ 2026-10-01 %%tb:X9%% ✅ 2026-11-01');
gm = Core.parse(gf);
Core.editTask(gm, gm.display[1], { title: 'Post neu', date: '', time: '', rule: '', notes: ['Notiz'], tags: ['arbeit'] });
eq('bearbeiten behaelt Kennung', gm.lines[1], '- [ ] Post neu #arbeit ➕ 2026-10-01 %%tb:X9%%');
gm = Core.parse(gf);
Core.editChild(gm, gm.display[1].subs[0].line, 'Marke kaufen', NOW);
eq('Unteraufgabe bearbeiten behaelt Kennung', gm.lines[2], '    - [ ] Marke kaufen %%tb:S1%%');
gm = Core.parse(gf);
eq('Zeile wiederfinden, auch wenn die Kennung dazugekommen ist', !!Core.findTask(gm, 0, '- [ ] Müll 🔁 täglich'), true);
eq('Archiv ohne Kennung', Core.blockOf(gm, gm.display[1], 'x', NOW), ['- [ ] Post #arbeit ➕ 2026-10-01 ✅ 2026-11-01', '    - [ ] Marke', '    - Notiz']);
eq('Erledigte archivieren ohne Kennung', Core.cleanup(gm, NOW).blocks, [['- [x] Alt ✅ 2026-10-31']]);
const rg = Core.parse('- [x] Müll 🔁 täglich 📅 2026-10-31 ✅ 2026-11-01 %%tb:abc%%\n');
const rr = Core.rollRecurring(rg, NOW);
eq('Wiederholung: Archiv ohne Kennung', rr.blocks, [['- [x] Müll 📅 2026-10-31 ✅ 2026-11-01']]);
Core.applyChanges(rg, rr.changes);
eq('Wiederholung: Zeile behaelt Kennung', rg.lines[0], '- [ ] Müll 🔁 täglich 📅 2026-11-01 %%tb:abc%%');
const rs = { notified: {}, snoozed: {} };
Core.dueReminders(Core.parse('- [ ] Anruf ⏰ 14:00 📅 2026-11-01\n'), rs, NOW);
eq('Erinnerung nicht doppelt, wenn die Kennung dazukommt', Core.dueReminders(Core.parse('- [ ] Anruf ⏰ 14:00 📅 2026-11-01 %%tb:abc%%\n'), rs, NOW).length, 0);


// ---------- Schnell-Eingabe (NOW = So, 01.11.2026) ----------
const qp = (s, now) => { const f = Core.quickParse(s, now || NOW); return [f.title, f.date, f.time, f.rule, f.tags.join(',')]; };
[
    ['Zahnarzt morgen 15 Uhr #privat', ['Zahnarzt', '2026-11-02', '15:00', '', 'privat']],
    ['Milch kaufen', ['Milch kaufen', '', '', '', '']],
    ['Mathe lernen am Freitag um 16:30', ['Mathe lernen', '2026-11-06', '16:30', '', '']],
    ['Oma anrufen Sonntag', ['Oma anrufen', '2026-11-01', '', '', '']],
    ['Oma anrufen nächsten Sonntag', ['Oma anrufen', '2026-11-08', '', '', '']],
    ['Geschenk 24.12.', ['Geschenk', '2026-12-24', '', '', '']],
    ['TÜV am 3.2.', ['TÜV', '2027-02-03', '', '', '']],
    ['Tarif 01.04.2028', ['Tarif', '2028-04-01', '', '', '']],
    ['Unsinn 31.02.', ['Unsinn 31.02.', '', '', '', '']],
    ['Müll jeden Dienstag 7 Uhr', ['Müll', '2026-11-03', '07:00', 'Di', '']],
    ['Blumen alle 3 Tage', ['Blumen', '2026-11-01', '', 'alle 3 Tage', '']],
    ['Tabletten jeden Tag um 8', ['Tabletten', '2026-11-01', '08:00', 'täglich', '']],
    ['Abgabe in 2 Wochen', ['Abgabe', '2026-11-15', '', '', '']],
    ['Anruf übermorgen, 9.15 Uhr', ['Anruf', '2026-11-03', '09:15', '', '']],
    ['Guten Morgen sagen', ['Guten Morgen sagen', '', '', '', '']],
    ['Training 15 bis 17 Uhr', ['Training 15 bis 17 Uhr', '', '', '', '']],
    ['Film "Morgen 15 Uhr" schauen heute', ['Film "Morgen 15 Uhr" schauen', '2026-11-01', '', '', '']],
    ['Update 24.12 testen', ['Update 24.12 testen', '', '', '', '']],
    ['um 25 Uhr', ['um 25 Uhr', '', '', '', '']],
    ['morgen', ['morgen', '', '', '', '']],
    ['Morgenmantel waschen', ['Morgenmantel waschen', '', '', '', '']],
    ['', ['', '', '', '', '']],
].forEach(([s, want]) => eq('Schnell-Eingabe: ' + s, qp(s), want));
eq('in 1 Monat ab 31.01.', qp('X in einem Monat', new Date(2027, 0, 31, 9))[1], '2027-02-28');
eq('Vorschau', Core.quickInfo(Core.quickParse('Zahnarzt morgen 15 Uhr #privat', NOW), NOW), 'morgen · 15:00 Uhr · #privat');
m = Core.parse('# Todo\n');
Core.addTask(m, Core.quickParse('Müll jeden Dienstag 7 Uhr #haus', NOW), NOW);
eq('Schnell-Eingabe in der Datei', m.lines.filter(l => /\[ \]/.test(l)), ['- [ ] Müll #haus 🔁 Di ⏰ 07:00 📅 2026-11-03 ➕ 2026-11-01']);

// ---------- Filter ----------
m = Core.parse('- [ ] a 📅 2026-10-30 #Schule\n- [ ] b 📅 2026-11-01\n- [ ] c 📅 2026-11-02 #schule\n- [x] d #alt\n');
eq('Filterzeile', Core.filtersOf(m, NOW).map(f => f.label + f.count), ['Alle3', 'Heute2', 'Schule2']);
eq('Filter Heute (auch ueberfaellig)', m.display.filter(t => Core.matchesFilter(t, 'today', NOW)).length, 2);
eq('Filter Tag', m.display.filter(t => Core.matchesFilter(t, '#schule', NOW)).length, 2);
eq('angelegter leerer Filter bleibt stehen', Core.filtersOf(m, NOW, ['Einkauf', 'schule']).map(f => f.label + f.count), ['Alle3', 'Heute2', 'Einkauf0', 'schule2']);
eq('vorkommende Filter', Core.usedFilters(m), ['Schule', 'alt']);
m = Core.parse('- [ ] a #Schule 📅 2026-10-30 %%tb:A%%\n- [ ] #schule b #Schulhof\n    - Notiz #schule\n');
eq('Filter loeschen: Eintraege bleiben', [Core.dropFilter(m, 'schule'), m.lines.slice(0, 3), Core.dropFilter(m, 'schule')], [true, ['- [ ] a 📅 2026-10-30 %%tb:A%%', '- [ ] b #Schulhof', '    - Notiz #schule'], false]);

m = Core.parse('- [ ] a [[X]] 🔁 täglich ⏰ 08:00 📅 2026-11-01 ➕ 2026-10-01 %%tb:A%%\n    - Notiz\n');
const vorher = Core.serialize(m);
Core.toggleFilter(m, m.display[0], 'Schule');
eq('Filter per Klick dazu', m.lines[0], '- [ ] a [[X]] #Schule 🔁 täglich ⏰ 08:00 📅 2026-11-01 ➕ 2026-10-01 %%tb:A%%');
m = Core.parse(Core.serialize(m)); Core.toggleFilter(m, m.display[0], 'schule');
eq('Filter per Klick wieder weg', Core.serialize(m), vorher);

// ---------- Rueckgaengig, grosse Dateien ----------
eq('Rueckgaengig: geloeschte Zeile ohne alte Kennung', Core.undoContent('- [ ] a %%tb:A1%%\n- [ ] b %%tb:B1%%\n', '- [ ] a %%tb:A1%%\n'), '- [ ] a %%tb:A1%%\n- [ ] b\n');
const big = Core.toBase64('Grüße 🔁\n'.repeat(20000)), parts = Core.chunks(big, 60000);
eq('Stuecke: vollstaendig, jedes fuer sich gueltig', [parts.length > 3, parts.join('') === big, Buffer.concat(parts.map(p => Buffer.from(p, 'base64'))).toString() === 'Grüße 🔁\n'.repeat(20000)], [true, true, true]);
eq('Stuecke: leere Datei', Core.chunks('', 60000), ['']);

// echte Datei (nur lesen)
const real = process.argv[2];
if (real && fs.existsSync(real)) {
    const c = fs.readFileSync(real, 'utf8');
    const rm = Core.parse(c);
    eq('echte Todo.md: Rundreise unveraendert', Core.serialize(rm) === c, true);
    console.log(`     ${rm.openCount} offen, ${rm.doneCount} erledigt:`);
    rm.display.forEach(t => {
        const d = Core.dueOf(t.text);
        const lab = d ? Core.dueLabel(d, t.done, Core.timeOf(t.text)).label : '';
        console.log(`       [${t.done ? 'x' : ' '}] ${Core.taskText(t.text)}${lab ? '  (' + lab + ')' : ''}${t.subs.length ? '  ' + t.subs.filter(s => s.done).length + '/' + t.subs.length : ''}${t.notes.length ? '  📎' + t.notes.length : ''}`);
    });
}
console.log(failed ? `\n${failed} Test(s) fehlgeschlagen` : '\nAlle Tests bestanden');
process.exit(failed ? 1 : 0);
