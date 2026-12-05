# installer-template

Spoločný základ pre inštalátory lokalizácií (Inno Setup + GitHub Actions).

Každý inštalátor začína rovnakou stranou **MINUTKA POCTY A SEBAREFLEXE**:
text poďakovania, žiariaci zoznam podporovateľov (obrázok), text na zamyslenie
a odkaz "Přeskočit na správnou věc...". Strana je 60 sekúnd zamknutá bez
viditeľného odpočtu. Tlačidlo má počas zámku text `Čti...`, potom `Pokračovat`.
Všetok text je centrovaný, mená sú obrázok s priehľadným pozadím (svetlý aj tmavý režim).

Navyše `include/GameDetect.iss` nájde hru v Steam / GOG / Epic / Xbox Game Pass
a prednastaví ju ako cieľový priečinok.

![Podporovatelia](assets/supporters-preview.png)

## Čo kde upraviť

| Chcem zmeniť | Súbor |
|---|---|
| Texty, nadpis, tlačidlá, odkaz | `include/MinutkaPocty.iss`, sekcia `[CustomMessages]` |
| Mená podporovateľov | `content/supporters.txt` (obrázok sa po pushnutí pregeneruje sám) |
| Vzhľad obrázka (farby, písmo) | `tools/render_supporters.py` |
| Detekcia hry | `include/GameDetect.iss` (nastavenie cez `#define` v projekte) |
| Licenčné podmienky (2. strana) | `content/license.txt` |
| Obrázok na pozadí | `assets/background.png` (svetlý), `assets/background-dark.png` (tmavý režim) |

Zmena sa prejaví v každom ďalšom builde všetkých lokalizácií.

## Automatizácia

- **Render supporters**: po zmene `content/supporters.txt` vyrobí nový `assets/supporters.png` a commitne ho.
- **Test example installer**: po každej zmene skompiluje ukážkový inštalátor. `.exe` na vyskúšanie je v Actions, pri konkrétnom behu, v časti Artifacts.
- **build-installer.yml**: zdieľaný workflow, ktorý volajú repozitáre lokalizácií.

## Najjednoduchšie: jeden include

`include/LocalizationInstaller.iss` poskladá celý inštalátor: [Setup], češtinu, prvú stranu,
licenciu, pozadie, detekciu hry, voliteľne Unity import a na konci "Spustit hru".
Projekt nastaví len `#define` (pozri hlavičku súboru) a prípadne vlastné `[Files]`.

## Switch hry v emulátore

`include/EmuDetect.iss` nájde emulátor hráča (Fritchii, Eden, Citron, Sudachi, Suyu, Torzu,
Eglantine, yuzu, Ryujinx) podľa jeho `.exe` v priečinkoch z Uninstall položiek v registroch, zástupcov na ploche / v Štarte /
na paneli úloh a `%APPDATA%`. Portable inštaláciu spozná podľa priečinka `user` vedľa `.exe`,
priečinok `load` číta z `user\config\qt-config.ini`. Prednastaví `load\<TitleID>\<Mod>`
(Ryujinx: `mods\contents\<TitleID>\<Mod>`), na strane výberu priečinka ukáže nápovedu,
kam preklad patrí, a cestu s iným koncom nepustí ďalej. Beží bez admin práv.

```
#define SwitchTitleId   "0400486024DEC000"
#define SwitchModFolder "OoT_CZ"
#define SwitchGameBuild   "131072"            ; volitelne: kontrola verzie hry (nazov dumpu <TitleID>_v131072...)
#define SwitchGameKeywords "zelda,ocarina"     ; volitelne: slova v nazve dumpu, ak v nom nie je Title ID
#include TemplateDir + "\include\LocalizationInstaller.iss"
```

## Zapojenie do repozitára lokalizácie

1. Skopíruj `example/installer/installer.iss` do `installer/installer.iss` a uprav názov, `AppId`, cieľový priečinok a `[Files]`.
2. Skopíruj `example/.github/workflows/release-installer.yml` do `.github/workflows/`.
3. Vydanie: `git tag v1.0.0` a `git push origin v1.0.0`. Hotové `.exe` sa priloží k Release.

## Unity hry: import prekladu priamo do herných súborov

`tools/unity_patcher` + `include/UnityPatcher.iss` - pre hry, kde sa preklad importuje
ako UABEA exporty (JSON / PNG) do `*.assets` a Addressables bundle (napr. ReplacedCZ).

- `cz_patcher.exe` (Python + UnityPy, zabalený cez PyInstaller) overí verziu hry
  (`PlayerSettings.bundleVersion`), zálohuje originály, naimportuje súbory a vypisuje priebeh.
  Štruktúru MonoBehaviourov generuje z `GameAssembly.dll` (IL2CPP) alebo `Managed` (Mono) hry hráča.
- `build_manifest.py` z priečinka exportov vyrobí `manifest.json`. Cieľ určuje názov súboru:
  `<meno>-<súbor>.assets-<PathID>.json|png` a `<meno>-CAB-<hash>-<PathID>.json|png` (bundle).
- `build.ps1` = manifest + PyInstaller + selftest; zdieľaný workflow ho spustí sám:

```yaml
    with:
      iss-path: installer/Hra.iss
      unity-data-dir: Hra_Data      # priečinok s exportmi = obsah installer/game_version.txt
```

V projektovom `.iss` stačí `#define UnityPatcher` pred `#include ...LocalizationInstaller.iss`.
Hotový príklad: repozitár ReplacedCZ.

## Poznámky

- Repozitár musí zostať **verejný**, inak ho workflowy iných repozitárov nemôžu volať.
- `.iss` súbory musia zostať v UTF-8 s BOM (kvôli diakritike).
- Potrebný je Inno Setup 6.5.2 alebo novší (workflow ho na runneri sám aktualizuje).
- Zdieľaný workflow vie pred kompiláciou spustiť vlastný krok (`python-version`, `prebuild`), napr. build patchera.
- Dĺžka zámku: v projektovom `.iss` pred `#include` daj `#define MinutkaSeconds 60`.
- Skrytá skratka **Ctrl+Alt+Shift+Z** zámok okamžite odomkne (na testovanie).
- Písmo Poppins je pod licenciou SIL OFL 1.1 (`assets/fonts/OFL.txt`).
