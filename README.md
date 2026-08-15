# IV-Scanner (Stufe 1) – Pokémon GO IV-Anzeige per Broadcast + Notification

Screen-Broadcast läuft im Hintergrund, Vision-OCR liest den Pokémon-Screen,
die IVs kommen als Banner-Notification über Pokémon GO. Läuft komplett
on-device, kostenloser Apple-Account (Personal Team) reicht.

## So funktioniert der Ablauf im Spiel

1. IV-Scanner-App öffnen → Broadcast starten → »IV-Scanner« wählen
2. Pokémon GO öffnen, spielen wie immer
3. Nach einem Fang das Pokémon kurz öffnen (Status-Screen mit WP/KP/Staub)
4. ~1–2 s später: Banner **„Dragoran – 96 % (15/14/14)"**

**Wichtig zu wissen:** Exakte IVs brauchen WP **und** KP **und** Sternenstaub –
die stehen nur auf dem Status-Screen nach dem Fang. Auf dem wilden
Begegnungs-Screen ist nur die WP sichtbar und die Spezies müsste per
Bilderkennung bestimmt werden (Ausbaustufe 1b, CoreML). Das Gerüst hier
erkennt den Encounter-Screen bereits, wertet ihn aber noch nicht aus.

## Zwei Wege zum Ziel

- **Weg A (mit Mac):** Xcode baut und deployt direkt → siehe „Schnellstart mit Mac"
- **Weg B (ohne Mac):** GitHub Actions baut auf einem Cloud-Mac, Sideloadly
  auf Windows schiebt die App aufs iPhone → siehe „Ohne Mac bauen"

## Ohne Mac bauen (GitHub Actions + Sideloadly auf Windows)

Der Workflow liegt schon bei (`.github/workflows/build-ipa.yml`).

**Einmalige Einrichtung (~30–45 Min):**

1. Neues GitHub-Repo anlegen (privat reicht: ~200 macOS-Build-Minuten/Monat
   frei, ein Build braucht ~10) und den **Inhalt dieses Ordners** als
   Repo-Root pushen (`project.yml` muss oben liegen)
2. GitHub → Actions-Tab → „Build IPA" läuft automatisch → nach ~10 Min das
   Artifact **IVScanner-unsigned-ipa** herunterladen und entpacken
