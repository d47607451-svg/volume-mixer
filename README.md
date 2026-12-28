# Volume

Natívny mixér hlasitosti jednotlivých aplikácií pre macOS. Roblox môže hrať potichu a hovor zostať hlasný. Malý panel v hornej lište, tmavé priesvitné sklo a jednoduché slidery.

**Stav: experimentálna verzia 0.1.0.** Zostavenie a automatické testy zvukového spracovania prešli. Použitie pri reálnom hovore FaceTime, potláčanie ozveny a dlhodobá stabilita ešte potrebujú používateľské overenie. Nejde o garantovanú náhradu systémového mixéra pre každú aplikáciu.

## Funkcie

- Samostatná hlasitosť 0–100 % a stíšenie pre aplikácie so zvukom.
- Automatické objavovanie zvukových procesov a ukladanie nastavení.
- Kompaktný panel so zaoblenými rohmi bez hranatého rámu.
- Systémové zvukové procesy v samostatnom rozbaľovacom paneli **System**, bežné aplikácie ostávajú samostatne. FaceTime dostane zrozumiteľný názov a ikonu pri aktívnej aplikácii.
- Tmavý priesvitný panel; natívny Liquid Glass na macOS 26+ a rozmazané pozadie na starších verziách.
- Nastaviteľná priehľadnosť pod ozubeným kolieskom.
- Spustenie pri prihlásení cez systémový `SMAppService` (pri prvom bežnom spustení sa zapne).
- Pri ukončení sa odstránia zvukové tapy a obnoví sa priame prehrávanie.

## Požiadavky

- macOS 15 alebo novší; Liquid Glass vyžaduje macOS 26+.
- Predpripravený DMG alebo ZIP: Apple Silicon (M1 a novšie).
- Prvá verzia je určená najmä pre **vstavané reproduktory**. Podporuje výstupy bez fyzických vstupných kanálov s kompatibilným 32-bitovým float PCM formátom. Niektoré Bluetooth/USB zariadenia zámerne odmietne; nesnaží sa otvoriť mikrofón.

## Stiahnutie a spustenie

1. Otvor [Releases](https://github.com/d47607451-svg/hlasitost/releases) a stiahni DMG s aplikáciou (alebo ZIP).
2. Otvor DMG a pretiahni ikonu `Volume.app` na priečinok `Applications`. Pri ZIP najprv rozbaľ archív.
3. Spusti appku a klikni na jej ikonu reproduktora v hornej lište.
4. Spusti zvuk v požadovanej aplikácii a posuň jej slider.
5. Pri prvom spustení appka automaticky spustí krátku súkromnú skúšku Core Audio, ktorá vyvolá systémové povolenie na zachytávanie systémového zvuku. Skúška nezachytáva zvuk iných aplikácií, nemá mikrofón ani zvukový výstup a nič neukladá. Potvrď systémový dialóg. V Nastaveniach appky je možné vyžiadať povolenie znova alebo otvoriť systémové povolenia. O udelení a uchovaní povolenia rozhoduje macOS; nová ad-hoc podpísaná verzia môže znovu vyžadovať súhlas.

Táto beta je podpísaná lokálne (ad-hoc), **nie Developer ID certifikátom a nie je notarizovaná Apple**. macOS preto môže stiahnutú appku zablokovať. Alternatívou je zostaviť zdrojový kód lokálne. Nevypínaj systémové bezpečnostné ochrany. Pre bežnú distribúciu bez týchto obmedzení bude potrebný Developer ID podpis a notarizácia.

V nastaveniach pod ⚙️ je automatické spustenie aj priehľadnosť. Vypnutie appky obnoví priame prehrávanie; uložené hlasitosti sa použijú pri ďalšom spustení.

## Mikrofón a súkromie

Appka nemení vstupnú hlasitosť, vybraný mikrofón ani jeho efekty. Nemá oprávnenie na mikrofón a nepoužíva sieť. Spracúva prehrávaný zvuk iba v pamäti, nič nenahráva do súborov a nič neodosiela.

Presmerovanie výstupu však môže ovplyvniť správanie potláčania ozveny v komunikačných aplikáciách. Kvalitu hovoru cez reproduktory treba otestovať na konkrétnom Macu; zatiaľ ju negarantujeme.

## Zostavenie z terminálu

Potrebuješ Xcode 26+ (SDK s Liquid Glass) a aktívne vývojové nástroje.

```bash
git clone https://github.com/d47607451-svg/hlasitost.git
cd hlasitost
swift test
bash build.sh
bash package-dmg.sh
open dist/Volume.app
```

Build vytvorí `.app` a ZIP; `package-dmg.sh` pridá klasický inštalačný DMG a SHA-256 kontrolné súčty oboch archívov v `dist/`. Script je určený pre zostavovanie vydania na Apple Silicon. Pre vývoj môžeš otvoriť `Package.swift` v Xcode. Režim `--preview --show` zobrazí ukážkové aplikácie bez zásahu do zvuku a bez registrácie pri prihlásení.

## Ako je postavená

- **SwiftUI + AppKit:** menu bar panel, animácie, nastavenia a prístupné slidery s ovládaním šípkami.
- **Core Audio Process Taps:** zachytenie výstupu konkrétnych procesov, súkromné agregované zariadenie a prehratie zoslabenej vzorky.
- **Objective-C/C:** callback bez alokácií a zámkov; atómová cieľová hlasitosť a 5 ms prechod obmedzujúci kliknutie pri posune.
- **100 %:** pôvodné priame prehrávanie bez tapu. Pri nižšej hlasitosti ide o násobenie PCM vzoriek, bez EQ, kompresora alebo zosilňovania nad 100 %.
- **UserDefaults:** iba hlasitosti, stíšenie a priehľadnosť.

Audio jadro overuje formát skôr, než spustí presmerovanie. Pri zlyhaní sa tap odstráni; kontrola bežiaceho spracovania môže obnovu vykonať až pri ďalšej kontrole v intervale 1,5 s. Zmena výstupu alebo procesov môže spôsobiť krátke prerušenie. Aplikácie s chráneným obsahom alebo zvláštnym smerovaním zvuku nemusia fungovať. Helper procesy nie je vždy možné priradiť k správnej aplikácii.

## Overenie

Automatické testy kontrolujú presné zachovanie PCM pri jednotkovom zisku, stereo/polaritu pri znížení, stíšenie, plynulý prechod, ohraničenie zisku a bezpečné odmietnutie rozdielnych kanálov. Nenahrádzajú počúvanie ani testovanie skutočného hovoru.

Pred stabilným vydaním treba potvrdiť Roblox + FaceTime, prepnutie výstupu, uspatie/prebudenie, opätovné spustenie aplikácií a registráciu po prihlásení na inom Macu.

## Referencie

- [Apple: Core Audio taps](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps)
- [Apple: Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- Vizuálna inšpirácia: [awesome-liquid-glass](https://github.com/GetStream/awesome-liquid-glass), [liquid-bar](https://github.com/jbroma/liquid-bar). Kód týchto projektov nebol kopírovaný.

## Dokumentácia projektu

- [Architektúra, súkromie a testovanie](docs/DEVELOPMENT.md)
- [Zmeny medzi verziami](CHANGELOG.md)
