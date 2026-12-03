; Len na test kompilacie GameDetect.iss + UnityPatcher.iss v CI (Replaced ako priklad).
; _build vytvori CI ako prazdnu atrapu.
#ifndef TemplateDir
  #define TemplateDir "..\..\installer-template"
#endif
#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif
#define GameCheckFile "Replaced.exe"
#define GameSteamFolder "REPLACED"
#define GameTitle "Replaced"
#define PatcherGameVersion "1.1.4.0 (1349)"
#define PatcherBuildDir "_build"

[Setup]
AppId={{6B0E8C31-1D8F-4C55-9E0C-7A3F2B9D1E10}
AppName=UnityPatcher test
AppVersion={#AppVersion}
DefaultDirName={code:GameDetectDir}
AppendDefaultDirName=no
DirExistsWarning=no
DisableWelcomePage=yes
WizardStyle=modern dynamic
WizardSizePercent=150
OutputBaseFilename=UnityPatcherTest_{#AppVersion}
UninstallFilesDir={app}\_CZ

[Languages]
Name: "cz"; MessagesFile: "compiler:Languages\Czech.isl"

#include TemplateDir + "\include\MinutkaPocty.iss"
#include TemplateDir + "\include\GameDetect.iss"
#include TemplateDir + "\include\UnityPatcher.iss"


