; Priklad projektoveho skriptu pre hru BEZ Unity importu - lokalizacia sa len nakopiruje.
; Patri do repozitara lokalizacie ako installer/<Hra>.iss.
; Unity hry (import do .assets/bundle): pozri ReplacedCZ - #define UnityPatcher
; a vo workflowe unity-data-dir.

#ifndef TemplateDir
  ; pre lokalnu kompilaciu: sablona naklonovana vedla repozitara
  #define TemplateDir "..\..\installer-template"
#endif

#define AppGuid "00000000-0000-0000-0000-000000000000"   ; vygeneruj raz (Tools > Generate GUID) a nemen
#define GameName "Ukazkova hra"
#define GameCheckFile "Game.exe"
#define GameSteamFolder "Ukazkova hra"
#define GameVersion "1.0"
#include TemplateDir + "\include\LocalizationInstaller.iss"

[Files]
Source: "..\data\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
