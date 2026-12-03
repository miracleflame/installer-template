; ============================================================================
;  UnityPatcher.iss  -  instalacia cestiny do Unity hry pomocou cz_patcher.exe
;  (tools/unity_patcher; build cez tools/unity_patcher/build.ps1)
;
;  Co robi:
;   - po vybere priecinka hry spusti "cz_patcher version" (cca 1 s) a pri inej
;     verzii hry nepusti dalej
;   - na strane "Priprava k instalacii" spusti import s progres barom
;   - zalohuje originaly do <hra>\_CZ_backup, odinstalacia ich vrati
;     (len ak hru medzitym neaktualizovali)
;
;  V projektovom .iss PRED #include:
;    #define GameCheckFile    "Replaced.exe"          ; (zdielane s GameDetect.iss)
;    #define PatcherGameVersion "1.1.4.0 (1349)"      ; len na zobrazenie v chybovej hlaske
;    #define PatcherBuildDir  "_build"                ; vystup build.ps1 (relativne k .iss)
;  a v [Setup]: UninstallFilesDir={app}\_CZ
;  Projekt NESMIE mat vlastnu funkciu PrepareToInstall.
; ============================================================================

#ifndef PatcherBuildDir
  #define PatcherBuildDir "_build"
#endif
#ifndef PatcherGameVersion
  #define PatcherGameVersion "?"
#endif

[Files]
Source: "{#PatcherBuildDir}\patcher\*"; DestDir: "{tmp}\patcher"; Flags: dontcopy recursesubdirs createallsubdirs
Source: "{#PatcherBuildDir}\data\*"; DestDir: "{tmp}\patcher\data"; Flags: dontcopy recursesubdirs createallsubdirs

