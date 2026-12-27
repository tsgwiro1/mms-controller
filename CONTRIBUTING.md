# Mitarbeiten

## Keine persönlichen oder schützenswerten Angaben

**In keinen Commit gehören:** Namen, Adressen, E-Mail-Adressen, Standorte,
Zugangsdaten, Schlüssel, SSIDs, MAC- und private Netzadressen, Seriennummern
und Angaben zur eigenen Anlage. Das gilt für Dateien, Dateinamen, Bilder samt
Metadaten, Commit-Nachrichten und Pull Requests. Was einmal gepusht ist, lässt
sich nicht mehr zuverlässig zurückholen.

Einzige Ausnahme ist die Urheberangabe in `LICENSE`.

Eigene Werte gehören in `ANLAGE.md`. Die Datei ist von Git ausgeschlossen.

## Einrichten, einmal je Klon

Die Prüfung vor jedem Commit einschalten:

```bash
git config core.hooksPath .githooks
```

Danach eine Datei `.schutzwoerter` anlegen, mit einem Begriff pro Zeile, der
nie im Repo stehen darf (eigener Name, Ort, Gerätenamen). Auch sie bleibt lokal.

Die Prüfung findet typische Muster und die Begriffe aus der Liste, aber nicht
alles. Den Diff vor jedem Commit trotzdem selbst durchsehen.

## Arbeitsweise

- Je Thema ein eigener Branch, kleine Commits, danach ein Pull Request.
- Die Vorgabe für die Firmware ist `docs/konzept.md`. Weicht die Umsetzung
  davon ab, wird das Konzept im selben Zug angepasst.
