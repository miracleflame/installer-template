; ============================================================================
;  EmuDetect.iss  -  najde Switch emulator hraca a prednastavi priecinok modu
;  <load>\<TitleID>\<ModFolder>  (yuzu-rodina: Fritchii, Eden, Citron, Sudachi,
;  Suyu, Torzu, Eglantine, yuzu)  alebo  mods\contents\<TitleID>\<ModFolder>  (Ryujinx).
;
;  V projektovom .iss PRED #include LocalizationInstaller.iss zadefinuj:
;    #define SwitchTitleId    "0400486024DEC000"   ; Title ID hry
;    #define SwitchModFolder  "OoT_CZ"             ; nazov priecinka modu
;    #define SwitchGameVersion "1.1.1"             ; (volitelne) verzia hry, pre ktoru je preklad;
;                                                   overi sa z cache emulatora (cache\game_list\<TitleID>.pv.txt)
;  LocalizationInstaller.iss potom namiesto GameDetect pouzije tento subor.
;
;  Kde hlada (vyhrava kandidat s najvyssim skore):
;    1. predchadzajuca instalacia tohto prekladu (Uninstall\{AppGuid}_is1)        skore 5
;    2. Uninstall polozky v registroch (DisplayName zacina nazvom emulatora)
;    3. zastupcovia (.lnk) na ploche, v Starte a na paneli uloh
;    4. %APPDATA%\<emulator>
;  Portable instalacia = vedla .exe je priecinok user (Ryujinx: portable).
;  Priecinok load sa cita z user\config\qt-config.ini (load_directory=), inak user\load.
;  Skore: 4 = mod uz je nainstalovany, 3 = existuje load\<TitleID>,
;         2 = hra uz bezala (cache\game_list alebo cache\shader), 1 = len emulator.
; ============================================================================

#ifndef SwitchModFolder
  #define SwitchModFolder "CZ"
#endif
#ifndef SwitchGameVersion
  #define SwitchGameVersion ""
#endif

[CustomMessages]
EmuDetectFound=Nalezen emulátor %1. Překlad se nainstaluje do jeho složky s mody - doporučujeme ponechat.
EmuDetectNotFound=Emulátor se nepodařilo najít automaticky. Vyberte jeho složku s mody podle návodu níže.
EmuDetectHint=Překlad patří do složky s mody emulátoru, cesta musí končit takto:%n   ...\load\%1\%2      (Fritchii, Eglantine, Eden, Citron, Sudachi, yuzu...)%n   ...\mods\contents\%1\%2      (Ryujinx)%nSložku s mody otevřete v emulátoru: pravým tlačítkem na hru > Open Mod Data Location (Otevřít umístění dat modů). Podsložku %2 instalátor vytvoří sám.
EmuDetectWrongDir=Cesta musí končit na:%n   \%1\%2%n%nPříklad: E:\Fritchii\user\load\%1\%2
EmuDetectNoLoad=Složka%n   %1%nneexistuje. Opravdu je to složka s mody vašeho emulátoru?%n%nPokračovat i tak?
EmuDetectAlso=Další nalezené: %1
EmuDetectPrev=Nalezena předchozí instalace překladu (%1) - doporučujeme ponechat.
EmuDetectPrevUnknown=emulátor neurčen
EmuRunAfter=Spustit emulátor
EmuVerInfo=Překlad je určen pro verzi hry %1.
EmuVerOk=Překlad je určen pro verzi hry %1 - v emulátoru je hra ve stejné verzi.
EmuVerFound=Překlad je určen pro verzi hry %1, ale v emulátoru je hra ve verzi %2!
EmuVerUnknown=Překlad je určen pro verzi hry %1. Verzi hry ověřte v emulátoru ve sloupci Add-ons (Update ...), na jiné verzi nemusí překlad fungovat.
EmuVerMismatch=POZOR - NESOUHLASÍ VERZE HRY!%n%nV emulátoru je hra ve verzi %1, ale tento překlad je pro verzi %2.%n%nNa jiné verzi nemusí překlad fungovat a hra může i spadnout. Stáhněte si překlad pro svou verzi hry, nebo použijte hru ve verzi %2.%n%nPřesto pokračovat?

