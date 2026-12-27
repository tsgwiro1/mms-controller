# MMS Steuerung für CNC Fräsen: Konzept, Version 2

27\. Dez. 2026 · Grundlage: Konzept vom 3. Dez. 2026

Annahmen, die noch niemand bestätigt hat, sind im Text mit **[ANNAHME]** markiert und unter «Offene Punkte» gesammelt. Alle Änderungen stehen am Schluss.

Eine mögliche neue Richtung mit ESP32, abgesetzter Bedieneinheit und Webinterface steht unter «Brainstorming: mögliche Weiterentwicklung». Sie ist noch nicht entschieden.

## Ziel und Rahmen

Eine eigene Steuerung dosiert MMS Öl über eine Peristaltikpumpe an eine Düse mit getrennten Anschlüssen für Luft und Kühlmittel und schaltet die Druckluft. Die Firmware ist eine eigenständige Entwicklung.

- **Maschine:** CNC Portalfräse, Steuerung Eding CNC
- **Düse:** ausgelegt für END CNC ColdEND Gen. 2 oder vergleichbare Düsen. Schnellverbinder für 4 mm Schlauch vormontiert, oberer Anschluss Kühlmittel, hinterer Anschluss Luft
- **Luft:** Kompressor, eigener Druckminderer auf 2 bar, Festo Schlauch 4 mm (blau)
- **Kühlmittel:** Jokisch Solis Varo S3G (mineralölfrei, Ester und Polymere)
- **Einsatz:** MMS nur für Alu. Kunststoff nur Luft, Holz ohne Kühlung
- **Betrieb:** auch für lange Stillstandszeiten ausgelegt. Die Leitung muss sich leeren lassen, ein Ölfilm darf zurückbleiben
- **Vorfüllen:** immer von Hand, vor dem Programmstart. Die Steuerung füllt nie selbst vor
- **Signale:** nur von der CNC zur Steuerung (M7, M8). Es gibt keine Rückmeldung an die CNC
- **Leitung Pumpe zur Düse:** ca. 2 m, Pumpe sitzt nahe beim Tank
- **Umsetzung:** Dieses Dokument ist die Vorgabe für die Firmware

## Hardware

Die Steuerung baut auf vorhandenen Teilen auf: Blue Pill, StepStick Treiber und eine handelsübliche Peristaltikpumpe mit NEMA 17 Motor.

| Baugruppe | Wahl | Bemerkung |
| --- | --- | --- |
| MCU | STM32F103 (Blue Pill), Arduino mit STM32duino | Flashen über ST Link. Klone mit Fremdchip (z. B. CS32) möglich |
| Schrittmotortreiber | BigTreeTech TMC2208 V3.0 (StepStick) | 3,3 V Logik. Betrieb standalone mit 16 Mikroschritten (MS1 und MS2 auf 3,3 V), intern auf 256 interpoliert. Strom über Vref am Poti. CLK und PDN_UART auf GND. Feinere Auflösung wäre nur über UART möglich |
| Schrittmotor | NEMA 17, 1,8°, 1,3 A, 2,5 Ohm je Spule, an der Pumpe montiert | A+ rot, A- blau (OA1, OA2), B+ grün, B- schwarz (OB1, OB2). Vref 0,8 V als Startwert, rund 0,57 A RMS bei 0,11 Ohm Messwiderständen |
| Pumpe | Handelsübliche Peristaltikpumpe ohne Markenname, 6 Rollen, direkt auf NEMA 17 | Andruckbügel mit Hebelverschluss: Schlauch entlastbar und ohne Werkzeug tauschbar |
| Pumpenschlauch | Silikon, Masse des mitgelieferten Schlauchs noch zu messen. Ziel 1,6 mm innen, z. B. Boxer Innovasil 1,6 x 1,6 mm (innen x Wand) | Ersatzschlauch muss in Aussendurchmesser und Wandstärke zum Pumpenkopf passen. Vorher Quelltest im S3G (1 bis 2 Wochen). Innovaprene ist für Öl nicht geeignet |
| Display | I2C, OLED 128x64 (SSD1306/SH1106) oder LCD 2004 | Auswahl offen |
| Bedienung | Drehgeber mit Taster, 4 Taster mit LED | Siehe Bedienelemente |
| Eingänge CNC | M7 und M8 als zwei separate Eingänge, immer per Kabel, je über Optokoppler | Für potentialfreien Kontakt oder 24 V Signal. Beide Anschlüsse jedes Optokopplers sind auf Klemmen geführt, dazu 24 V und GND der Steuerung |
| Luftventil | Vorhandenes Magnetventil, neu von der Steuerung geschaltet (MOSFET) | Bisher direkt an M7. Pull-down am Gate |
| Sicherer Zustand | Pull-up an ENABLE nach 3,3 V, Pull-down am Gate des Ventil-MOSFET | Hält Pumpe und Luft aus, solange der MCU nicht läuft (siehe Sicherer Zustand) |
| Versorgung | 24 V für Treiber und Ventil, Step Down für 5 V bzw. 3,3 V |  |
| Leitungen | Festo Schlauch 4 mm, Übergang Pumpenschlauch auf 4 mm | Druckleitung ca. 2 m, Innendurchmesser möglichst klein (ca. 5 ml/m bei 2,5 mm innen) |

Kein Magnetventil auf der Kühlmittelseite: Die stehende Peristaltikpumpe dichtet die Leitung selbst ab.

## Ein und Ausgänge

Die Steuerung braucht 9 digitale Eingänge, 8 digitale Ausgänge und den I2C Bus. Die Pinbelegung wird bei der Umsetzung festgelegt.

