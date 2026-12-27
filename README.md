# mms-controller

Steuerung für Minimalmengenschmierung (MMS) an einer CNC-Fräse: Eine
Peristaltikpumpe mit Schrittmotor dosiert das Öl, ein Magnetventil schaltet
die Druckluft.

**Stand:** Konzeptphase, erste Hardwaretests. Noch keine Firmware.

## Hardware

- STM32F103 (Blue Pill)
- BigTreeTech TMC2208 V3.0 (StepStick)
- Handelsübliche Peristaltikpumpe mit NEMA 17 Schrittmotor

## Konzept

Die Vorgabe für die Firmware steht in [docs/konzept.md](docs/konzept.md).

## Aufbau

| Ordner | Inhalt |
|---|---|
| `src/` | Firmware |
| `docs/` | Konzept und Messungen |
| `hardware/` | Schaltung, Gehäuse, Druckteile |

## Mitarbeiten

Vor dem ersten Commit [CONTRIBUTING.md](CONTRIBUTING.md) lesen und die
Commit-Prüfung einschalten.

## Lizenz

[MIT](LICENSE)
