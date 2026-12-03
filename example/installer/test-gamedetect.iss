; Len na test kompilacie GameDetect.iss v CI (Replaced ako priklad).
#ifndef TemplateDir
  #define TemplateDir "..\..\installer-template"
#endif
#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif
#define GameCheckFile "Replaced.exe"
#define GameSteamFolder "REPLACED"
#define GameTitle "Replaced"

[Setup]
AppId={{6B0E8C31-1D8F-4C55-9E0C-7A3F2B9D1E10}
AppName=GameDetect test
AppVersion={#AppVersion}
DefaultDirName={code:GameDetectDir}
AppendDefaultDirName=no
DirExistsWarning=no
DisableWelcomePage=yes
WizardStyle=modern
WizardSizePercent=150
OutputBaseFilename=GameDetectTest_{#AppVersion}
Uninstallable=no

[Languages]
Name: "cz"; MessagesFile: "compiler:Languages\Czech.isl"

#include TemplateDir + "\include\MinutkaPocty.iss"
#include TemplateDir + "\include\GameDetect.iss"

[Files]
Source: "..\data\README.txt"; DestDir: "{app}\_GameDetectTest"

#expr SaveToFile(AddBackslash(SourcePath) + "Preprocessed.iss")
