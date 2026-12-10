# Packr in de App Store zetten

Je werkt op Windows. Dat kan, want **GitHub Actions bouwt de app op een Mac in de cloud** en uploadt naar TestFlight.
Op Windows heb je alleen Git en een browser nodig; Xcode en de Swift-toolchain blijven op de GitHub-runner.
Via TestFlight test je direct op je iPhone. Alleen voor lokaal werken in Xcode of de simulator heb je zelf een Mac nodig.

---

## 0. Eerste build op GitHub (zonder Apple-account)
1. Maak op [GitHub](https://github.com/new) een **lege privé-repository** `packr` (zonder README, `.gitignore` of licentie).
2. **Snelste manier:** dubbelklik op `scripts\naar-github.cmd` op de USB-stick (werkt op elke Windows-pc met Git).
   Het script vraagt je GitHub-naam, laat zien wat er verstuurd wordt en pusht `main` en `develop`.
   Liever handmatig? Open PowerShell. De USB-schijf is in dit voorbeeld `E:`. Als de map nog geen Git-repository is, voer eerst
   `git init -b main` uit in de projectmap. Configureer zo nodig je Git-naam en e-mailadres voor deze repository.
   Vervang `JOUW-NAAM` door je GitHub-gebruikersnaam.
   ```powershell
   Set-Location E:\Packr
   git config user.name "Jouw naam"
   git config user.email "Jouw GitHub-e-mailadres of noreply-adres"
   git add --all
   git status --short
   git commit -m "Importeer Packr"
   git branch develop
   git remote add origin https://github.com/JOUW-NAAM/packr.git
   git push -u origin main
   git push -u origin develop
   ```
   Controleer bij `git status --short` dat er geen persoonlijke gegevens, sleutels of andere onverwachte bestanden
   klaarstaan. Meld je bij de eerste push aan bij GitHub als Git daarom vraagt.
3. Open **Actions → iOS**. Wacht tot **Build (simulator)** groen is voordat je met de TestFlight-upload verdergaat.
   Deze build gebruikt Xcode 26 en de iOS 26 SDK, maar Packr blijft iOS 17 en nieuwer ondersteunen. Een groene
   simulatorbuild controleert het compileren, niet het ondertekenen of het gedrag op een echte iPhone.

## 1. Apple Developer Program (eenmalig)
1. Ga naar <https://developer.apple.com/programs/> en meld je aan (€ 99 per jaar, Apple-ID met twee-factor).
2. Wacht op de bevestiging (meestal 1–2 dagen). Noteer je **Team ID** (Membership-pagina, 10 tekens).

## 2. Identifiers aanmaken (developer.apple.com → Certificates, IDs & Profiles)
1. **App Groups** → `+` → `group.nl.packr.shared`.
2. **App IDs** → `+` → App → bundle-ID `nl.packr.app`. Vink aan: *App Groups* (kies de groep), *iCloud* (key-value storage), *In-App Purchase*.
3. Nog een App ID: `nl.packr.app.widget` met *App Groups*.
   > Bundle-ID al bezet? Kies bijv. `nl.<jouwnaam>.packr` en pas `project.yml` + `ProStore.productID` aan.

## 3. App Store Connect
1. <https://appstoreconnect.apple.com> → **Overeenkomsten, belasting en bankgegevens**: teken de *Paid Apps Agreement*
   en vul bank/belasting in. Zonder dit werkt de in-app aankoop niet.
2. **Apps → +  Nieuwe app**: platform iOS, naam *Packr – Inpaklijst* (de naam moet uniek zijn), taal Nederlands,
   bundle-ID `nl.packr.app`, SKU `packr-001`.
3. **In-app aankopen → +**: type *Niet-verbruikbaar*, referentienaam *Packr Pro*, product-ID **`nl.packr.app.pro`**,
   prijs **€ 5,99**, weergavenaam + beschrijving (NL), en een screenshot van het Pro-scherm voor de review.

## 4. API-sleutel voor GitHub Actions
1. App Store Connect → **Gebruikers en toegang → Integraties → App Store Connect API → Team-sleutels → +**.
   Rol: **Admin** (nodig zodat Xcode automatisch certificaten en profielen mag maken).
2. Download `AuthKey_XXXXXXXXXX.p8` (kan maar één keer!). Noteer **Key ID** en **Issuer ID**.
3. Zet de sleutel om naar base64 in PowerShell. Base64 is geen versleuteling: plak het resultaat alleen in het
   bijbehorende GitHub Secret, niet in de chat of repository.
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\AuthKey_XXXXXXXXXX.p8")) | Set-Clipboard
   ```

## 5. TestFlight-upload starten
1. Repository → **Settings → Secrets and variables → Actions → New repository secret**:

   | Naam | Waarde |
   |---|---|
   | `ASC_KEY_ID` | Key ID |
   | `ASC_ISSUER_ID` | Issuer ID |
   | `ASC_KEY_P8_BASE64` | de base64-tekst uit stap 4.3 |
   | `APPLE_TEAM_ID` | je Team ID |

2. Wis het klembord nadat je de sleutel hebt geplakt (`Set-Clipboard -Value ''`).
3. Open **Actions → iOS → Run workflow**, kies `main` en vink **Upload naar TestFlight** aan. Pas na een
   succesvolle simulatorbuild maakt GitHub een ondertekend archief en uploadt het naar TestFlight.
   Een gewone push bouwt alleen. Start voor een volgende upload een nieuwe workflowrun: die krijgt een nieuw buildnummer.

## 6. Testen met TestFlight
1. Installeer de **TestFlight**-app op je iPhone.
2. App Store Connect → je app → **TestFlight** → *Interne testers* → voeg jezelf toe. Na ~10–30 min staat de build klaar.
3. Test de aankoop (in TestFlight is die gratis, sandbox), de scanner, stemcommando's, de widget en iCloud.

## 7. App Store-pagina invullen
- **Categorie**: Reizen (secundair: Productiviteit). **Leeftijd**: 4+.
- **Screenshots**: verplicht 6,9" (1320 × 2868) — maak ze in de simulator (*Cmd+S*) of op je iPhone 16 Pro Max.
  Laat zien: kaart, inpaklijst, koffer-scan, tips, Pro.
- **Privacybeleid-URL**: host `docs/privacy.md` (bijv. GitHub Pages) en vervang `https://example.com/packr/privacy`
  in `PaywallView.swift` en `SettingsView.swift` door die URL.
- **Support-URL**: bijv. de GitHub Pages-pagina of een e-mailadres-pagina.
- **App-privacy** (vragenlijst): *Gegevens worden niet verzameld*. (Alles blijft op het apparaat; iCloud-sync gaat via je eigen iCloud.)
- **Voorbeeldtekst**:
  > Packr maakt in seconden een slimme inpaklijst op basis van je bestemming, het weer en je activiteiten.
  > Vink af met haptiek, start de inpaktimer, scan je koffer met de camera en zie je reizen op de wereldkaart.
  > Geen account, alles blijft op je iPhone. Packr Pro (eenmalig): PDF, meerdere koffers, sjablonen, widget en meer.
- **Trefwoorden**: inpaklijst,koffer,reis,vakantie,checklist,bagage,packing,paklijst,handbagage,reisplanner

## 8. Indienen
1. Kies onder **Build** de TestFlight-build.
2. Voeg bij *In-app aankopen* **Packr Pro** toe aan deze versie (eerste IAP moet samen met een versie ingediend worden).
3. Review-notities: "Geen login nodig. Pro testen: tik op Instellingen → Ontgrendel Pro (sandbox). De kofferscanner werkt het best
   met een koffer waarop het merklabel zichtbaar is."
4. **Indienen voor beoordeling**. Review duurt meestal 1–3 dagen.

---

## Checklist App Store-richtlijnen
| Richtlijn | Hoe Packr eraan voldoet |
|---|---|
| 2.1 Volledigheid | Geen placeholders — **vervang wel de privacy-URL's** (example.com) vóór indienen. |
| 2.3 Juiste metadata | Gewicht/afmetingen/budget staan in de app expliciet als schatting/richtwaarde. |
| 3.1.1 In-app aankoop | Pro gaat via StoreKit, geen externe betaallinks. Knop "Aankopen herstellen" aanwezig. |
| 3.1.2 | Geen abonnement; eenmalige aankoop. Link naar Apple-EULA op het Pro-scherm. |
| 4.2 Minimale functionaliteit | Volwaardige native app met camera, kaart, spraak, widget. |
| 5.1.1 Privacy | Duidelijke toestemmingsteksten (camera, foto's, microfoon, spraak), geen account, privacybeleid. |
| 5.1.2 Gegevensgebruik | Geen tracking, geen analytics, geen derde-partij-SDK's die data verzamelen. |
| Privacy manifest | `PrivacyInfo.xcprivacy` met redenen voor UserDefaults en bestandstijden. |
| Toegankelijkheid | Dynamic Type (systeemfonts) en VoiceOver-labels op knoppen. |
| Exportcompliance | `ITSAppUsesNonExemptEncryption = NO` in Info.plist (alleen standaard Apple-versleuteling). |
| Merknamen | Kofferscanner noemt merken alleen ter herkenning (beschrijvend gebruik); geen logo's in de app. |
