; Priklad projektoveho skriptu - patri do repozitara lokalizacie,
; napr. ako installer/installer.iss

#ifndef TemplateDir
  ; pre lokalnu kompilaciu: sablona naklonovana vedla repozitara
  #define TemplateDir "..\..\installer-template"
#endif
#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif

#define AppName "Názov hry - čeština"

[Setup]
; AppId vygeneruj raz pre kazdy projekt (Tools > Generate GUID) a uz nemen
AppId={{00000000-0000-0000-0000-000000000000}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=miracleflame
DefaultDirName={autopf}\NazovHry
DisableWelcomePage=yes
DisableProgramGroupPage=yes
WizardStyle=modern dynamic
WizardSizePercent=150
OutputBaseFilename=NazovHry_CZ_{#AppVersion}
Compression=lzma2
SolidCompression=yes

[Languages]
Name: "cz"; MessagesFile: "compiler:Languages\Czech.isl"

; Spolocna prva strana "MINUTKA POCTY A SEBAREFLEXE"
#include TemplateDir + "\include\MinutkaPocty.iss"

[Files]
Source: "..\data\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