| Signal | Richtung | Art | Bemerkung |
| --- | --- | --- | --- |
| M7 (Luft) | Eingang | Optokoppler, Pegel | Aktiv = CNC verlangt Luft |
| M8 (MMS) | Eingang | Optokoppler, Pegel | Aktiv = CNC verlangt Luft und Öl |
| Taste Vorfüllen | Eingang | Taster, entprellt |  |
| Taste Leeren | Eingang | Taster, entprellt | Kurz und lang unterscheiden |
| Taste Luft | Eingang | Taster, entprellt |  |
| Taste MMS | Eingang | Taster, entprellt |  |
| Drehgeber A, B | Eingang | Quadratur | Hardware Timer im Encodermodus oder Interrupt |
| Drehgeber Taster | Eingang | Taster, entprellt | Kurz und lang unterscheiden |
| STEP | Ausgang | Timer PWM | Schrittimpulse in Hardware, ohne Interrupt pro Schritt |
| DIR | Ausgang | digital | Vorwärts oder rückwärts |
| ENABLE | Ausgang | digital, aktiv low | Treiber nur bei laufender Pumpe aktiv. Externer Pull-up |
| Luftventil | Ausgang | MOSFET, aktiv high | 24 V. Externer Pull-down am Gate |
| LED Vorfüllen (grün), Leeren (rot), Luft, MMS | Ausgang | digital | Blinken in Software |
| Display | I2C | SDA, SCL |  |

