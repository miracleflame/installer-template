; ============================================================================
;  MinutkaPocty.iss  -  spolocna prva strana vsetkych instalatorov lokalizacii
;
;  Pouzitie v projektovom .iss (ZA sekciami [Setup] a [Languages]):
;      #include TemplateDir + "\include\MinutkaPocty.iss"
;  Pridava aj 2. stranu s licenciou (content/license.txt) a obrazok na pozadi
;  (assets/background*.png); vypnut: #define MinutkaNoLicense / MinutkaNoBackground.
;  V [Setup] projektu: DisableWelcomePage=yes, WizardStyle=modern dynamic,
;  odporucane WizardSizePercent=150 (aby sa vsetko zmestilo bez zmensenia).
;
;  Strana je zamknuta MinutkaSeconds sekund (predvolene 60) bez viditelneho
;  odpoctu. Tlacidlo ma pocas zamku text MinutkaWaitButton ("Čti..."), potom
;  MinutkaContinueButton. Pri /SILENT a /VERYSILENT sa zamok neuplatni.
;
;  Texty: [CustomMessages] nizsie.  Mena: content/supporters.txt
;  (obrazok assets/supporters.png sa z neho generuje automaticky).
; ============================================================================

#if Ver < EncodeVer(6,5,2)
  #error MinutkaPocty potrebuje Inno Setup 6.5.2 alebo novsi (PNG s priehladnostou)
#endif

#ifndef MinutkaSeconds
  #define MinutkaSeconds 60
#endif

