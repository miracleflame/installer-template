; Len na test kompilacie EmuDetect.iss v CI (Switch mod v emulatore; OoT CZ ako priklad).
#ifndef TemplateDir
  #define TemplateDir "..\..\installer-template"
#endif
#define AppGuid "9E3B6C1A-4F27-4D8B-B5A0-2C61E7F0D934"
#define GameName "EmuDetect test"
#define FileSafeName "EmuDetectTest"
#define SwitchTitleId "0400486024DEC000"
#define SwitchModFolder "OoT_CZ"
#include TemplateDir + "\include\LocalizationInstaller.iss"

[Files]
Source: "..\data\README.txt"; DestDir: "{app}\romfs"