3. Auf dem Windows-PC: [Sideloadly](https://sideloadly.io) installieren,
   dazu **iTunes und iCloud von apple.com** (NICHT die Microsoft-Store-
   Versionen – häufigster Stolperstein!)
4. iPhone per Kabel anschließen, in Sideloadly Apple-ID eintragen,
   `IVScanner-unsigned.ipa` reinziehen → Start
   - In den Advanced Options **nichts** bei „Remove app extensions" anhaken
     (die Broadcast Extension muss drinbleiben)
5. iPhone: Einstellungen → Allgemein → VPN & Geräteverwaltung → deinem
   Apple-ID-Zertifikat vertrauen

**Danach:** Alle 7 Tage iPhone kurz an den PC, Sideloadly signiert neu
(2 Minuten, kein Rebuild nötig). Neuer Cloud-Build nur bei Codeänderungen.

**Hinweis:** Sideloadly schreibt die Bundle-IDs um. Falls der Broadcast-
Picker deshalb leer wirkt: Er zeigt dann eine Liste aller Broadcast-Apps –
einfach „IV-Scanner" manuell auswählen. Die App Group kann beim
Free-Signing wegfallen; dann fehlt nur die Scan-Historie in der App, die
Banner-Benachrichtigungen laufen trotzdem.

## Voraussetzungen (Weg A, mit Mac)

- Mac mit Xcode 15+
- `brew install xcodegen`
- iPhone per Kabel (fürs erste Deployment)

## Schnellstart mit Mac

Die IDs sind bereits gesetzt (`de.maxborchers`, App Group
`group.de.maxborchers.ivscanner`). Falls du sie doch ändern willst: 2 Dateien,
3 Stellen – `project.yml` (bundleIdPrefix + App Group 2x) und
`Shared/AppConstants.swift` (appGroup + broadcastExtensionBundleId).

```bash
cd IVScanner
xcodegen generate
open IVScanner.xcodeproj
```

In Xcode dann:

1. Beide Targets → Signing & Capabilities → Team: **dein Personal Team**
2. iPhone anschließen, als Ziel wählen, **Run** (Extension wird mit-deployed)
3. Auf dem iPhone: Einstellungen → Allgemein → VPN & Geräteverwaltung →
   deiner Apple-ID vertrauen
4. App starten → Mitteilungen erlauben → Broadcast starten → PoGo öffnen

### Falls die App Group beim kostenlosen Account zickt

Selten verweigert das Free-Provisioning die App Group. Dann in `project.yml`
beide `entitlements`-Blöcke entfernen und neu generieren – Notifications
funktionieren trotzdem, nur die Scan-Historie in der App bleibt dann leer.

## Vollständige Basiswerte laden

`Shared/BaseStats.json` enthält nur ~20 Demo-Spezies (Werte können minimal
abweichen). Die komplette, aktuelle Liste (alle Spezies, deutsche Namen):

```bash
python3 scripts/build_basestats.py
```

Danach in Xcode neu builden. Quelle: PokeMiners Game Master + PokeAPI-Namen.

## Architektur

```
App (IVScanner)                    Broadcast Extension (IVScannerBroadcast)
├─ Broadcast-Picker-Button         ├─ SampleHandler: 1 Frame/s
├─ Notification-Permission         ├─ Vision-OCR (de-DE, .fast)
└─ Scan-Historie (App Group)  ◄──  ├─ ScanParser: WP/KP/Staub/Name
                                   ├─ IVCalculator: WP-Formel invertieren
                                   └─ UNNotification (Banner über PoGo)
```

- **IV-Berechnung:** `WP = (BAtk+IVa)·√(BDef+IVd)·√(BSta+IVs)·CPM²/10`,
  abgeglichen mit `KP = (BSta+IVs)·CPM` über alle Level der Staub-Stufe.
  Meist bleibt genau 1 Kombination übrig, sonst zeigt der Banner die Spanne.
- **Dedupe:** dasselbe Pokémon löst 25 s lang keinen zweiten Banner aus.

## Grenzen & Tipps

- **7-Tage-Signatur** beim Personal Team → wöchentlich neu deployen.
  Komfort-Lösung: **AltServer auf dem Mac mini** refresht automatisch im WLAN.
- **Max. 3 Apps** gleichzeitig mit Free-Signing auf dem Gerät.
- **50-MB-RAM-Limit** der Extension: deshalb 1 Frame/s und `.fast`-OCR.
  Nicht parallel 4K-Videos streamen. 😉
- **Time Sensitive:** Der Code setzt `interruptionLevel = .timeSensitive`,
  ohne Entitlement stuft iOS das still auf normal herab. Für Fokus-Modus-
  Durchbruch: Capability „Time Sensitive Notifications" beim App-Target
  hinzufügen.
- **Spitznamen** werden nicht erkannt (OCR liest den Anzeigenamen).
- **Glücks-/Crypto-Pokémon** haben andere Staubkosten → Staub wird ignoriert,
  Level wird dann über alle Stufen gesucht (etwas mehr Kombis, klappt trotzdem).
- Roter Punkt in der Dynamic Island = Broadcast aktiv. Stoppen: Punkt antippen.

## Nächste Ausbaustufen

- **1b:** Spezies-Erkennung auf dem Encounter-Screen per CoreML-Classifier
  (Trainingsbilder: PokeMiners-Assets) → IV-Spanne schon vor dem Fang
- **2:** Live Activity / Dynamic Island statt Banner (lokal per Darwin-
  Notification + Audio-Session oder offiziell via APNs/n8n)
