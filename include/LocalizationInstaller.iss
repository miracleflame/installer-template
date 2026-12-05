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
;  Switch hra v emulatore (mod do load\<TitleID>\<ModFolder>) - namiesto Game* nastav:
;    #define SwitchTitleId    "0400486024DEC000"
;    #define SwitchModFolder  "OoT_CZ"
;    #define SwitchGameBuild   "131072"            ; volitelne - kontrola verzie hry v emulatore
;    #define SwitchGameKeywords "zelda,ocarina"   ; volitelne - slova v nazve dumpu
;    (instalator najde emulator cez include\EmuDetect.iss, bezi bez admin prav
;     a na konci ponukne "Spustit emulator")
;
;  Volitelne: FileSafeName (nazov .exe bez medzier), GameXboxFolder, GameVersion (inak z game_version.txt vedla .iss),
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
#ifndef FileSafeName
  #define FileSafeName StringChange(GameName, " ", "")
#endif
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
#ifdef SwitchTitleId
DefaultDirName={code:EmuDetectDir}
#else
DefaultDirName={code:GameDetectDir}
#endif
AppendDefaultDirName=no
DirExistsWarning=no
UsePreviousAppDir=no
DisableWelcomePage=yes
DisableProgramGroupPage=yes
#ifdef SwitchTitleId
PrivilegesRequired=lowest
#else
PrivilegesRequired=admin
#endif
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
#ifdef SwitchTitleId
  #include TemplateDir + "\include\EmuDetect.iss"
#else
  #include TemplateDir + "\include\GameDetect.iss"
#endif
#ifdef UnityPatcher
  #include TemplateDir + "\include\UnityPatcher.iss"
#endif

#ifndef GameNoRunCheckbox
#ifdef SwitchTitleId
[Run]
Filename: "{code:EmuExePath}"; Description: "{cm:EmuRunAfter}"; Flags: postinstall nowait skipifsilent; Check: EmuHasExe
#else
[CustomMessages]
GameRunAfter=Spustit hru

[Run]
Filename: "{app}\{#GameCheckFile}"; WorkingDir: "{app}"; Description: "{cm:GameRunAfter}"; Flags: postinstall nowait skipifsilent runasoriginaluser
#endif
#endif

[CustomMessages]
