; Canto - Inno Setup script (builds Canto-Setup.exe, a SMALL "web" installer)
;
; The installer itself only contains two tiny files (bootstrap.ps1 and launcher.py).
; At install time bootstrap.ps1 downloads Python, ffmpeg, PyTorch (GPU or CPU), the libraries
; and the latest Canto release from GitHub. See installer/MAINTAINER.md.
;
; Build:  open this file with Inno Setup 6 (https://jrsoftware.org/isinfo.php) and press Compile,
;         or run:  ISCC.exe installer\Canto.iss      -> installer\Output\Canto-Setup.exe

#define AppName "Canto"
#define AppVer  "1.0.0"
; GitHub "owner/repository" that publishes the releases (change it if you rename the repository)
#define Repo    "ulissefaidate/SongMe"

[Setup]
AppId={{FB55F0AF-FB04-4837-BD05-77745D0DF650}
AppName={#AppName}
AppVersion={#AppVer}
; per-user install: no administrator rights needed, and updates can write to the folder
DefaultDirName={localappdata}\Canto
DefaultGroupName=Canto
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputBaseFilename=Canto-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayName=Canto

[Languages]
Name: "it"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "reinstall"; Description: "Reinstalla da zero i componenti (solo se qualcosa non funziona)"; Flags: unchecked

[Dirs]
Name: "{app}\data"

[Files]
Source: "bootstrap.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion
Source: "launcher.py";   DestDir: "{app}";           Flags: ignoreversion

[Icons]
; the shortcuts start the launcher with the private pythonw.exe (no console window)
Name: "{autoprograms}\Canto"; Filename: "{app}\env\python\pythonw.exe"; Parameters: """{app}\launcher.py"""; WorkingDir: "{app}\data"
Name: "{autodesktop}\Canto";  Filename: "{app}\env\python\pythonw.exe"; Parameters: """{app}\launcher.py"""; WorkingDir: "{app}\data"; Tasks: desktopicon

[Run]
Filename: "{app}\env\python\pythonw.exe"; Parameters: """{app}\launcher.py"""; WorkingDir: "{app}\data"; Description: "Avvia Canto"; Flags: postinstall nowait skipifsilent

; Files created later by bootstrap.ps1 / the launcher are not tracked by Inno: remove them on uninstall.
; The "data" folder (your songs) is handled in [Code], because we ask before deleting it.
[UninstallDelete]
Type: filesandordirs; Name: "{app}\env"
Type: filesandordirs; Name: "{app}\app"
Type: filesandordirs; Name: "{app}\app.new"
Type: filesandordirs; Name: "{app}\app.bak"
Type: filesandordirs; Name: "{app}\installer"
Type: files;          Name: "{app}\state.json"

[Code]
// After the two small files are copied, run bootstrap.ps1 in a VISIBLE console, so the user sees the progress.
procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  PsExe, Params: String;
begin
  if CurStep = ssPostInstall then
  begin
    WizardForm.StatusLabel.Caption := 'Scarico e installo i componenti (10-40 minuti la prima volta)...';
    PsExe := ExpandConstant('{win}\Sysnative\WindowsPowerShell\v1.0\powershell.exe');
    if not FileExists(PsExe) then
      PsExe := 'powershell.exe';
    Params := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\installer\bootstrap.ps1') +
              '" -InstallDir "' + ExpandConstant('{app}') + '" -Repo "{#Repo}"';
    if WizardIsTaskSelected('reinstall') then
      Params := Params + ' -Reinstall';
    if (not Exec(PsExe, Params, '', SW_SHOW, ewWaitUntilTerminated, ResultCode)) or (ResultCode <> 0) then
      MsgBox('L''installazione dei componenti non e'' riuscita.' + #13#10 +
             'Controlla la connessione a internet e riavvia Canto-Setup.exe: riparte da dove si era fermato.' + #13#10 +
             'Dettagli: ' + ExpandConstant('{app}\data\install.log'), mbError, MB_OK);
  end;
end;

// On uninstall, keep the prepared songs unless the user says otherwise.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    if MsgBox('Vuoi cancellare anche i brani preparati e i report (cartella data)?' + #13#10 +
              'Scegli No per conservarli.', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      DelTree(ExpandConstant('{app}\data'), True, True, True);
end;
