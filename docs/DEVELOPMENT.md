# Vývoj a údržba Volume

## Štruktúra
- `Sources/Hlasitost/HlasitostApp.swift`: AppKit menu bar a transparentný panel.
- `MixerView.swift`: SwiftUI mixér, System submenu, nastavenia, percentá a posuvníky.
- `AudioModel.swift`: zisťovanie procesov, routing, ukladanie hodnôt, login item.
- `ProcessIdentity.swift`: klasifikácia systémových procesov a čitateľné názvy.
- `Sources/AudioBridge`: Core Audio process taps a spracovanie PCM v pamäti.
- `Tests/AudioBridgeTests`: automatické testy zvukového jadra.
- `Info.plist`, `build.sh`, `package-dmg.sh`: app bundle, podpísanie a balenie distribúcie.

## Overenie pred vydaním
1. `swift test`, `bash build.sh` a `bash package-dmg.sh`.
2. Skontroluj SHA-256 z priečinka `dist`, validitu podpisu, obsah namontovaného DMG a symbolický odkaz Applications.
3. V režime `--preview --show` skontroluj panel bez zásahu do reálneho zvuku. Manuálne otestuj zaoblené rohy, priehľadnosť, System submenu a zapamätanie nastavení.
4. So súhlasom používateľa a mimo živého hovoru otestuj dva vlastné testovacie audio zdroje, nezávislé nastavenie hlasitostí, stíšenie, návrat na 100 % a ukončenie.
5. Over pretrvanie systémového povolenia pri reštarte rovnakého buildu, autostart z Applications, prepnutie výstupu, uspatie a prebudenie; over FaceTime najlepšie na testovacom hovore. Zaznamenaj konkrétne výsledky a neoznačuj neoverené prípady za úspešné.

## Bezpečnosť a distribúcia
Audio sa spracúva lokálne v pamäti bez odosielania, mikrofonického vstupu a ukladania záznamov. Prvý pokus o získanie systémového povolenia neznamená, že ho používateľ udelil. Pravidlá macOS sa neobchádzajú. Ad-hoc podpis a DMG nie sú ekvivalentom Developer ID podpisu alebo Apple notarizácie; pre bežné vydanie doplň stabilnú podpisovú identitu, notarizáciu a overenie na druhom Macu. Pri aktualizácii zachovaj bundle ID.

## Stav
Predchádzajúce overenie: šesť PCM testov, deväť samostatných klasifikačných kontrol, spustenie panelu a vizuálny test System submenu. Reálne zníženie hlasitosti FaceTime/Robloxu, trvalé udelenie systémového povolenia a inštalácia na druhom Macu ešte nie sú potvrdené.
