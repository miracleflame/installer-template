; ============================================================================
;  LocalizationInstaller.iss  -  kompletny instalator lokalizacie z jedneho #include
;
;  Projektovy .iss (napr. installer/Hra.iss) obsahuje len nastavenia:
;
;    #define AppGuid          "3C7A9E52-5B1D-4F2E-A6C8-1E0D9B47F2A3"   ; raz vygenerovat, nemenit
;    #define GameName         "Replaced"            ; zobrazovany nazov hry
;    #define GameCheckFile    "Replaced.exe"        ; subor v priecinku hry (aj pre "Spustit hru")
;    #define GameSteamFolder  "REPLACED"            ; steamapps\common\<toto>
;    #define GameTitle        "Replaced"            ; nazov v GOG / Epic
;    #define UnityPatcher                           ; import cez cz_patcher (Unity hry)
;    #include TemplateDir + "\include\LocalizationInstaller.iss"
;
;  Volitelne: GameXboxFolder, GameVersion (inak z game_version.txt vedla .iss),
;  AppPublisher, AppPublisherURL, MinutkaNoLicense, MinutkaNoBackground,
;  GameNoRunCheckbox. Pre hry bez UnityPatcher pridaj vlastnu sekciu [Files]
;  za #include (DestDir: "{app}\...").
; ============================================================================

#if Ver < EncodeVer(6,7,0)
  #error LocalizationInstaller potrebuje Inno Setup 6.7.0 alebo novsi
#endif
#ifndef TemplateDir
  #define TemplateDir "..\..\installer-template"
#endif
#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif
#ifndef GameVersion
  #define GameVersionFile AddBackslash(SourcePath) + "game_version.txt"
  #if FileExists(GameVersionFile)
    #define FH FileOpen(GameVersionFile)
    #define GameVersion Trim(FileRead(FH))
    #expr FileClose(FH)
  #else
    #define GameVersion ""
  #endif
#endif
#ifndef AppPublisher
  #define AppPublisher "miracleflame"
#endif
#ifndef AppPublisherURL
  #define AppPublisherURL "https://lokalizace.net/teams/miracleflame"
#endif
#ifndef GameTitle
  #define GameTitle GameName
#endif
#define AppTitle GameName + " - čeština"
#define FileSafeName StringChange(GameName, " ", "")
#ifdef UnityPatcher
  #define PatcherGameVersion GameVersion
#endif

[Setup]
AppId={{{#AppGuid}}
AppName={#AppTitle}
AppVersion={#AppVersion}
#if GameVersion != ""
AppVerName={#AppTitle} {#AppVersion} (hra {#GameVersion})
#else
AppVerName={#AppTitle} {#AppVersion}
#endif
AppPublisher={#AppPublisher}
AppPublisherURL={#AppPublisherURL}
DefaultDirName={code:GameDetectDir}
AppendDefaultDirName=no
DirExistsWarning=no
UsePreviousAppDir=no
DisableWelcomePage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=admin
WizardStyle=modern dynamic
WizardSizePercent=150
UninstallFilesDir={app}\_CZ
UninstallDisplayName={#AppTitle}
OutputBaseFilename={#FileSafeName}_CZ_{#AppVersion}
Compression=lzma2/max
SolidCompression=yes

[Languages]
Name: "cz"; MessagesFile: "compiler:Languages\Czech.isl"

#include TemplateDir + "\include\MinutkaPocty.iss"
#include TemplateDir + "\include\GameDetect.iss"
#ifdef UnityPatcher
  #include TemplateDir + "\include\UnityPatcher.iss"
#endif

#ifndef GameNoRunCheckbox
[CustomMessages]
GameRunAfter=Spustit hru

[Run]
Filename: "{app}\{#GameCheckFile}"; WorkingDir: "{app}"; Description: "{cm:GameRunAfter}"; Flags: postinstall nowait skipifsilent runasoriginaluser
#endif

[CustomMessages]