[CustomMessages]
PatcherPatching=Importuji češtinu do herních souborů, chvíli strpení...
PatcherVersionError=Čeština je určena pro verzi hry {#PatcherGameVersion}, ale nainstalovaná hra má jinou verzi.%n%nPokud se hra mezitím aktualizovala, počkejte prosím na novou verzi češtiny.%n%nPodrobnosti: %1
PatcherError=Import češtiny selhal (kód %1).%n%nHra nebyla změněna, nebo lze původní soubory obnovit odinstalací.%n%nPodrobnosti: %2
PatcherFiles=Do souborů hry nelze zapisovat. Není hra spuštěná? Ukončete ji a spusťte instalaci znovu.%n%nPodrobnosti: %1

[Code]
var
  PatcherLastLine: String;
  PatcherBar: TNewProgressBar;
  PatcherExtracted: Boolean;

procedure PatcherOnLog(const S: String; const Error, FirstLine: Boolean);
begin
  if Copy(S, 1, 4) = '@@P ' then
  begin
    if PatcherBar <> nil then
      PatcherBar.Position := StrToIntDef(Trim(Copy(S, 5, 10)), PatcherBar.Position);
  end
  else if Trim(S) <> '' then
  begin
    PatcherLastLine := S;
    WizardForm.PreparingLabel.Caption := CustomMessage('PatcherPatching') + #13#10#13#10 + S;
  end;
end;

procedure PatcherExtract;
begin
  if not PatcherExtracted then
  begin
    ExtractTemporaryFiles('{tmp}\patcher\*');
    PatcherExtracted := True;
  end;
end;

{ Spusti patcher; vrati prazdny retazec alebo text chyby pre uzivatela. }
function PatcherRunPatcher(const Command: String): String;
var
  ResultCode: Integer;
  Params: String;
begin
  Result := '';
  PatcherLastLine := '';
  PatcherExtract;
  Params := Command + ' --game "' + WizardDirValue + '"' +
            ' --data "' + ExpandConstant('{tmp}\patcher\data') + '"' +
            ' --backup "' + AddBackslash(WizardDirValue) + '_CZ_backup"';
  Log('Patcher: ' + Params);
  if not ExecAndLogOutput(ExpandConstant('{tmp}\patcher\cz_patcher.exe'), Params,
    ExpandConstant('{tmp}\patcher'), SW_HIDE, ewWaitUntilTerminated, ResultCode, @PatcherOnLog) then
    Result := FmtMessage(CustomMessage('PatcherError'), ['exec', SysErrorMessage(ResultCode)])
  else if ResultCode = 2 then
    Result := FmtMessage(CustomMessage('PatcherVersionError'), [PatcherLastLine])
  else if ResultCode = 3 then
    Result := FmtMessage(CustomMessage('PatcherFiles'), [PatcherLastLine])
  else if ResultCode <> 0 then
    Result := FmtMessage(CustomMessage('PatcherError'), [IntToStr(ResultCode), PatcherLastLine]);
end;

{ Kontrola verzie hry hned po vybere priecinka (trva cca 1-2 s). }
<event('NextButtonClick')>
function PatcherNextButtonClick(CurPageID: Integer): Boolean;
var
  Err: String;
begin
  Result := True;
  if (CurPageID = wpSelectDir) and FileExists(AddBackslash(WizardDirValue) + '{#GameCheckFile}') then
  begin
    WizardForm.NextButton.Enabled := False;
    try
      Err := PatcherRunPatcher('version');
    finally
      WizardForm.NextButton.Enabled := True;
    end;
    if Err <> '' then
    begin
      SuppressibleMsgBox(Err, mbError, MB_OK, IDOK);
      Result := False;
    end;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  WizardForm.PreparingLabel.Caption := CustomMessage('PatcherPatching');
  WizardForm.PreparingLabel.Visible := True;
  PatcherBar := TNewProgressBar.Create(WizardForm);
  PatcherBar.Parent := WizardForm.PreparingPage;
  PatcherBar.Left := WizardForm.PreparingLabel.Left;
  PatcherBar.Width := WizardForm.PreparingPage.Width - PatcherBar.Left - ScaleX(8);
  PatcherBar.Height := ScaleY(18);
  PatcherBar.Top := WizardForm.PreparingPage.Height - PatcherBar.Height - ScaleY(16);
  PatcherBar.Min := 0;
  PatcherBar.Max := 100;
  Result := PatcherRunPatcher('install');
  if Result <> '' then
    PatcherBar.Visible := False;
end;

{ Odinstalacia: vrati zalohovane originaly, ale len tie, ktore su stale nami
  upravene (ak hru medzitym aktualizovali, nove subory hry sa nechaju). }
procedure PatcherRestoreBackup;
var
  Backup, Line, Rel, Digest, Src, Dst: String;
  Lines: TArrayOfString;
  I, P: Integer;
begin
  Backup := ExpandConstant('{app}\_CZ_backup\');
  if not LoadStringsFromFile(Backup + 'restore.txt', Lines) then Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    Line := Trim(Lines[I]);
    P := Pos('|', Line);
    if P = 0 then Continue;
    Rel := Copy(Line, 1, P - 1);
    Digest := Copy(Line, P + 1, MaxInt);
    Src := Backup + Rel;
    Dst := ExpandConstant('{app}\') + Rel;
    if not FileExists(Src) then Continue;
    if (Digest <> '') and FileExists(Dst) and (CompareText(GetSHA1OfFile(Dst), Digest) <> 0) then
    begin
      Log('Preskoceno (hra aktualizovana): ' + Rel);
      Continue;
    end;
    if CopyFile(Src, Dst, False) then
      Log('Obnoveno: ' + Rel)
    else
      Log('CHYBA obnovy: ' + Rel);
  end;
  DelTree(Backup, True, True, True);
end;

<event('CurUninstallStepChanged')>
procedure PatcherCurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    PatcherRestoreBackup;
end;

{ Koniec suboru: dalsia sekcia musi byt mimo [Code], inak by BOM dalsieho #include skoncil v Pascal kode. }
[CustomMessages]
