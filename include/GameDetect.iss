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

function GameDirOk(const Dir: String): Boolean;
begin
  Result := (Dir <> '') and FileExists(AddBackslash(Dir) + '{#GameCheckFile}');
end;

function GameUnescapeJson(const S: String): String;
begin
  Result := S;
  StringChangeEx(Result, '\\', '\', True);
  StringChangeEx(Result, '\/', '/', True);
end;

{ Najde dalsi vyskyt "Key": "value" (JSON) alebo "Key"  "value" (VDF),
  vrati value a z Rest odstrani vsetko az po nu. Prazdny vysledok = uz nic. }
function GameNextValue(var Rest: String; const Key: String): String;
var
  P: Integer;
begin
  Result := '';
  P := Pos('"' + Key + '"', Rest);
  if P = 0 then begin Rest := ''; Exit; end;
  Delete(Rest, 1, P + Length(Key) + 1);
  P := Pos('"', Rest);
  if P = 0 then begin Rest := ''; Exit; end;
  Delete(Rest, 1, P);
  P := Pos('"', Rest);
  if P = 0 then begin Rest := ''; Exit; end;
  Result := GameUnescapeJson(Copy(Rest, 1, P - 1));
  Delete(Rest, 1, P);
end;

function GameFindSteam: String;
var
  SteamPath, Vdf, Lib, Dir, Rest: String;
  Content: AnsiString;
begin
  Result := '';
  if '{#GameSteamFolder}' = '' then Exit;
  if not RegQueryStringValue(HKCU, 'Software\Valve\Steam', 'SteamPath', SteamPath) then
    if not RegQueryStringValue(HKLM32, 'SOFTWARE\Valve\Steam', 'InstallPath', SteamPath) then
      SteamPath := ExpandConstant('{commonpf32}\Steam');
  StringChangeEx(SteamPath, '/', '\', True);
  Dir := AddBackslash(SteamPath) + 'steamapps\common\{#GameSteamFolder}';
  if GameDirOk(Dir) then begin Result := Dir; Exit; end;
  Vdf := AddBackslash(SteamPath) + 'steamapps\libraryfolders.vdf';
  if not LoadStringFromFile(Vdf, Content) then Exit;
  Rest := String(Content);
  while Rest <> '' do
  begin
    Lib := GameNextValue(Rest, 'path');
    if Lib = '' then Break;
    Dir := AddBackslash(Lib) + 'steamapps\common\{#GameSteamFolder}';
    if GameDirOk(Dir) then begin Result := Dir; Exit; end;
  end;
end;

function GameFindGog: String;
var
  Keys: TArrayOfString;
  I: Integer;
  Name, Path: String;
begin
  Result := '';
  if '{#GameTitle}' = '' then Exit;
  if not RegGetSubkeyNames(HKLM32, 'SOFTWARE\GOG.com\Games', Keys) then Exit;
  for I := 0 to GetArrayLength(Keys) - 1 do
    if RegQueryStringValue(HKLM32, 'SOFTWARE\GOG.com\Games\' + Keys[I], 'gameName', Name) and
       (CompareText(Name, '{#GameTitle}') = 0) and
       RegQueryStringValue(HKLM32, 'SOFTWARE\GOG.com\Games\' + Keys[I], 'path', Path) and
       GameDirOk(Path) then
    begin
      Result := Path;
      Exit;
    end;
end;

function GameFindEpic: String;
var
  Dir, Name, Loc, Rest: String;
  FindRec: TFindRec;
  Content: AnsiString;
begin
  Result := '';
  if '{#GameTitle}' = '' then Exit;
  Dir := ExpandConstant('{commonappdata}\Epic\EpicGamesLauncher\Data\Manifests\');
  if not FindFirst(Dir + '*.item', FindRec) then Exit;
  try
    repeat
      if LoadStringFromFile(Dir + FindRec.Name, Content) then
      begin
        Rest := UTF8Decode(Content);
        Name := GameNextValue(Rest, 'DisplayName');
        Rest := UTF8Decode(Content);
        Loc := GameNextValue(Rest, 'InstallLocation');
        StringChangeEx(Loc, '/', '\', True);
        if (CompareText(Name, '{#GameTitle}') = 0) and GameDirOk(Loc) then
        begin
          Result := Loc;
          Exit;
        end;
      end;
    until not FindNext(FindRec);
  finally
    FindClose(FindRec);
  end;
end;

function GameFindXbox: String;
var
  I: Integer;
  Dir: String;
begin
  Result := '';
  if '{#GameXboxFolder}' = '' then Exit;
  for I := Ord('C') to Ord('Z') do
  begin
    Dir := Chr(I) + ':\XboxGames\{#GameXboxFolder}\Content';
    if GameDirOk(Dir) then begin Result := Dir; Exit; end;
  end;
end;

procedure GameDetectRun;
begin
  if GameDetectDone then Exit;
  GameDetectDone := True;
  GameDetectedDir := GameFindSteam;
  GameDetectedStore := 'Steam';
  if GameDetectedDir = '' then begin GameDetectedDir := GameFindGog; GameDetectedStore := 'GOG'; end;
  if GameDetectedDir = '' then begin GameDetectedDir := GameFindEpic; GameDetectedStore := 'Epic'; end;
  if GameDetectedDir = '' then begin GameDetectedDir := GameFindXbox; GameDetectedStore := 'Xbox / Game Pass'; end;
  if GameDetectedDir = '' then GameDetectedStore := '';
  if GameDetectedDir <> '' then
    Log('GameDetect: ' + GameDetectedStore + ' -> ' + GameDetectedDir)
  else
    Log('GameDetect: hra nenalezena');
end;

function GameDetectDir(Param: String): String;
begin
  GameDetectRun;
  if GameDetectedDir <> '' then
    Result := GameDetectedDir
  else
    Result := ExpandConstant('{commonpf}\{#GameSteamFolder}');
end;

<event('CurPageChanged')>
procedure GameDetectCurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpSelectDir then
  begin
    GameDetectRun;
    if GameDetectedDir <> '' then
      WizardForm.SelectDirBrowseLabel.Caption := FmtMessage(CustomMessage('GameDetectFound'), [GameDetectedStore])
    else
      WizardForm.SelectDirBrowseLabel.Caption := FmtMessage(CustomMessage('GameDetectNotFound'), ['{#GameCheckFile}']);
  end;
end;

<event('NextButtonClick')>
function GameDetectNextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpSelectDir) and not GameDirOk(WizardDirValue) then
  begin
    SuppressibleMsgBox(FmtMessage(CustomMessage('GameDetectWrongDir'), ['{#GameCheckFile}']),
      mbError, MB_OK, IDOK);
    Result := False;
  end;
end;

{ Koniec suboru: dalsia sekcia musi byt mimo [Code], inak by BOM dalsieho #include skoncil v Pascal kode. }
[CustomMessages]
