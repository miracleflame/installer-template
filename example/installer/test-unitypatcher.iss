; Test kompilacie LocalizationInstaller.iss (+ UnityPatcher) v CI. _build vytvori CI ako atrapu.
#ifndef TemplateDir
  #define TemplateDir "..\..\installer-template"
#endif
#define AppGuid "6B0E8C31-1D8F-4C55-9E0C-7A3F2B9D1E10"
#define GameName "Replaced"
#define GameCheckFile "Replaced.exe"
#define GameSteamFolder "REPLACED"
#define GameVersion "1.1.4.0 (1349)"
#define UnityPatcher
#include TemplateDir + "\include\LocalizationInstaller.iss"
