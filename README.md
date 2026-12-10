# Packr – slimme inpaklijst voor iPhone

Native iOS-app (SwiftUI, iOS 17+) zonder account. Gratis kern + eenmalige aankoop **Packr Pro** (€ 5,99).
Stijl: diep zwart met glazen kaarten, oranje alleen als accent; licht en donker.

## Functies

| Fase | Inhoud |
|---|---|
| 1 – Gratis kern | Nieuwe reis, inpaklijst met kledingformules, weer- en activiteitenitems, voortgangsbalk, haptiek, inpaktimer, 1 gratis reis, vegen om te verwijderen (foto's mee gewist), vergeetcheck (10 items), wereldkaart (MapKit), swipe-iconen op rijen. Alles lokaal. |
| 2 – Koffer | Gewicht + limiet (standaard 23 kg), oranje/rode balk, foto (blijft op apparaat), **kofferscanner** met Apple Vision: merk/model (label lezen), formaat, afmetingen, leeggewicht, open/dicht. Gewicht = schatting. |
| 3 – Packr Pro | StoreKit 2 eenmalige aankoop, "Ontgrendel Pro" + "Aankopen herstellen", uitlegscherm. PDF-export, meerdere koffers, eigen categorieën, herinneringen, sjablonen, deellink, widget, thema's, meerdere foto's, onbeperkt reizen. |
| 4 – Uitdagingen | 130 uitdagingen in 13 categorieën (`Packr/Resources/challenges.json`), voortgang + oranje badges, confetti. |
| 5 – Extra | Tips per bestemming gefilterd op interesses (eten, kunst, wandelen, nachtleven, fotografie), reisbudget-schatting, "vaak vergeten"-aanbevelingen, stemcommando's ("voeg paspoort toe", "vink oplader af"), Dynamic Type + VoiceOver-labels, iCloud-sync (key-value). |

Bestemmingstips en budget zijn **ingebouwde richtwaarden** (12 steden), geen live data.
De deellink werkt **zonder server**: de reis zit gecomprimeerd in een `packr://`-link.

### Kofferscanner – hoe het werkt
Alles draait op het apparaat (`Features/Suitcase/SuitcaseScanner.swift`):
- `VNClassifyImageRequest` → is het een koffer? Liggen er kleren in (= open)?
- `VNRecognizeTextRequest` → leest het merklabel (Samsonite, Rimowa, Delsey, …) en modelnaam → catalogus met afmetingen/leeggewicht.
- `VNGenerateObjectnessBasedSaliencyImageRequest` → kader rond de koffer + vorm (open koffers liggen plat en breed).
- `VNDetectHumanRectanglesRequest` → staat er iemand naast, dan dient die als liniaal voor de hoogte.
- Optioneel: train met **Create ML** (Mac) een beeldclassifier met labels `open`, `closed`, `cabin`, `medium`, `large`,
  noem hem `SuitcaseClassifier.mlmodel` en sleep hem in `Packr/Resources`. De scanner gebruikt hem dan automatisch.

Eerlijk: zonder herkenbaar label is het exacte model niet te bepalen; dan geeft Packr een formaatklasse en schatting.

## Open-source pakketten (Swift Package Manager)
- [ConfettiSwiftUI](https://github.com/simibac/ConfettiSwiftUI) 2.0.3 (MIT) – confetti bij 100 % ingepakt en badges.
- [Pow](https://github.com/EmergeTools/Pow) 1.0.6 (MIT) – glans-effect op de voortgang.

## Bouwen vanaf Windows

Je hoeft geen Xcode of Swift op Windows te installeren. GitHub Actions bouwt Packr op een Mac met Xcode 26.
De eerste build is een simulatorbuild zonder Apple-account of secrets. Zie [Packr in de App Store zetten](docs/APP_STORE.md)
voor de eerste push, het testen op je iPhone via TestFlight en het indienen bij Apple.

## Lokaal openen en draaien (Mac nodig)
iOS-apps lokaal bouwen kan op een Mac. Gebruik Xcode 26 of nieuwer voor uploads naar Apple.

```bash
brew install xcodegen          # eenmalig
cd /Volumes/<USB>/Packr        # of kopieer de map naar je Mac
xcodegen generate              # maakt Packr.xcodeproj uit project.yml
open Packr.xcodeproj
```
1. Xcode → target **Packr** → *Signing & Capabilities* → kies je Team (doe hetzelfde voor **PackrWidget**).
2. Pas zo nodig de bundle-ID's aan (`nl.packr.app`, `nl.packr.app.widget`) en de App Group (`group.nl.packr.shared`).
3. Kies je iPhone of een simulator en druk op ▶︎.
4. In-app aankoop testen: het schema gebruikt `Packr/Resources/Packr.storekit` (lokale StoreKit-test, geen App Store nodig).

> App Groups en iCloud vereisen een betaald Apple Developer-account (€ 99/jaar). Met een gratis account: verwijder tijdelijk
> de twee `entitlements`-blokken uit `project.yml` en het widget-target; de app werkt dan volledig lokaal.

## Projectstructuur
```
project.yml               XcodeGen-projectdefinitie
Packr/App                 App-entry, tabs, navigatie
Packr/Design              Thema, glazen kaarten, knoppen, chips
Packr/Models              Trip, PackItem, Suitcase, …
Packr/Store               Lokale JSON-opslag, foto's, iCloud, deellinks, widget-data
Packr/Logic               Kledingformules, bestemmingen/tips/budget, vergeet-advies
Packr/Pro                 StoreKit 2 + paywall
Packr/Services            Haptiek, spraak, herinneringen, PDF
Packr/Features/*          Schermen (Reizen/kaart, Nieuwe reis, Lijst, Koffer, Tips, Vergeetcheck, Uitdagingen, Instellingen)
PackrWidget               WidgetKit-widget (Pro)
.github/workflows/ios.yml CI-build + TestFlight-upload
docs/APP_STORE.md         Stap-voor-stap publiceren + richtlijnen-checklist
docs/privacy.md           Privacybeleid (host bijv. via GitHub Pages)
```

