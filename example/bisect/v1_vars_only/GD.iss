; ============================================================================
;  GameDetect.iss  -  najde instalaciu hry (Steam / GOG / Epic / Xbox Game Pass)
;  a prednastavi ju ako cielovy priecinok.
;
;  V projektovom .iss PRED #include zadefinuj:
;    #define GameCheckFile    "Replaced.exe"   ; subor, ktory musi byt v priecinku hry
;    #define GameSteamFolder  "REPLACED"       ; steamapps\common\<toto>
;    #define GameTitle        "Replaced"       ; nazov v GOG / Epic (bez ohladu na velkost pismen)
;    #define GameXboxFolder   "REPLACED"       ; <disk>:\XboxGames\<toto>\Content   (volitelne)
;  a v [Setup]:
;    DefaultDirName={code:GameDetectDir}
;    AppendDefaultDirName=no
;    DirExistsWarning=no
;
;  Na strane vyberu priecinka sa zobrazi, kde sa hra nasla, a instalator
;  nepusti dalej, ak v zvolenom priecinku chyba GameCheckFile.
; ============================================================================

#ifndef GameSteamFolder
  #define GameSteamFolder ""
#endif
#ifndef GameTitle
  #define GameTitle ""
#endif
#ifndef GameXboxFolder
  #define GameXboxFolder GameSteamFolder
#endif

[CustomMessages]
GameDetectFound=Hra nalezena (%1). Doporučujeme ponechat tuto složku.
GameDetectNotFound=Hru se nepodařilo najít automaticky. Vyberte složku, ve které je soubor %1.
GameDetectWrongDir=Ve zvolené složce není soubor %1.%n%nVyberte složku, do které je hra nainstalovaná.

[Code]
var
  GameDetectedDir: String;
  GameDetectedStore: String;
  GameDetectDone: Boolean;