[Setup]
#ifndef MinutkaNoLicense
; druha strana: spolocne licencne podmienky (content/license.txt)
LicenseFile={#TemplateDir}\content\license.txt
#endif
#ifndef MinutkaNoBackground
; vybledly obrazok na pozadi vsetkych stran (svetly / tmavy rezim - WizardStyle=modern dynamic)
WizardBackImageFile={#TemplateDir}\assets\background.png
WizardBackImageFileDynamicDark={#TemplateDir}\assets\background-dark.png
#endif

[Files]
Source: "{#TemplateDir}\assets\supporters.png"; Flags: dontcopy

[CustomMessages]
MinutkaTitle=MINUTKA POCTY A SEBAREFLEXE
MinutkaSubtitle=
MinutkaWaitButton=Čti...
MinutkaContinueButton=Pokračovat
MinutkaText1=Poděkujme společně těm pár příčetným, co vědí, že práci na kvalitních lokalizacích je správné podpořit. Mnozí z nich přestřelili očekávanou částku několikanásobně a dokonce mi bylo řečeno, že češtinu vlastně ani nepotřebují, jen dělají správnou věc.
MinutkaText2=Ano, přesně tak, správnou věc.
MinutkaText3=Každý má čas podívat se na sebe a přehodnotit své konání... co je správné a co je parazitování.%n%nPokud je někomu zatěžko během minuty naskenovat QR platbu a poděkovat částkou na jediný drink, nezbývá mu nic jiného než vydržet ten pohled na sebe v zrcadle...
MinutkaLinkText=Přeskočit na správnou věc...
MinutkaLinkURL=https://lokalizace.net/teams/miracleflame

[Code]
const
  MINUTKA_LOCK_MS = {#MinutkaSeconds} * 1000;

var
  MinutkaPage: TWizardPage;
  MinutkaStartTick: LongWord;
  MinutkaTimerID: LongWord;
  MinutkaUnlocked: Boolean;
  MinutkaHdrSaved: Boolean;
  MinutkaHdrLeft, MinutkaHdrTop, MinutkaHdrWidth, MinutkaHdrHeight, MinutkaHdrSize: Integer;

function MinutkaSetTimer(hWnd, nIDEvent, uElapse, lpTimerFunc: LongWord): LongWord;
  external 'SetTimer@user32.dll stdcall';
function MinutkaKillTimer(hWnd, uIDEvent: LongWord): BOOL;
  external 'KillTimer@user32.dll stdcall';
function MinutkaGetTickCount: LongWord;
  external 'GetTickCount@kernel32.dll stdcall';

procedure MinutkaStopTimer;
begin
  if MinutkaTimerID <> 0 then
  begin
    MinutkaKillTimer(0, MinutkaTimerID);
    MinutkaTimerID := 0;
  end;
end;

procedure MinutkaUnlock;
begin
  MinutkaStopTimer;
  MinutkaUnlocked := True;
  if WizardForm.CurPageID = MinutkaPage.ID then
  begin
    WizardForm.NextButton.Caption := CustomMessage('MinutkaContinueButton');
    WizardForm.NextButton.Enabled := True;
  end;
end;

procedure MinutkaOnTimer(Wnd, Msg, IDEvent, Time: LongWord);
begin
  if MinutkaGetTickCount - MinutkaStartTick >= MINUTKA_LOCK_MS then
    MinutkaUnlock;
end;

procedure MinutkaLinkClick(Sender: TObject);
var
  ErrorCode: Integer;
begin
  ShellExecAsOriginalUser('open', CustomMessage('MinutkaLinkURL'), '', '',
    SW_SHOWNORMAL, ewNoWait, ErrorCode);
end;

function MinutkaLabel(const Text: String; Top: Integer; Bold: Boolean): TNewStaticText;
begin
  Result := TNewStaticText.Create(MinutkaPage);
  Result.Parent := MinutkaPage.Surface;
  Result.AutoSize := False;
  Result.WordWrap := True;
  Result.Alignment := taCenter;
  Result.Left := 0;
  Result.Top := Top;
  Result.Width := MinutkaPage.SurfaceWidth;
  if Bold then
    Result.Font.Style := [fsBold, fsItalic];
  Result.Caption := Text;
  Result.AdjustHeight;
end;

{ Skryta skratka Ctrl+Alt+Shift+Z: okamzite odomkne stranu (na testovanie). }
procedure MinutkaKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = Ord('Z')) and (ssCtrl in Shift) and (ssAlt in Shift) and (ssShift in Shift) and
     not MinutkaUnlocked then
  begin
    Log('Minutka: odomknute skratkou');
    MinutkaUnlock;
    Key := 0;
  end;
end;

<event('InitializeWizard')>
procedure MinutkaInitializeWizard;
var
  T1, T2, T3, Link: TNewStaticText;
  Img: TBitmapImage;
  Gap, Y, ImgW, ImgH, PngW, PngH, Free: Integer;
begin
  WizardForm.KeyPreview := True;
  WizardForm.OnKeyDown := @MinutkaKeyDown;
  MinutkaPage := CreateCustomPage(wpWelcome,
    CustomMessage('MinutkaTitle'), CustomMessage('MinutkaSubtitle'));
  Gap := ScaleY(8);

  T1 := MinutkaLabel(CustomMessage('MinutkaText1'), 0, False);
  T2 := MinutkaLabel(CustomMessage('MinutkaText2'), T1.Top + T1.Height + Gap, True);

  ExtractTemporaryFile('supporters.png');
  Img := TBitmapImage.Create(MinutkaPage);
  Img.Parent := MinutkaPage.Surface;
  Img.PngImage.LoadFromFile(ExpandConstant('{tmp}\supporters.png'));
  Img.Stretch := True;
  { priehladne miesta sa vyplnia farbou stranky (svetly aj tmavy rezim) }
#ifdef MinutkaNoBackground
  Img.BackColor := MinutkaPage.Surface.Color;
#else
  Img.BackColor := clNone;
#endif
  PngW := Img.PngImage.Width;
  PngH := Img.PngImage.Height;
  ImgW := MinutkaPage.SurfaceWidth;
  ImgH := ImgW * PngH div PngW;
  Img.Top := T2.Top + T2.Height + Gap;

  T3 := MinutkaLabel(CustomMessage('MinutkaText3'), 0, False);

  Link := MinutkaLabel(CustomMessage('MinutkaLinkText'), 0, False);
  Link.Font.Style := [fsUnderline, fsBold];
  Link.Font.Color := clHotLight;
  Link.Cursor := crHand;
  { odkaz len tak siroky ako text, aby sa nedalo kliknut vedla }
  Link.AutoSize := True;
  Link.WordWrap := False;
  Link.Left := (MinutkaPage.SurfaceWidth - Link.Width) div 2;
  Link.OnClick := @MinutkaLinkClick;

  { Ak by sa vsetko nezmestilo, zmensi obrazok (zachova pomer stran). }
  Free := MinutkaPage.SurfaceHeight - Img.Top - Gap - T3.Height - Gap - Link.Height;
  if ImgH > Free then
  begin
    ImgH := Free;
    if ImgH < ScaleY(60) then
      ImgH := ScaleY(60);
    ImgW := ImgH * PngW div PngH;
  end;
  Img.SetBounds((MinutkaPage.SurfaceWidth - ImgW) div 2, Img.Top, ImgW, ImgH);

  Y := Img.Top + ImgH + Gap;
  T3.Top := Y;
  Link.Top := T3.Top + T3.Height + Gap;
end;

{ Nadpis strany: vacsi a vycentrovany cez celu sirku hlavicky; na ostatnych
  stranach sa hlavicka vrati do povodneho stavu. }
procedure MinutkaStyleHeader(Big: Boolean);
var
  L: TNewStaticText;
begin
  L := WizardForm.PageNameLabel;
  if not MinutkaHdrSaved then
  begin
    MinutkaHdrLeft := L.Left;
    MinutkaHdrTop := L.Top;
    MinutkaHdrWidth := L.Width;
    MinutkaHdrHeight := L.Height;
    MinutkaHdrSize := L.Font.Size;
    MinutkaHdrSaved := True;
  end;
  WizardForm.PageDescriptionLabel.Visible := not Big;
  WizardForm.WizardSmallBitmapImage.Visible := not Big;
  if Big then
  begin
    L.Font.Size := MinutkaHdrSize + 9;
    L.Alignment := taCenter;
    L.WordWrap := False;
    L.Left := ScaleX(8);
    L.Width := WizardForm.MainPanel.ClientWidth - ScaleX(16);
    L.AdjustHeight;
    L.Top := (WizardForm.MainPanel.ClientHeight - L.Height) div 2;
  end
  else
  begin
    L.Font.Size := MinutkaHdrSize;
    L.Alignment := taLeftJustify;
    L.SetBounds(MinutkaHdrLeft, MinutkaHdrTop, MinutkaHdrWidth, MinutkaHdrHeight);
  end;
end;

<event('CurPageChanged')>
procedure MinutkaCurPageChanged(CurPageID: Integer);
begin
  MinutkaStyleHeader(CurPageID = MinutkaPage.ID);
  if WizardSilent then
    Exit;
  if CurPageID = MinutkaPage.ID then
  begin
    if MinutkaUnlocked then
      WizardForm.NextButton.Caption := CustomMessage('MinutkaContinueButton')
    else
    begin
      WizardForm.NextButton.Enabled := False;
      WizardForm.NextButton.Caption := CustomMessage('MinutkaWaitButton');
      if MinutkaTimerID = 0 then
      begin
        MinutkaStartTick := MinutkaGetTickCount;
        MinutkaTimerID := MinutkaSetTimer(0, 0, 500, CreateCallback(@MinutkaOnTimer));
      end;
    end;
  end;
end;

<event('NextButtonClick')>
function MinutkaNextButtonClick(CurPageID: Integer): Boolean;
begin
  { Poistka aj proti klavese Enter. }
  Result := WizardSilent or (CurPageID <> MinutkaPage.ID) or MinutkaUnlocked;
end;

<event('DeinitializeSetup')>
procedure MinutkaDeinitializeSetup;
begin
  MinutkaStopTimer;
end;

{ Koniec suboru: dalsia sekcia musi byt mimo [Code], inak by BOM dalsieho #include skoncil v Pascal kode. }
[CustomMessages]