[Code]
var
  EmuBestDir, EmuBestName, EmuBestExe, EmuFoundNames, EmuPrevName, EmuBestBase: String;
  EmuIsPrev: Boolean;
  EmuBestScore: Integer;
  EmuDone: Boolean;
  EmuHintLabel: TNewStaticText;

function EmuTail: String;
begin
  Result := '\{#SwitchTitleId}\{#SwitchModFolder}';
end;

function EmuNorm(S: String): String;
begin
  S := Trim(S);
  if (Length(S) >= 2) and (Copy(S, 1, 1) = '"') and (Copy(S, Length(S), 1) = '"') then
    S := Copy(S, 2, Length(S) - 2);
  StringChangeEx(S, '/', '\', True);
  while (Length(S) > 3) and (Copy(S, Length(S), 1) = '\') do
    S := Copy(S, 1, Length(S) - 1);
  Result := S;
end;

function EmuEndsWith(const S, Tail: String): Boolean;
begin
  Result := (Length(S) >= Length(Tail)) and
    (CompareText(Copy(S, Length(S) - Length(Tail) + 1, Length(Tail)), Tail) = 0);
end;

{ hodnota Key= z Qt ini (qt-config.ini) }
function EmuIniValue(const IniFile, Key: String): String;
var
  Lines: TArrayOfString;
  I: Integer;
  L: String;
begin
  Result := '';
  if not FileExists(IniFile) then Exit;
  if not LoadStringsFromFile(IniFile, Lines) then Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    L := Trim(Lines[I]);
    if CompareText(Copy(L, 1, Length(Key) + 1), Key + '=') = 0 then
    begin
      Result := EmuNorm(Copy(L, Length(Key) + 2, Length(L)));
      Exit;
    end;
  end;
end;

{ zapocita jeden datovy priecinok emulatora (Base = ...\user alebo %APPDATA%\yuzu) }
procedure EmuConsiderBase(const Name, Exe, Base: String; Ryu: Boolean);
var
  Load, Dir: String;
  Score: Integer;
begin
  if (Base = '') or not DirExists(Base) then Exit;
  if Ryu then
    Load := Base + '\mods\contents'
  else
  begin
    Load := EmuIniValue(Base + '\config\qt-config.ini', 'load_directory');
    if (Load = '') or not DirExists(Load) then Load := Base + '\load';
  end;
  Dir := Load + EmuTail;
  if EmuIsPrev and (CompareText(Dir, EmuBestDir) = 0) then
  begin
    EmuPrevName := Name;
    EmuBestBase := Base;
    if Exe <> '' then EmuBestExe := Exe;
  end;
  Score := 1;
  if FileExists(Base + '\cache\game_list\{#SwitchTitleId}.pv.txt') or
     DirExists(Base + '\cache\shader\{#SwitchTitleId}') or
     DirExists(Base + '\games\{#SwitchTitleId}') then Score := 2;
  if DirExists(Load + '\{#SwitchTitleId}') then Score := 3;
  if DirExists(Dir) then Score := 4;
  Log('EmuDetect: ' + Name + ' skore ' + IntToStr(Score) + ' -> ' + Dir);
  if (Pos(Name, EmuFoundNames) = 0) then
  begin
    if EmuFoundNames <> '' then EmuFoundNames := EmuFoundNames + ', ';
    EmuFoundNames := EmuFoundNames + Name;
  end;
  if (Score > EmuBestScore) or ((Score = EmuBestScore) and (EmuBestExe = '') and (Exe <> '')) then
  begin
    EmuBestScore := Score;
    EmuBestDir := Dir;
    EmuBestBase := Base;
    EmuBestName := Name;
    if Exe <> '' then EmuBestExe := Exe;
  end;
end;

{ priecinok s .exe emulatora: portable (user / portable vedla exe) alebo %APPDATA% }
procedure EmuConsiderAppData(const Name, Folder: String; Ryu: Boolean);
var
  Base: String;
begin
  Base := ExpandConstant('{userappdata}\') + Folder;
  if FileExists(Base + '\config\qt-config.ini') or FileExists(Base + '\Config.json') then
    EmuConsiderBase(Name, '', Base, Ryu)
  else if DirExists(Base) then
    Log('EmuDetect: ' + Base + ' bez konfiguracie - preskakujem');
end;

procedure EmuConsiderInstall(const Name, ExeDir, Exe: String);
var
  Ryu: Boolean;
begin
  if (ExeDir = '') or not DirExists(ExeDir) then Exit;
  Ryu := CompareText(Name, 'Ryujinx') = 0;
  if Ryu and DirExists(ExeDir + '\portable') then
    EmuConsiderBase(Name, Exe, ExeDir + '\portable', True)
  else if (not Ryu) and DirExists(ExeDir + '\user') then
    EmuConsiderBase(Name, Exe, ExeDir + '\user', False)
  else
    EmuConsiderAppData(Name, LowerCase(Name), Ryu);
end;

{ nazov emulatora podla zaciatku textu (DisplayName, nazov .exe / zastupcu) }
const
  EmuCount = 9;

function EmuKnownName(I: Integer): String;
begin
  case I of
    0: Result := 'Fritchii';
    1: Result := 'Eglantine';
    2: Result := 'Eden';
    3: Result := 'Citron';
    4: Result := 'Sudachi';
    5: Result := 'Suyu';
    6: Result := 'Torzu';
    7: Result := 'yuzu';
  else
    Result := 'Ryujinx';
  end;
end;

function EmuMatch(const S: String): String;
var
  I: Integer;
  N: String;
begin
  Result := '';
  for I := 0 to EmuCount - 1 do
  begin
    N := EmuKnownName(I);
    if CompareText(Copy(Trim(S), 1, Length(N)), N) = 0 then
    begin
      Result := N;
      Exit;
    end;
  end;
end;

{ hlada .exe znameho emulatora priamo v priecinku (nezavisle od nazvu v registroch / zastupcu) }
function EmuExeInDir(const Dir: String; var Name, Exe: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (Dir = '') or not DirExists(Dir) then Exit;
  for I := 0 to EmuCount - 1 do
    if FileExists(AddBackslash(Dir) + LowerCase(EmuKnownName(I)) + '.exe') then
    begin
      Name := EmuKnownName(I);
      Exe := AddBackslash(Dir) + LowerCase(EmuKnownName(I)) + '.exe';
      Result := True;
      Exit;
    end;
end;

procedure EmuScanUninstall(RootKey: Integer);
var
  Keys: TArrayOfString;
  I: Integer;
  K, Disp, Loc, Icon, Unins, Name, Exe: String;
begin
  K := 'Software\Microsoft\Windows\CurrentVersion\Uninstall';
  if not RegGetSubkeyNames(RootKey, K, Keys) then Exit;
  for I := 0 to GetArrayLength(Keys) - 1 do
  begin
    Disp := '';
    Loc := '';
    Icon := '';
    Unins := '';
    RegQueryStringValue(RootKey, K + '\' + Keys[I], 'DisplayName', Disp);
    RegQueryStringValue(RootKey, K + '\' + Keys[I], 'InstallLocation', Loc);
    RegQueryStringValue(RootKey, K + '\' + Keys[I], 'DisplayIcon', Icon);
    RegQueryStringValue(RootKey, K + '\' + Keys[I], 'UninstallString', Unins);
    Icon := EmuNorm(Icon);
    if Pos(',', Icon) > 0 then Icon := Copy(Icon, 1, Pos(',', Icon) - 1);
    Unins := RemoveQuotes(Trim(Unins));
    if Pos('.exe', LowerCase(Unins)) > 0 then Unins := Copy(Unins, 1, Pos('.exe', LowerCase(Unins)) + 3);
    Loc := EmuNorm(Loc);
    if Loc = '' then Loc := ExtractFileDir(Icon);
    if Loc = '' then Loc := ExtractFileDir(Unins);
    Name := '';
    Exe := '';
    { 1. v priecinku je .exe emulatora (napr. Fritchii nainstalovany pod nazvom hry) }
    if not EmuExeInDir(Loc, Name, Exe) then
    begin
      { 2. nazov v registroch zacina nazvom emulatora }
      Name := EmuMatch(Disp);
      if (Name <> '') and (CompareText(ExtractFileExt(Icon), '.exe') = 0) and FileExists(Icon) and
         (Pos('unins', LowerCase(ExtractFileName(Icon))) = 0) then Exe := Icon;
    end;
    if Name <> '' then
    begin
      Log('EmuDetect: Uninstall "' + Disp + '" -> ' + Loc);
      EmuConsiderInstall(Name, Loc, Exe);
    end;
  end;
end;

procedure EmuScanLinks(const Folder: String; Depth: Integer);
var
  FindRec: TFindRec;
  Shell, Lnk: Variant;
  Target, Name, Exe: String;
begin
  if not DirExists(Folder) then Exit;
  if FindFirst(Folder + '\*', FindRec) then
  try
    repeat
      if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
      begin
        if (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
        begin
          if Depth > 0 then EmuScanLinks(Folder + '\' + FindRec.Name, Depth - 1);
        end
        else if CompareText(ExtractFileExt(FindRec.Name), '.lnk') = 0 then
        begin
          Target := '';
          try
            Shell := CreateOleObject('WScript.Shell');
            Lnk := Shell.CreateShortcut(Folder + '\' + FindRec.Name);
            Target := Lnk.TargetPath;
          except
            Target := '';
          end;
          if (Target <> '') and (CompareText(ExtractFileExt(Target), '.exe') = 0) and FileExists(Target) then
          begin
            Name := '';
            Exe := '';
            if EmuExeInDir(ExtractFileDir(Target), Name, Exe) then
              EmuConsiderInstall(Name, ExtractFileDir(Target), Exe)
            else
            begin
              Name := EmuMatch(ExtractFileName(Target));
              if Name <> '' then EmuConsiderInstall(Name, ExtractFileDir(Target), Target);
            end;
          end;
        end;
      end;
    until not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
end;

procedure EmuDetectRun;
var
  I: Integer;
  Prev: String;
begin
  if EmuDone then Exit;
  EmuDone := True;
  EmuBestScore := 0;
#ifdef AppGuid
  Prev := '';
  if not RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' + '{' + '{#AppGuid}' + '}_is1', 'Inno Setup: App Path', Prev) then
    RegQueryStringValue(HKLM, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' + '{' + '{#AppGuid}' + '}_is1', 'Inno Setup: App Path', Prev);
  Prev := EmuNorm(Prev);
  if (Prev <> '') and EmuEndsWith(Prev, EmuTail) and DirExists(Prev) then
  begin
    EmuBestDir := Prev;
    EmuIsPrev := True;
    EmuBestScore := 5;
    Log('EmuDetect: predchadzajuca instalacia -> ' + Prev);
  end;
#endif
  EmuScanUninstall(HKCU);
  EmuScanUninstall(HKLM32);
  if IsWin64 then EmuScanUninstall(HKLM64);
  EmuScanLinks(ExpandConstant('{userdesktop}'), 0);
  EmuScanLinks(ExpandConstant('{commondesktop}'), 0);
  EmuScanLinks(ExpandConstant('{userprograms}'), 1);
  EmuScanLinks(ExpandConstant('{commonprograms}'), 1);
  EmuScanLinks(ExpandConstant('{userappdata}\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'), 0);
  { %APPDATA%\<emulator> - len neportable instalacie, ktore tam naozaj maju konfiguraciu
    (portable emulator si tam moze nechat prazdny alebo cudzi priecinok) }
  for I := 0 to EmuCount - 1 do
    EmuConsiderAppData(EmuKnownName(I), EmuKnownName(I), I = EmuCount - 1);
  EmuConsiderAppData('Fritchii', 'frizti', False);
  if EmuBestDir <> '' then
    Log('EmuDetect: vybrany ' + EmuBestName + ' -> ' + EmuBestDir)
  else
    Log('EmuDetect: emulator nenajdeny');
end;

function EmuReplaceAll(S: String; const A, B: String): String;
begin
  StringChangeEx(S, A, B, True);
  Result := S;
end;

function EmuIsDigit(C: String): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

{ vsetky retazce tvaru 1.2.3 z textu oddelene ciarkou }
function EmuVersionsInText(const T: String): String;
var
  I, J, Dots: Integer;
  V: String;
begin
  Result := '';
  I := 1;
  while I <= Length(T) do
  begin
    if EmuIsDigit(Copy(T, I, 1)) and ((I = 1) or not EmuIsDigit(Copy(T, I - 1, 1))) then
    begin
      J := I;
      Dots := 0;
      while (J <= Length(T)) and (EmuIsDigit(Copy(T, J, 1)) or
            ((Copy(T, J, 1) = '.') and (J < Length(T)) and EmuIsDigit(Copy(T, J + 1, 1)))) do
      begin
        if Copy(T, J, 1) = '.' then Dots := Dots + 1;
        J := J + 1;
      end;
      V := Copy(T, I, J - I);
      if (Dots >= 2) and (Pos(',' + V + ',', ',' + Result + ',') = 0) then
      begin
        if Result <> '' then Result := Result + ', ';
        Result := Result + V;
      end;
      I := J;
    end
    else
      I := I + 1;
  end;
end;

{ verzia hry z cache emulatora; Dir = cielovy priecinok modu. '' = nezistene }
function EmuGameVersion(const Dir: String): String;
var
  Base, LoadDir: String;
  Content: AnsiString;
begin
  Result := '';
  LoadDir := Copy(Dir, 1, Length(Dir) - Length(EmuTail));
  Base := ExtractFileDir(LoadDir);
  if not FileExists(Base + '\cache\game_list\{#SwitchTitleId}.pv.txt') then Base := EmuBestBase;
  if (Base <> '') and LoadStringFromFile(Base + '\cache\game_list\{#SwitchTitleId}.pv.txt', Content) then
  begin
    Result := EmuVersionsInText(String(Content));
    Log('EmuDetect: verzia hry z ' + Base + '\cache\game_list -> "' + Result + '"');
  end;
end;

function EmuVersionText(const Dir: String): String;
var
  V: String;
begin
  Result := '';
  if '{#SwitchGameVersion}' = '' then Exit;
  V := EmuGameVersion(Dir);
  if V = '' then
    Result := FmtMessage(CustomMessage('EmuVerUnknown'), ['{#SwitchGameVersion}'])
  else if Pos(',{#SwitchGameVersion},', ',' + EmuReplaceAll(V, ' ', '') + ',') > 0 then
    Result := FmtMessage(CustomMessage('EmuVerOk'), ['{#SwitchGameVersion}'])
  else
    Result := FmtMessage(CustomMessage('EmuVerFound'), ['{#SwitchGameVersion}', V]);
end;

function EmuDetectDir(Param: String): String;
begin
  EmuDetectRun;
  if EmuBestDir <> '' then
    Result := EmuBestDir
  else
    Result := ExpandConstant('{sd}\Emulator\user\load') + EmuTail;
end;

function EmuExePath(Param: String): String;
begin
  Result := EmuBestExe;
end;

function EmuHasExe: Boolean;
begin
  Result := (EmuBestExe <> '') and FileExists(EmuBestExe);
end;

<event('InitializeWizard')>
procedure EmuDetectInitializeWizard;
begin
  EmuHintLabel := TNewStaticText.Create(WizardForm);
  EmuHintLabel.Parent := WizardForm.SelectDirPage;
  EmuHintLabel.Left := 0;
  EmuHintLabel.Top := WizardForm.DirEdit.Top + WizardForm.DirEdit.Height + ScaleY(16);
  EmuHintLabel.Width := WizardForm.SelectDirPage.ClientWidth;
  EmuHintLabel.AutoSize := False;
  EmuHintLabel.WordWrap := True;
  EmuHintLabel.Height := ScaleY(150);
  EmuHintLabel.Caption := FmtMessage(CustomMessage('EmuDetectHint'), ['{#SwitchTitleId}', '{#SwitchModFolder}']);
end;

<event('CurPageChanged')>
procedure EmuDetectCurPageChanged(CurPageID: Integer);
var
  S: String;
begin
  if CurPageID = wpSelectDir then
  begin
    EmuDetectRun;
    if EmuIsPrev then
    begin
      if EmuPrevName = '' then EmuPrevName := CustomMessage('EmuDetectPrevUnknown');
      S := FmtMessage(CustomMessage('EmuDetectPrev'), [EmuPrevName]);
      if EmuFoundNames <> '' then
        S := S + #13#10 + FmtMessage(CustomMessage('EmuDetectAlso'), [EmuFoundNames]);
      WizardForm.SelectDirBrowseLabel.Caption := S;
    end
    else if EmuBestDir <> '' then
    begin
      S := FmtMessage(CustomMessage('EmuDetectFound'), [EmuBestName]);
      if Pos(',', EmuFoundNames) > 0 then
        S := S + #13#10 + FmtMessage(CustomMessage('EmuDetectAlso'), [EmuFoundNames]);
      WizardForm.SelectDirBrowseLabel.Caption := S;
    end
    else
      WizardForm.SelectDirBrowseLabel.Caption := CustomMessage('EmuDetectNotFound');
    S := EmuVersionText(EmuNorm(WizardDirValue));
    if S <> '' then
      EmuHintLabel.Caption := S + #13#10#13#10 +
        FmtMessage(CustomMessage('EmuDetectHint'), ['{#SwitchTitleId}', '{#SwitchModFolder}']);
  end;
end;

<event('NextButtonClick')>
function EmuDetectNextButtonClick(CurPageID: Integer): Boolean;
var
  Dir, LoadDir, V: String;
begin
  Result := True;
  if CurPageID <> wpSelectDir then Exit;
  Dir := EmuNorm(WizardDirValue);
  if not EmuEndsWith(Dir, EmuTail) then
  begin
    SuppressibleMsgBox(FmtMessage(CustomMessage('EmuDetectWrongDir'), ['{#SwitchTitleId}', '{#SwitchModFolder}']),
      mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;
  LoadDir := Copy(Dir, 1, Length(Dir) - Length(EmuTail));
  if not DirExists(LoadDir) then
    Result := SuppressibleMsgBox(FmtMessage(CustomMessage('EmuDetectNoLoad'), [LoadDir]),
      mbConfirmation, MB_YESNO, IDYES) = IDYES;
  if Result and ('{#SwitchGameVersion}' <> '') then
  begin
    V := EmuGameVersion(Dir);
    if (V <> '') and (Pos(',{#SwitchGameVersion},', ',' + EmuReplaceAll(V, ' ', '') + ',') = 0) then
      Result := SuppressibleMsgBox(FmtMessage(CustomMessage('EmuVerMismatch'), [V, '{#SwitchGameVersion}']),
        mbCriticalError, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES;
  end;
end;

{ Koniec suboru: dalsia sekcia musi byt mimo [Code], inak by BOM dalsieho #include skoncil v Pascal kode. }
[CustomMessages]
