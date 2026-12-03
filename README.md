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

## Zapojenie do repozitára lokalizácie

1. Skopíruj `example/installer/installer.iss` do `installer/installer.iss` a uprav názov, `AppId`, cieľový priečinok a `[Files]`.
2. Skopíruj `example/.github/workflows/release-installer.yml` do `.github/workflows/`.
3. Vydanie: `git tag v1.0.0` a `git push origin v1.0.0`. Hotové `.exe` sa priloží k Release.

## Poznámky

- Repozitár musí zostať **verejný**, inak ho workflowy iných repozitárov nemôžu volať.
- `.iss` súbory musia zostať v UTF-8 s BOM (kvôli diakritike).
- Potrebný je Inno Setup 6.5.2 alebo novší (workflow ho na runneri sám aktualizuje).
- Zdieľaný workflow vie pred kompiláciou spustiť vlastný krok (`python-version`, `prebuild`), napr. build patchera.
- Dĺžka zámku: v projektovom `.iss` pred `#include` daj `#define MinutkaSeconds 60`.
- Písmo Poppins je pod licenciou SIL OFL 1.1 (`assets/fonts/OFL.txt`).