Hinweise zur Pinwahl: PA13 und PA14 (SWD) sowie PA11 und PA12 (USB) frei lassen, BOOT0 beachten. ENABLE und Luftventil nicht auf PA15, PB3 oder PB4 legen: Das sind nach einem Reset JTAG Pins ([Datenblatt STM32F103x8/xB](https://raw.githubusercontent.com/spark/core/master/Datasheets/ST_STM32F103CB.pdf), Pin Tabelle). Eingänge mit 24 V Bezug nie direkt, nur über Optokoppler.

**Anschluss von M7 und M8**

Jeder Eingang hat zwei eigene Klemmen (IN+ und IN−), der Vorwiderstand ist für 24 V ausgelegt, mit Verpolschutz.

| Signal der CNC | Anschluss |
| --- | --- |
| 24 V Signal | Signal an IN+, GND der CNC an IN− |
| Potentialfreier Kontakt (Relais) | 24 V der Steuerung über den Kontakt an IN+, IN− an GND der Steuerung |
| Open Collector (NPN) | 24 V an IN+, Ausgang der CNC an IN−, gemeinsamer GND nötig |

Welche Art die Eding Ausgänge haben, ist noch zu prüfen.

## Bedienelemente und LEDs

Vier Taster mit LED und ein Drehgeber. Alle Taster sind tastend, die Steuerung führt den Zustand selbst. Die LEDs von Vorfüllen und Leeren zeigen zusammen den Zustand der Leitung: **grün = voll, rot = leer**. **[ANNAHME]** Grün ist die LED im Taster Vorfüllen, rot die LED im Taster Leeren, es gibt keine separate Anzeige.

| Element | Bedienung | Wirkung |
| --- | --- | --- |
| Vorfüllen | Kurz, Leitung leer oder unbekannt | Vorfüllablauf: Leitungsvolumen mit schneller Drehzahl vorwärts. Danach Leitung = voll |
| Vorfüllen | Halten in Ruhe, Leitung voll | Pumpe läuft schnell vorwärts, solange gedrückt (Nachfüllen von Hand) |
| Leeren | Kurz, Leitung voll | Leerablauf: Leitungsvolumen plus Reserve rückwärts, danach Luftphase. Danach Leitung = leer. Startet beim Loslassen |
| Leeren | Lang (ca. 2 s), jeder Leitungszustand | Abpumpen: Pumpe läuft selbsttätig rückwärts, für die einstellbare Abpumpzeit (Startwert 60 s), danach Luftphase. Danach Leitung = leer. Startet nach 2 s, die Taste kann losgelassen werden |
| Leeren oder Vorfüllen | Kurz während eines Ablaufs | Abbruch, Zustand = unbekannt |
| Luft | Kurz | Luft ein oder aus, übersteuert M7. Während MMS gesperrt (siehe Regeln) |
| MMS | Kurz | Luft und Öl ein oder aus, übersteuert M8 (siehe Regeln) |
| Drehgeber | Drehen auf Hauptbildschirm | Menge in ml/h verstellen, Schritte wachsen mit dem Wert |
| Drehgeber | Kurz drücken | Menü öffnen, Wert wählen oder bestätigen |
| Drehgeber | Lang drücken | Menü oder Wert verlassen ohne Änderung |

**LED Verhalten**

| Zustand | LED Vorfüllen (grün) | LED Leeren (rot) |
| --- | --- | --- |
| Leitung voll | an | aus |
| Leitung leer | aus | an |
| Zustand unbekannt (erster Start, Abbruch) **[ANNAHME]** | langsam blinken | langsam blinken |
| Vorfüllen läuft | blinken | aus |
| Leeren oder Abpumpen läuft (Pumpe oder Luftphase) | aus | blinken |
| MMS läuft, Leitung nicht voll (Warnung) | aus | schnell blinken |

LED Luft zeigt immer den tatsächlichen Zustand des Luftventils, LED MMS den tatsächlichen MMS Betrieb, egal ob von Hand oder von der CNC eingeschaltet.

## Zustände und Abläufe

Die Steuerung führt zwei getrennte Zustände: den Leitungszustand (voll, leer, unbekannt) und den Betriebszustand (Ruhe, Vorfüllen, Leeren, MMS). Luft läuft unabhängig davon.

```mermaid
stateDiagram-v2
    state "Ruhe: Treiber aus" as Ruhe
    state "Vorfüllen: Leitungsvolumen vorwärts" as Vor
    state "Leeren: Volumen + Reserve oder Abpumpzeit rückwärts" as Leeren
    state "Luftphase: Luft an, Pumpe aus" as LP
    state "Spit: schneller Stoss" as Spit
    state "MMS Betrieb: ml/h, Luft an" as MMS
    state "Retract: kurz rückwärts" as Ret
    [*] --> Ruhe
    Ruhe --> Vor: Taste Vorfüllen, Leitung leer oder unbekannt
    Vor --> Ruhe: fertig = voll, Abbruch = unbekannt
    Vor --> Spit: fertig oder Abbruch, MMS verlangt
    Ruhe --> Spit: M8 Flanke oder Taste MMS
    Spit --> MMS
    Spit --> Ret: M8 aus oder Taste MMS
    MMS --> Ret: M8 aus oder Taste MMS
    Ret --> Ruhe
    Ruhe --> Leeren: Taste Leeren, kurz bei voll, lang immer
    Leeren --> LP
    LP --> Ruhe: fertig = leer
    Leeren --> Ruhe: Abbruch = unbekannt
    LP --> Ruhe: Abbruch = unbekannt
    Leeren --> Spit: M8 oder Taste MMS, Leitung = unbekannt
    LP --> Spit: M8 oder Taste MMS, Leitung = unbekannt
```

MMS startet nie einen Vorfüllablauf. Vorfüllen beginnt ausschliesslich mit der Taste Vorfüllen.

**Leitungszustand**

- Werte: voll, leer, unbekannt. Weitere Zwischenstufen gibt es nicht. Gespeichert im Flash, geschrieben nur bei Wechsel.
- Nach dem Einschalten gilt der gespeicherte Wert. Beim allerersten Start: unbekannt.
- Ein abgebrochener Ablauf setzt unbekannt. Ausnahme: Abpumpen bei leerer Leitung, sie bleibt leer.
- Stromausfall oder Reset mitten in einem Ablauf wird bewusst nicht behandelt: Es gilt der zuletzt gespeicherte Wert. Stimmt er nicht, lässt er sich im Menü von Hand setzen.

**Vorfüllen (Ablauf)**

1. Nur aus Ruhe, Leitung leer oder unbekannt, MMS aus.
2. Treiber an, DIR vorwärts, schnelle Drehzahl. Der Ablauf selbst schaltet keine Luft ein; M7 und Taste Luft bleiben wirksam.
3. Fördern, bis das Leitungsvolumen erreicht ist (Schritte = Volumen x Schritte pro ml).
4. Treiber aus, Leitung = voll.

Richtwert: 10 ml dauern bei 80 U/min rund 44 s (Annahme 0,17 ml/U, siehe Fördermenge).

**Leeren (Ablauf)**

1. Nur aus Ruhe, MMS aus.
2. Treiber an, DIR rückwärts, schnelle Drehzahl, Luftventil zu.
3. Fördern, bis Leitungsvolumen plus Reserve erreicht ist.
4. Treiber aus, Luftventil an für die Dauer der Luftphase.
5. Leitung = leer. Luft aus, sofern nicht M7 oder Taste Luft sie verlangen.

**Abpumpen (Taste Leeren lang)**

Variante des Leerens, die nach Zeit statt nach Volumen endet. Betriebszustand, Sperren und Abbruch sind gleich wie beim Leeren.

1. Nur aus Ruhe, MMS aus, Leitungszustand beliebig.
2. Treiber an, DIR rückwärts, schnelle Drehzahl, Luftventil zu.
3. Fördern, bis die Abpumpzeit abgelaufen ist.
4. Treiber aus. Danach folgt die Luftphase wie beim Leeren (Startwert 30 s).
5. Leitung = leer. Luft aus, sofern nicht M7 oder Taste Luft sie verlangen.

Richtwert: 60 s bei 80 U/min fördern rund 13,6 ml (Annahme 0,17 ml/U). Für 10 ml Leitungsvolumen plus 20 % Reserve braucht es 12 ml, also rund 53 s. Die Steuerung prüft die geförderte Menge nicht. Die Abpumpzeit deshalb nach der Kalibrierung und nach jeder Änderung von schneller Drehzahl oder Leitungsvolumen kontrollieren: Ist sie zu kurz, zeigt die Steuerung leer, obwohl noch Öl in der Leitung ist.

Pumpe und Luft laufen beim Leeren und Abpumpen nie gleichzeitig, damit keine 2 bar rückwärts durch den Pumpenschlauch drücken. Kommt in dieser Zeit M7 oder Taste Luft, wird die Anforderung gemerkt und das Ventil öffnet, sobald die Pumpe steht.

**MMS (Betrieb)**

1. Start durch steigende Flanke an M8 oder Taste MMS.
2. Leitung leer oder unbekannt: MMS läuft normal an, ohne Vorfüllen. Display und LED warnen, solange MMS läuft. War die Leitung leer, wird sie vor dem Spit auf unbekannt gesetzt, weil danach Öl darin ist.
3. Luft an. Spit: Pumpe läuft für die Spit Menge mit schneller Drehzahl, damit das Öl bei voller Leitung sofort an der Düse ist.
4. Danach Dauerbetrieb mit der eingestellten Menge in ml/h, Luft an.
5. Ende durch M8 aus oder Taste MMS: Retract (kleine Menge rückwärts), Treiber aus, Luft aus, sofern nicht M7 oder Taste Luft sie halten. Der Leitungszustand bleibt, wie er ist.

Vorfüllen vergessen: Bei 10 ml/h braucht das Öl durch eine leere Leitung von 10 ml rund 1 Stunde bis zur Düse. Nachholen: Programm anhalten, MMS mit der Taste ausschalten, falls es noch läuft, Vorfüllen drücken, danach MMS mit der Taste wieder einschalten. Vorfüllen fördert immer das ganze Leitungsvolumen; steht schon Öl in der Leitung, tritt der Überschuss an der Düse aus.

**Luft (Betrieb)**

Die Steuerung führt eine Luftanforderung. M7 (Flanken) und Taste Luft setzen und löschen sie. Das Luftventil ist offen, wenn MMS läuft, die Luftanforderung gesetzt ist oder die Luftphase läuft. Einzige Ausnahme: Läuft die Pumpe beim Leeren oder Abpumpen rückwärts, bleibt es zu.

**Fördermenge und Pulsation (Richtwerte)**

Annahme 0,17 ml/U: Wert der [Boxer 15KS mit 6 Rollen und 1,6 mm Schlauch](https://www.hellopro.fr//documentation/pdf_prod/0/9/8/774578_860eefc3069210ee07874e2ff11e302e.pdf). Die eigene Pumpe muss gemessen werden, ein grösserer Schlauch fördert deutlich mehr pro Umdrehung. Bei 3200 Schritten/U ergibt das rund 18'800 Schritte/ml.

| Menge | Drehzahl | STEP Frequenz | Ein Puls alle |
| --- | --- | --- | --- |
| 0,5 ml/h | 0,05 U/min | ca. 2,6 Hz | 3,4 min |
| 10 ml/h | 1 U/min | ca. 52 Hz | 10 s |
| 100 ml/h | 10 U/min | ca. 520 Hz | 1 s |
| Schnelle Drehzahl (80 U/min) | 80 U/min | ca. 4,3 kHz | 0,1 s |

Die Rollenzahl bestimmt den Abstand der Pulse. Die STEP Frequenz hängt nur von ml/U und Mikroschritten ab. Ob Mengen nahe 0,5 ml/h trotz der groben Pulse brauchbar sind, zeigt der Versuch.

## Regeln, Prioritäten und Sperren

Die CNC und die Tasten haben gleiches Gewicht. Ein Aus von Hand gilt aber nur, bis die CNC ihr Signal das nächste Mal neu setzt.

**Übersteuern von M7 und M8**

- Die Eingänge M7 und M8 werden als Pegel gelesen. Eine steigende Flanke schaltet Luft bzw. MMS ein, eine fallende aus. Ein beim Start schon anliegendes Signal ist keine Flanke (siehe Sicherer Zustand).
- Taste Luft bzw. MMS schaltet den aktuellen Zustand um, auch während M7 bzw. M8 aktiv ist. Ausnahme: Während MMS läuft, ist Taste Luft gesperrt. Ein Druck hat dann keine Wirkung und wird nicht gemerkt, das Display zeigt kurz «Luft gesperrt, MMS läuft».
- Hat die Taste ausgeschaltet, während das Signal aktiv ist, bleibt es aus, bis das Signal einmal weggefallen und wieder gekommen ist. So schaltet das nächste M8 im Programm die Kühlung sicher wieder ein.
- Hat die Taste eingeschaltet und die CNC setzt danach ihr Signal und nimmt es wieder weg, gilt die fallende Flanke: aus.
- M8 schliesst Luft ein. Endet MMS, bleibt die Luft an, wenn die Luftanforderung gesetzt ist, also M7 aktiv und nicht von Hand ausgeschaltet oder Luft von Hand an ist. M7 wird auch während MMS ausgewertet.

**Sperren**

- Vorfüllen, Leeren und Abpumpen starten nur aus Ruhe, also nicht, wenn MMS läuft.
- Kommt M8 oder Taste MMS während Leeren, Abpumpen oder Luftphase: Ablauf bricht ab, Leitung = unbekannt, danach startet MMS ohne Vorfüllen, mit Warnung.
- Kommt M8 oder Taste MMS während eines von Hand gestarteten Vorfüllens: Vorfüllen läuft fertig, danach MMS. Fällt M8 vorher wieder weg oder wird Taste MMS nochmals gedrückt, startet MMS nicht. Wird das Vorfüllen abgebrochen, startet MMS mit Leitung = unbekannt.
- Kommt M8 oder Taste MMS während des Retract: Retract läuft fertig, danach startet MMS neu mit Spit.
- Kommt M8 oder Taste MMS, während die Pumpe durch Halten von Vorfüllen läuft: Pumpe hält an, danach MMS.
- Taste Luft ist gesperrt, solange MMS läuft, und in der Luftphase des Leerens. Sonst ist sie immer bedienbar; läuft die Pumpe rückwärts, öffnet das Ventil erst danach.
- Im Menü bleiben M7 und M8 wirksam. Die CNC darf nie durch eine offene Menüseite blockiert werden. Kommt M8 während des Kalibrierassistenten, bricht dieser ab, Leitung = unbekannt, danach MMS.

**Sicherer Zustand**

Sicher heisst: Pumpe steht, Treiber aus, Luftventil zu. Das muss auch gelten, wenn die Firmware hängt oder der MCU im Reset ist.

- **Watchdog:** Der unabhängige Watchdog (IWDG) des STM32 setzt den MCU zurück, wenn die Firmware hängt. Ohne ihn würde der Timer bei hängender CPU weiter STEP Impulse ausgeben. Startwert 500 ms.
- **ENABLE mit Pull-up:** Bei High schaltet der TMC2208 die Endstufe aus (Pin ENN). Der Widerstand muss extern sein und gegen Pull-down Widerstände auf dem StepStick Modul reichen, am Modul nachmessen.
- **Ventil MOSFET mit Pull-down am Gate:** Das Ventil bleibt zu, solange der Pin nicht aktiv getrieben wird.
- **Neustart:** Nach Einschalten oder Reset sind Luft, Pumpe und Treiber aus. Liegt M7 oder M8 dabei schon an, startet nichts. Erst eine neue steigende Flanke oder eine Taste schaltet ein. Das Display zeigt «M7/M8 liegt an, wartet auf neues Signal».
- **Folge:** Nach einem Reset mitten im Programm fräst die Maschine ohne Kühlung weiter, bis das nächste M7 oder M8 kommt oder jemand die Taste drückt, denn die CNC erhält keine Rückmeldung.
- Nach einem Reset durch den Watchdog erscheint ein Hinweis im Display.
- Treiber Enable nur, solange die Pumpe läuft. Im Stillstand halten die Rollen den Schlauch dicht.
- Fehler im Flash (keine gültigen Daten): Standardwerte laden, Leitung = unbekannt, Hinweis im Display.

## Parameter und Speicherung

Alle Mengen werden in ml eingestellt und über den Kalibrierwert in Schritte umgerechnet. Die Startwerte sind geschätzt und werden am fertigen Aufbau ermittelt.

| Parameter | Einheit | Bereich | Startwert | Im Menü |
| --- | --- | --- | --- | --- |
| MMS Menge | ml/h | 0,5 bis 100 | 10 | ja (auch direkt am Hauptbildschirm) |
| Kalibrierung | Schritte pro ml | 1 bis 1'000'000 | offen, wird gemessen | ja, mit Kalibrierassistent |
| Schritte pro Umdrehung | Schritte | fest | 3200 (200 x 16) | nein, im Code |
| Drehrichtung umkehren | ja/nein |  | nein | ja |
| Schnelle Drehzahl | U/min | 10 bis 200 | 80 | ja |
| Leitungsvolumen | ml | 0,5 bis 30 | 10 | ja |
| Reserve beim Leeren | % | 0 bis 100 | 20 | ja |
| Abpumpzeit (Taste Leeren lang) | s | 5 bis 300 | 60 | ja |
| Luftphase beim Leeren | s | 0 bis 120 | 30 | ja |
| Spit Menge | ml | 0 bis 2 | 0,1 | ja |
| Retract Menge | ml | 0 bis 0,5 | 0,05 | ja |
| Langer Tastendruck | s | fest | 2 | nein, im Code |

**Kalibrierassistent (Leitungsvolumen und Pumpe in einem Durchgang)**

Der Assistent startet nur aus Ruhe mit leerer Leitung und misst beim Füllen zuerst das Leitungsvolumen, danach die Pumpe. Ein zweites Leeren und Füllen ist nicht nötig.

1. Leitung leer (nach Leeren oder Neuaufbau). Wird der Assistent abgebrochen, gilt Leitung = unbekannt. Leitung an der Düse abziehen, damit das Ende sichtbar ist, und in einen Becher führen.
2. **Volumen einlernen:** Taste Vorfüllen halten, die Pumpe läuft vorwärts und zählt die Schritte. Das Display zeigt die Schritte laufend an.
3. Sobald Öl am Leitungsende austritt: Drehgeber drücken. Die Schrittzahl für die Leitung wird gemerkt.
4. **Entlüften:** Taste Vorfüllen weiter von Hand halten, bis das Öl ohne Blasen kommt. Diese Schritte zählen nicht zur Leitung.
5. **Pumpe kalibrieren:** leeren Messbecher unterstellen, Drehgeber drücken. Die Pumpe fördert eine feste Schrittzahl (z. B. 60 s schnelle Drehzahl).
6. Gemessene Menge in ml mit dem Drehgeber eingeben (Waage: 1 g S3G entspricht ungefähr 1 ml, Dichte im Datenblatt prüfen).
7. Die Steuerung rechnet Schritte pro ml und daraus das Leitungsvolumen in ml, speichert beides und setzt die Leitung auf voll.
8. Leitung wieder an die Düse stecken. Das kleine Volumen in der Düse selbst deckt der Spit ab.

Einzelne Schritte lassen sich auch separat aufrufen: nur Pumpe kalibrieren (Leitung schon voll und entlüftet) oder Leitungsvolumen von Hand eingeben. Ungeprüft ist, wie stark die Fördermenge pro Schritt von der Drehzahl abhängt. Falls nötig, zusätzlich bei langsamer Drehzahl kalibrieren.

**Speicherung**

- Flash mit EEPROM Emulation, mit Prüfsumme und Versionsnummer der Datenstruktur.
- Einstellungen werden erst gespeichert, wenn 5 s lang nichts mehr geändert wurde, und nur bei echter Änderung.
- Der Leitungszustand wird nur bei einem Wechsel geschrieben: nach vollständigem Ablauf, bei Abbruch oder beim Setzen von Hand und beim MMS Start mit leerer Leitung.
- Geschrieben wird der Leitungszustand immer bei stehender Pumpe. Einstellungen werden nicht während Vorfüllen, Leeren, Abpumpen, Spit oder Retract geschrieben.
- Ziel: wenige Schreibvorgänge, der Flash der Blue Pill verträgt rund 10'000 pro Seite. Ein Durchgang Vorfüllen und Leeren braucht 2 Schreibvorgänge, das reicht für rund 5000 Durchgänge pro Seite.

## Display und Menü

Der Hauptbildschirm zeigt alles für den Betrieb auf einen Blick. Einstellungen liegen in einem einfachen Menü mit einer Ebene.

**Hauptbildschirm**

- MMS Menge in ml/h, gross
- Leitungszustand: voll, leer, unbekannt
- Betriebszustand: Ruhe, Vorfüllen, Leeren, Abpumpen, Luftphase, Spit, MMS
- Quelle: CNC (M7/M8) oder Hand
- Fortschritt bei Vorfüllen und Leeren (ml oder %), Restzeit von Abpumpen und Luftphase
- Meldungen, z. B. «Leitung nicht voll, bitte vorfüllen», «Luft gesperrt, MMS läuft», «M8 liegt an, wartet auf neues Signal»

**Menü**

1. Schnelle Drehzahl
2. Leitungsvolumen
3. Reserve beim Leeren
4. Abpumpzeit
5. Luftphase beim Leeren
6. Spit Menge
7. Retract Menge
8. Drehrichtung umkehren
9. Kalibrieren (Assistent)
10. Leitungszustand von Hand setzen (voll, leer, unbekannt)
11. Werkseinstellungen
12. Info (Version, Kalibrierwert)

**Drehgeber**

- Schrittweite wächst mit dem Wert: unter 2 ml/h 0,1, unter 20 ml/h 0,5, darüber 1. Bei schnellem Drehen grössere Schritte.
- Eine Änderung der Menge wirkt sofort, auch während MMS läuft.
- Das Display wird nur bei Änderung und höchstens etwa 10 Mal pro Sekunde neu gezeichnet, damit der Ablauf nicht stockt.

## Fusion Postprozessor und Eding CNC

Die Steuerung setzt voraus, dass Fusion für Alu M8 und für Kunststoff M7 ausgibt. Ob der verwendete Eding Postprozessor das so tut, ist noch zu prüfen; je nach Ergebnis wird eine angepasste Kopie des Posts nötig.

**Bekannt**

- Eding CNC: M7 = Nebel (Ausgang Coolant2), M8 = Flut (Ausgang Coolant1), M9 = alle Ausgänge aus. Ein einzelnes Aus für M7 oder M8 gibt es nicht. ([Eding Handbuch](https://edingcnc.com/wp-content/uploads/2021/11/edingcnc_manual_v4.03.pdf))
- Fusion kennt 9 Kühlarten (aus, Flood, Mist, Through Tool, Air, Air Through Tool, Suction, Flood und Mist, Flood und Through Tool). Jeder Post ordnet ihnen in `var coolants` M Codes zu. Nicht zugeordnete Kühlarten brechen mit „Unsupported coolant“ ab.
- Die Zuordnung Luft auf M7 funktioniert bereits.

**Zu prüfen**

1. In der verwendeten `eding.cps` die Tabelle `var coolants` ansehen: welche Kühlart gibt M7, welche M8 aus?
2. Testprogramm posten mit je einer Operation pro Kühlart und prüfen, wo M7, M8 und M9 stehen, besonders vor und nach einem Werkzeugwechsel.
3. Prüfen, ob zwischen zwei Operationen mit gleichem Werkzeug und gleicher Kühlart M9 ausgegeben wird. Das würde jedes Mal Retract und Spit auslösen.

**Falls nötig: angepasste Kopie des Posts**

- Zuordnung so, dass die Namen in Fusion zur Wirkung passen, z. B. Air auf M7 (nur Luft) und Mist auf M8 (MMS).
- Kopie lokal speichern und im Post Dialog statt der Bibliotheksversion wählen. Werkzeugbibliothek (Presets Alu und Kunststoff) danach anpassen.
- Alternative ohne Anpassung: in Fusion für Alu „Flood“ wählen, sofern das M8 ausgibt.

**Folgen für die Steuerung (unabhängig vom Ergebnis)**

- M9 lässt M7 und M8 gleichzeitig fallen: MMS endet mit Retract, Luft geht aus, sofern nicht von Hand an. Die Flankenlogik deckt das ab.
- M7 und M8 zusammen (z. B. „Flood und Mist“) sind zulässig, MMS schliesst Luft ohnehin ein.

## Brainstorming: mögliche Weiterentwicklung

**In diesem Abschnitt ist nichts entschieden, ausser was als festgelegt bezeichnet ist.** Er sammelt, was möglich und interessant wäre. Die übrigen Abschnitte beschreiben weiterhin die Variante mit STM32 und einem einzigen Gerät. Was hier beschlossen wird, wandert dorthin.

**Idee: zwei Geräte**

| | Haupteinheit | Bedieneinheit (Fernbedienung) |
| --- | --- | --- |
| Ort | Bei Tank und Druckluftleitungen | Bei der Maschinensteuerung |
| Aufgabe | Pumpe, Luftventil, M7 und M8, alle Abläufe und Sperren | Hauptbedienung und Anzeige |
| Bedienung | Wenige Elemente vor Ort, z. B. die vier Taster mit LED | Display, Drehgeber, Taster |
| Controller | ESP32, z. B. ESP32-S3 | ESP32 |

Das Luftventil sitzt bei den Druckluftleitungen und wird immer von der Haupteinheit geschaltet, nie direkt von der CNC oder der Bedieneinheit. Nur so gelten die Sperren zwischen Pumpe und Luft in jedem Fall.

**Grundsätze für alle Varianten (Vorschlag)**

- Die Haupteinheit arbeitet eigenständig. Fällt die Verbindung oder die Bedieneinheit aus, reagiert sie weiter auf M7, M8 und die Taster vor Ort. Eine laufende Kühlung läuft weiter.
- Die Bedieneinheit schickt Wünsche, die Haupteinheit entscheidet. Alle Sperren gelten für Taster, Bedieneinheit und Webinterface gleich.
- Angezeigt wird nur, was die Haupteinheit zurückmeldet, nie der vermutete Zustand.
- Der sichere Zustand (Pull-up an ENABLE, Pull-down am Ventil, Watchdog) bleibt nötig, unabhängig vom Controller.

**M7 und M8 (festgelegt)**

M7 und M8 kommen immer per Kabel von der Maschinensteuerung, als zwei separate Eingänge und immer direkt an die Haupteinheit. Sie laufen nie über die Bedieneinheit oder eine Datenverbindung. Fällt diese aus, schaltet die CNC die Kühlung trotzdem.

**Verbindung zwischen den Geräten**

| Option | Dafür | Dagegen |
| --- | --- | --- |
| WLAN über den Router (REST und WebSocket) | Gleiche Schnittstelle wie das Webinterface | Hängt vom Router ab, Verzögerung schwankt |
| ESP-NOW, direkt von ESP32 zu ESP32 | Kein Router, kurze Verzögerung, schnell bereit nach dem Aufwachen | Eigenes Protokoll, kleine Pakete (klassisch bis 250 Byte), gleicher Funkkanal nötig. Ist die Haupteinheit auch im WLAN, gibt der Router den Kanal vor |
| Kabel, z. B. RS-485 oder CAN | Am störfestesten, kann die Bedieneinheit auch speisen | Fester Platz, Kabel nötig |

Das Kabel für M7 und M8 führt ohnehin von der Maschinensteuerung zur Haupteinheit. Bei genügend Adern können Datenleitung und 24 V für die Bedieneinheit mitlaufen. Das wäre die stabilste Lösung, Funk bliebe dann für das Webinterface.

**Stabilität der Verbindung**

Frequenzumrichter und Spindel stören möglicherweise den Funk. Unabhängig vom Übertragungsweg sollte das Protokoll Folgendes können:

- **Lebenszeichen:** Beide Seiten senden regelmässig. Bleibt es aus, zeigt die Bedieneinheit deutlich «keine Verbindung» und keine alten Werte.
- **Halten mit Totmann:** Solange Vorfüllen gehalten wird, kommt z. B. alle 100 ms ein Signal. Bleibt es rund 400 ms aus, stoppt die Pumpe. Ein verlorener Stopp Befehl darf sie nie weiterlaufen lassen.
- **Zielzustand statt Umschalten:** «MMS ein» statt «MMS umschalten». Ein doppelt empfangener Befehl schadet dann nicht.
- **Laufnummer und Bestätigung:** Befehle werden bestätigt, bei Verlust wiederholt und veraltete verworfen.
- **Voller Zustand:** Die Haupteinheit sendet immer den ganzen Zustand, nicht nur Änderungen. Nach einem Unterbruch stimmt die Anzeige sofort wieder.
- **Versionsnummer im Protokoll,** damit unterschiedliche Firmwarestände auffallen.
- **Feste Kopplung:** Die Haupteinheit nimmt nur Befehle gekoppelter Geräte an, verschlüsselt.
- **Messen:** Empfangsstärke und verlorene Pakete anzeigen, Test mit laufender Spindel.

**Webinterface und REST API**

- Bedienen, Einstellen und Kalibrieren im Browser, auch vom Mobiltelefon.
- REST für Befehle und Einstellungen, WebSocket für den laufenden Zustand.
- Zugriffsschutz mit Passwort oder Token. Befehle nie als GET, damit kein Link versehentlich die Pumpe startet.
- WLAN Zugangsdaten werden in einem Einrichtungsportal eingegeben und stehen nie im Code.
- Firmware Update über das Netz, nur in Ruhe und mit Rückfall auf die alte Version.

**Was sich mit dem ESP32 ändern würde**

- Schrittimpulse weiterhin in Hardware (z. B. MCPWM oder RMT statt STM32 Timer), damit WLAN sie nicht stört. Vorher testen, ob auch rund 3 Hz sauber laufen.
- Einstellungen im NVS Speicher, der Schreibvorgänge verteilt. Die Grenze von rund 10'000 pro Seite wird damit unkritisch.
- Neue Pinbelegung, Boot Pins (Strapping) meiden. Watchdog und Startreihenfolge neu beschreiben.
- Mehr Rechenleistung und mehr freie Pins, z. B. für den TMC2208 über UART (Strom und Diagnose per Software).

**Weitere Ideen**

- Profile je Material mit eigener Menge und Spit
- Zähler für Ölverbrauch und Restmenge im Tank, Warnung bei wenig Öl
- Füllstandssensor am Tank oder Waage unter dem Tank
- Betriebsstunden des Pumpenschlauchs mit Hinweis zum Tausch
- Drucksensor für die Luft: Warnung, wenn MMS läuft und kein Druck da ist
- Sensor am Andruckbügel: Pumpe läuft nur bei geschlossenem Hebel, Hinweis zum Entlasten bei langem Stillstand
- Ausgang «Störung» für Hupe oder Leuchte
- Anbindung an Home Assistant, z. B. über MQTT, vorerst nur lesend
- Protokoll der letzten Ereignisse und Fehler im Webinterface

**Fragen zum Entscheiden**

- [ ] Ein Gerät oder Haupteinheit mit Bedieneinheit?
- [ ] STM32 oder ESP32?
- [ ] Verbindung: WLAN, ESP-NOW oder Kabel?
- [ ] Bedieneinheit mit Akku, Netzteil oder Speisung über Kabel? Tragbar oder fest montiert?
- [ ] Welche Bedienelemente bleiben an der Haupteinheit, braucht sie ein eigenes Display?
- [ ] Wie lang wird das Kabel für M7 und M8, und läuft die Datenleitung darin mit?
- [ ] Bleibt die Leitung zur Düse bei rund 2 m, wenn die Haupteinheit beim Tank steht?

## Offene Punkte

**Annahmen zu bestätigen**

- [ ] Grün und rot sind die LEDs in den Tastern Vorfüllen und Leeren, keine separate Anzeige.
- [ ] Leitung unbekannt: beide LEDs blinken langsam.

**Zu klären bzw. am Aufbau zu messen**

- [ ] Fusion Postprozessor prüfen: Zuordnung Kühlarten zu M7/M8, Verhalten bei Werkzeugwechsel (siehe eigenen Abschnitt)

* [ ] Eding CNC: Art der Ausgänge für M7 und M8 prüfen (24 V Signal, potentialfrei oder Open Collector), danach Anschluss wählen
* [ ] Wie ist das Luftventil heute an M7 angeschlossen, und welche Spannung und welchen Strom braucht es?
* [ ] Motorstrom (Vref) bei geschlossenem Hebel festlegen, Erwärmung prüfen
* [ ] Höchste Drehzahl bei geschlossenem Hebel messen, aus dem Stand und mit Rampe
* [ ] Display wählen: OLED 128x64 oder LCD 2004
* [ ] Schlauch der Pumpe messen (innen, aussen) und passende Schlauchgrösse festlegen
* [ ] Quelltest Silikonschlauch im S3G (1 bis 2 Wochen)
* [ ] S3G beschaffen (Jokisch direkt, kleinstes Gebinde 5 l)
* [ ] Kalibrierung (ml/U mit 6 Rollen) und maximale Fördermenge der Pumpe messen
* [ ] Kleinste brauchbare MMS Menge im Versuch ermitteln (Pulsation)
* [ ] Sicheren Zustand am Aufbau prüfen: Reset Taste halten, dann dürfen weder Pumpe noch Luft laufen
* [ ] Tatsächliches Leitungsvolumen messen
* [ ] Abpumpzeit (60 s) nach der Kalibrierung prüfen
* [ ] Startwerte für Spit und Retract im Versuch ermitteln
* [ ] Pinbelegung der Blue Pill festlegen
* [ ] Gehäuse und Montageort von Steuerung, Pumpe und Tank

## Hinweise für die Umsetzung

Die Firmware wird neu geschrieben. Code aus fremden Projekten wird nur übernommen, wenn dessen Lizenz zur Lizenz dieses Projekts passt. Aus hausen8/coldend32 (CC BY NC SA 4.0) wird kein Code übernommen.

- **Plattform:** STM32duino in der Arduino IDE oder PlatformIO, Board Blue Pill F103C8.
- **Aufbau:** nicht blockierende Hauptschleife, keine `delay()` Aufrufe. Zwei Zustandsmaschinen (Leitungszustand, Betriebszustand) plus Logik für Luft.
- **Schrittimpulse:** `HardwareTimer` als PWM am STEP Pin. Schritte für Abläufe mit fester Menge über einen Zähler (Interrupt pro Periode oder zweiter Timer) abzählen. Lineare Rampe beim Anfahren, Bremsen und Drehzahlwechsel oberhalb einer Schwelle (Start: ab 30 U/min, Rampenzeit 0,3 s, beide im Code einstellbar). Periode alle 1 bis 2 ms in einem Timer Interrupt nachführen, nicht in der Hauptschleife, damit Display und Menü die Rampe nicht stören. Timer mit Preload, damit keine Impulse verloren gehen. Richtungswechsel nur aus dem Stillstand. Rampenschritte zählen bei Mengen normal mit.
- **Timer bei kleinen Mengen:** 2,6 Hz passen bei festem 1 MHz Takt nicht in einen 16 Bit Timer (Grenze rund 15 Hz, also 3 ml/h). `setOverflow()` von STM32duino wählt den Prescaler bei `HERTZ_FORMAT` und `MICROSEC_FORMAT` selbst passend ([Quellcode](https://github.com/stm32duino/Arduino_Core_STM32/blob/d6e6a0a819cbcfe7e22d7a211ef56a2a2b33aead/cores/arduino/stm32/HardwareTimer.cpp#L634-L670)). `HERTZ_FORMAT` nimmt aber nur ganze Hz an, und 1 Hz entspricht hier rund 0,2 ml/h. Deshalb die Periode mit `MICROSEC_FORMAT` setzen. Weil sich der Prescaler ändern kann, den Vergleichswert (Pulsbreite) nach jeder Änderung neu setzen.
- **Watchdog:** Bibliothek `IWatchdog` ([Dokumentation](https://github.com/stm32duino/Arduino_Core_STM32/blob/d6e6a0a819cbcfe7e22d7a211ef56a2a2b33aead/docs/libraries/built-in/IWatchdog-library.md)). `reload()` nur an einer Stelle in der Hauptschleife, nie im Interrupt, und nur, wenn auch der Rampen Interrupt noch läuft. Der Takt des Watchdogs streut von 30 bis 60 kHz (typisch 40), aus 500 ms werden real rund 330 bis 670 ms. Beim Debuggen löst er bei angehaltener CPU aus.
- **Start:** Ausgangspegel von ENABLE (high) und Luftventil (low) setzen, bevor die Pins auf Ausgang geschaltet werden. Die Pegel von M7 und M8 nach dem Entprellen als Anfangswert übernehmen, ohne Flanke auszulösen.
- **Flash:** Einstellungen als Block mit `eeprom_buffered_write_byte()` und `eeprom_buffer_flush()` schreiben. `EEPROM.write()` und `EEPROM.put()` löschen und schreiben die ganze Seite für jedes geänderte Byte ([Quellcode](https://github.com/stm32duino/Arduino_Core_STM32/blob/d6e6a0a819cbcfe7e22d7a211ef56a2a2b33aead/libraries/EEPROM/src/utility/stm32_eeprom.c)). Das Löschen einer Seite dauert 20 bis 40 ms (Datenblatt).
- **Drehgeber:** Timer im Encodermodus oder Interrupt mit Entprellung.
- **Module:** config (Pins, feste Werte), settings (Parameter, Flash), io (Eingänge, Entprellen, Flanken, LEDs), pump (Timer, Drehzahl, Menge), sequences (Vorfüllen, Leeren, Abpumpen, MMS), ui (Display, Menü, Drehgeber).
- **Testbarkeit:** Logik der Zustandsmaschinen getrennt von der Hardware, damit sie sich auf dem PC testen lässt. Pflichtfälle: M8 beim Start aktiv, M8 in jedem Schritt von Vorfüllen und Leeren, Taste Luft während MMS, M7 beim Rückwärtspumpen, MMS Start in jedem Leitungszustand, Abpumpen in jedem Leitungszustand.
- **Vorgehen:** zuerst Pumpe und Kalibrierung, dann Abläufe, dann Bedienung und Display, zuletzt die Eingänge der CNC.
- **Referenz (nur lesen):** [hausen8/coldend32](https://github.com/hausen8/coldend32), Ideen übernommen: Spit beim Einschalten, feine Schritte bei kleiner Menge, Treiber im Stillstand aus.

**Quellen**

- [Liquid Cool End (Jokisch Solis Varo S3G), END CNC Shop](https://www.end-cnc-shop.de/kuehlschmierstoff/18/liquid-cool-end-jokisch-solis-varo-s3g-1l-gebinde)
- [Jokisch Solis Varo S3G, Hersteller](https://www.jokisch-fluids.de/catalog/de/jokisch-solis-varo-s3g-p519/)
- [Innovaprene P60, Chemische Beständigkeit](https://www.boxerpumps.com/fileadmin/dateien/accessories/Innovaprene/Innovaprene_P60_Chemical_Resistance.pdf)
- [Boxer 15KS, Fördermenge nach Rollenzahl](https://www.hellopro.fr//documentation/pdf_prod/0/9/8/774578_860eefc3069210ee07874e2ff11e302e.pdf)
- [TMC2208, Hersteller](https://www.analog.com/en/products/TMC2208.html)
- [TMC2208-EVAL, Handbuch mit Tabelle zu MS1 und MS2](https://www-cce.cldnet.analog.com/media/en/technical-documentation/user-guides/TMC2208-EVAL_user_manual_rev1.00.pdf)
- [STM32F103x8/xB, Datenblatt](https://raw.githubusercontent.com/spark/core/master/Datasheets/ST_STM32F103CB.pdf) (Rev. 14, Flash und LSI Werte)
- [STM32duino, Quellcode](https://github.com/stm32duino/Arduino_Core_STM32) (Stand 23. Dez. 2026)

## Änderungen gegenüber der ersten Version

**Entschieden**

- Vorfüllen nur noch von Hand. Das automatische Vorfüllen ist aus Bedienung, LED Tabelle, Abläufen, Sperren und Meldungen entfernt.
- Keine Rückmeldung an die CNC, es bleibt bei drei Leitungszuständen.
- Sicherer Zustand: Watchdog, Pull-up an ENABLE, Pull-down am Ventil MOSFET. M7 oder M8, das nach einem Reset noch anliegt, startet nichts (vorher galt es als Flanke). Relais als Alternative zum MOSFET entfällt.
- Taste Luft ist während MMS gesperrt.
- MMS läuft auch bei leerer oder unbekannter Leitung, Display und LED warnen.
- Taste Leeren lang: automatisches Abpumpen nach einstellbarer Zeit, Startwert 60 s, danach Luftphase und Leitung = leer. Das Rückwärtspumpen durch Halten entfällt.
- MMS Start mit leerer Leitung setzt unbekannt, Rot blinkt schnell, solange MMS ohne volle Leitung läuft.
- M7 oder Taste Luft beim Rückwärtspumpen: Das Ventil öffnet erst, wenn die Pumpe steht.
- LED Farben: rot = leer, grün = voll.
- Stromausfall mitten im Ablauf wird nicht behandelt.
- Treiber TMC2208 standalone mit 16 Mikroschritten.
- Handelsübliche Pumpe mit 6 Rollen statt gedrucktem Pumpenkopf, Richtwerte für Fördermenge und Pulsation ergänzt.
- «Vollständig leeren» heisst jetzt: ein Ölfilm darf bleiben.

**Widersprüche der ersten Version aufgelöst**

- Taste Leeren bei leerer Leitung: Lang drücken hätte den Leerablauf und zugleich das Rückwärtspumpen ausgelöst. Jetzt löst Lang immer nur das Abpumpen aus.
- M7 oder Taste Luft beim Vorfüllen: war zugleich «Luft aus» und «immer bedienbar». Jetzt bleibt Luft wirksam.
- Luft nach MMS: Ein Aus von Hand bei anliegendem M7 bleibt gültig.
- Ergänzt: Verhalten bei M8 während Handlauf, Retract, Luftphase und Kalibrierassistent.

**Technik**

- Hinweise zu Timer, Rampe, Watchdog, Startreihenfolge und Flash ergänzt.

Das Display bleibt unverändert offen.
