# Jurnal de antrenamente

*[English](README.md) · Română*

Aplicație Android care ține evidența prezenței la antrenamentele de aikido, în loc de un tabel Excel completat manual. În fiecare seară de antrenament, telefonul te întreabă dacă ai fost, iar răspunsul rămâne salvat într-un calendar cu statistici.

Ideea din spate, indiferent de sport: **să-ți amintească ea, proactiv, și să țină evidența în calendar**, ca să te organizezi mai ușor. Aikido luni, miercuri și vineri e configurația actuală.

Scrisă cu ajutorul AI (Claude), pornind de la cerințele autorului.

## Două versiuni

| | Android (stabilă) | Versiunea nouă (în teste) |
|---|---|---|
| Telefoane | Android | Android și iPhone |
| Cod | acest branch, Kotlin | [branch-ul `flutter`](https://github.com/CristianVita/training-tracker/tree/flutter/flutter), Flutter |
| Descărcare | release-ul marcat **Latest** | doar iPhone: [release de test](https://github.com/CristianVita/training-tracker/releases/tag/ios-test-3); pentru Android încă nu |

Pagina asta descrie aplicația Android stabilă. În versiunea nouă poți în plus:

- **să-ți alegi zilele și orele de antrenament**, de la o dată aleasă de tine, fără să se rescrie trecutul;
- să răspunzi la „Mai mergi la antrenament?” și din aplicație, nu doar din notificare.

**iPhone:** se instalează gratuit cu SideStore, după [ghidul pas cu pas](https://github.com/CristianVita/training-tracker/blob/flutter/flutter/IOS.ro.md). N-a fost încă încercată pe un iPhone real și nu are copie automată.

## Ce face

- **Te întreabă, nu trebuie să-ți amintești tu.** După ora antrenamentului, primești o notificare cu două butoane, **Am fost** și **N-am fost**, la care răspunzi direct, fără să deschizi aplicația.
- **Nu uită nimic.** Dacă o zi rămâne fără răspuns, aplicația o ține minte și te întreabă din nou a doua zi, până răspunzi.
- **Ține cont de stagii și examene**, care pot cădea în orice zi, nu doar în zilele obișnuite de antrenament.
- **Stă liniștită cât ești în vacanță.** Marchezi o dată un interval de zile și nu mai ești întrebat despre ele, nici măcar mai târziu. Întrebările reîncep la următorul antrenament de după.
- **Arată un calendar colorat**, cu verde pentru prezență, roșu pentru absență, gri pentru „nu s-a ținut”, auriu pentru examene și albastru pentru vacanță.
- **Se uită în calendarul tău**, dacă vrei: când ai alt eveniment în timpul antrenamentului, te întreabă cu o oră înainte dacă mai mergi.
- **Calculează statistici** pe lună și pe an: câte antrenamente ai făcut din câte au fost programate, trecute și viitoare.
- **Face singură o copie de siguranță**, o dată pe săptămână, într-un fișier pe care-l alegi tu, de exemplu pe Google Drive.

## Cum funcționează, pas cu pas

### Programul de antrenament

Aplicația presupune antrenamente **luni, miercuri și vineri**. Zilele astea sunt fixate în cod, nu se schimbă din aplicație; dacă dojo-ul tău are alt program, codul trebuie modificat.

### Întrebarea zilnică

În fiecare zi de antrenament, la o oră pe care o alegi din Setări (implicit 21:00), aplicația verifică dacă mai există zile fără răspuns:

- **Ziua de azi** intră în calcul abia după ora stabilită, ca să nu fii întrebat înainte ca antrenamentul să se fi ținut.
- **Zilele trecute**, dacă au rămas fără răspuns, apar imediat, de la cea mai veche la cea mai nouă.
- Pentru fiecare zi deschisă primești o **notificare separată**, cu butoanele **Am fost** / **N-am fost**. Dacă răspunzi uneia, imediat apare următoarea, dacă mai e nerezolvată.
- Poți răspunde și mai târziu, direct din aplicație: zilele rămase deschise apar pe ecranul principal.

Android poate întârzia notificarea cu până la o oră, din cauza optimizărilor de baterie ale telefonului.

### Stagii și examene

Din ecranul principal sau din calendar, poți adăuga un stagiu sau un examen pe o zi sau pe un interval de zile, cu un nume ales de tine (de exemplu „Stagiu Perpelici”). Aceste zile intră în aceeași întrebare zilnică, chiar dacă nu sunt zile obișnuite de antrenament.

### Evenimente din calendar

Opțional, din Setări, poți porni **verificarea calendarului**. La 19:00, în zilele de antrenament, aplicația se uită în calendarul telefonului (inclusiv Google Calendar) după evenimente între 20:00 și 21:00. Dacă găsește unul, te întreabă „Ai «Ședință» la 19:30. Mai mergi la antrenament azi?”:

- **Nu merg** — ziua e marcată imediat ca absență și nu mai ești întrebat despre ea.
- **Merg** — nu se schimbă nimic; după antrenament primești întrebarea obișnuită.

Evenimentele de toată ziua, cele anulate și cele refuzate sunt ignorate. Calendarul doar se citește, pe telefon; nimic nu se salvează sau se trimite. Android poate întârzia verificarea, iar dacă ajunge după 20:00, nu mai întreabă nimic.

### Răspunsuri posibile

- **Am fost** — prezență, intră în statistici.
- **N-am fost** — absență, intră în statistici.
- **Nu s-a ținut** — pentru zile în care antrenamentul a fost anulat sau nu te privea (de exemplu un examen al altcuiva). Nu intră în statistici.

Orice răspuns se poate schimba oricând, din calendar.

### Vacanță

Din ecranul principal sau din calendar, alegi **Vacanță** în loc de stagiu sau examen, și un interval de zile. Fiecare zi din interval e marcată imediat, fără să fie nevoie de un nume:

- **Nicio întrebare pentru acele zile**, nici cât ești plecat, nici retroactiv după ce te-ai întors. Sunt excluse la fel ca zilele „Nu s-a ținut”.
- **Întrebările reîncep singure** la următoarea zi de antrenament de după interval.
- **Nu intră în statistici**, la fel ca „Nu s-a ținut”.
- **Ștergerea** unei zile de vacanță (din calendar) șterge tot blocul contiguu de zile, nu doar ziua atinsă.

### Calendar și statistici

Calendarul arată fiecare zi colorată după răspuns. Pe ecranul principal și în calendar apar statistici de forma „x / total”:

- **Totalul** cuprinde toate zilele de antrenament (luni, miercuri, vineri) din perioadă, plus stagiile și examenele, **inclusiv zilele viitoare, care nu au avut loc încă**. Zilele „nu s-a ținut” nu intră în total.
- **Procentul** se calculează doar din zilele la care ai răspuns deja, ca să rămână corect și la mijlocul lunii, fără să scadă artificial din cauza zilelor viitoare.

### Copii de siguranță

Datele stau doar pe telefon, într-o bază de date locală; aplicația nu are server și nu trimite nimic nicăieri de la sine.

- **Copie manuală**, din Setări: salvează un fișier oricând vrei, de exemplu înainte să schimbi telefonul.
- **Copie automată**, tot din Setări: alegi o singură dată un fișier, de obicei pe Google Drive, iar aplicația îl suprascrie o dată pe săptămână, atât timp cât telefonul are internet.
- **Restaurare**: înlocuiește toate datele din aplicație cu cele din fișierul ales. Un fișier care nu e o copie validă e refuzat, fără să schimbe nimic.

O copie nu salvează ora întrebării, doar datele de prezență.

## Instalare

Aplicația nu e pe Google Play. Se instalează din fișierul APK, descărcat din secțiunea **Releases** a acestui repo:

1. Descarcă fișierul `.apk` de la release-ul marcat **Latest**.
2. Deschide-l pe telefon. Dacă apare un avertisment despre „surse necunoscute”, permite instalarea.
3. La prima pornire, permite notificările, altfel întrebarea zilnică nu poate apărea.
4. Recomandat: scoate aplicația de la optimizarea bateriei telefonului, ca notificările și copia automată să nu fie blocate.

Necesită Android 8.0 sau mai nou.

### Actualizări automate cu Obtainium

Fără Google Play, versiunile noi nu vin singure. Ca să le primești automat, poți folosi [Obtainium](https://github.com/ImranR98/Obtainium), o aplicație gratuită care urmărește versiunile publicate pe GitHub:

1. Instalează Obtainium, din secțiunea **Releases** a paginii lui de GitHub sau din F-Droid.
2. În Obtainium, apasă **Add App** și pune link-ul acestui repo: `https://github.com/CristianVita/training-tracker`.
3. Dacă ai deja aplicația instalată, Obtainium o recunoaște și doar o urmărește; altfel, o instalează.

De acum, când apare o versiune nouă, primești o notificare și o instalezi cu o singură atingere. Datele rămân neatinse.

## Pornire curată

Aplicația pornește fără niciun istoric: fișierul încărcat la prima instalare (`app/src/main/assets/history.json`) e un șablon gol, cu data instalării ca început al urmăririi. Oricine o instalează pornește cu propria pagină albă, nu cu datele altcuiva, și nu va fi întrebat despre zile dinainte de instalare.

## Tehnologii folosite

Kotlin și Jetpack Compose (Material 3), bază de date SQLite locală, notificări native Android și copii de siguranță prin selectorul de fișiere Android (fără cont Google Cloud sau server propriu).
