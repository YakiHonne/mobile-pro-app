; Per-user, unsigned installer. User data lives outside {app}, so it survives
; upgrade and uninstall.
#ifndef BundleDir
  #error Pass /DBundleDir=<absolute path to the Flutter Windows release bundle>
#endif
#ifndef RedistDir
  #error Pass /DRedistDir=<absolute path to the folder containing vc_redist.x64.exe>
#endif
#ifndef AppVersion
  #error Pass /DAppVersion=<version>
#endif

#define AppName "Yaki Pro"
#define AppExe "yaki_pro.exe"

[Setup]
; Identifies the installed app across upgrades. Never change it.
AppId={{C1776DF7-76EA-4359-84AD-F99F951206F9}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=YakiHonne
AppPublisherURL=https://yakihonne.com
DefaultDirName={localappdata}\Programs\{#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=YakiPro-{#AppVersion}-windows
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional icons:"; Flags: unchecked

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "{#RedistDir}\vc_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: VCRedistNeeded

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent

[Code]
const
  WebView2ClientKey =
    'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';
  WebView2Url = 'https://go.microsoft.com/fwlink/p/?LinkId=2124703';

function WebView2RuntimeMissing(): Boolean;
var
  Version: String;
begin
  Result := not (
    RegQueryStringValue(HKLM32, 'Software\' + WebView2ClientKey, 'pv', Version) or
    RegQueryStringValue(HKCU, 'Software\' + WebView2ClientKey, 'pv', Version)
  );
end;

function VCRedistNeeded(): Boolean;
var
  Installed, Major, Minor: Cardinal;
begin
  Result := True;
  if RegQueryDWordValue(HKLM, 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64', 'Installed', Installed) and
     RegQueryDWordValue(HKLM, 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64', 'Major', Major) and
     RegQueryDWordValue(HKLM, 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64', 'Minor', Minor) then
    Result := not ((Installed = 1) and (Major = 14) and (Minor >= 38));
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  Redist: String;
begin
  if CurStep <> ssPostInstall then Exit;
  Redist := ExpandConstant('{tmp}\vc_redist.x64.exe');
  if not FileExists(Redist) then Exit;

  WizardForm.StatusLabel.Caption := 'Installing Microsoft Visual C++ Runtime...';
  // 'runas' triggers UAC only for the redistributable while setup stays per-user.
  if ShellExec('runas', Redist, '/install /quiet /norestart', '', SW_SHOW,
               ewWaitUntilTerminated, ResultCode) then
  begin
    // 0 = ok, 3010 = reboot suggested, 1638 = newer version already present.
    if (ResultCode <> 0) and (ResultCode <> 3010) and (ResultCode <> 1638) then
      if not WizardSilent() then
        MsgBox('The Visual C++ runtime installer returned code ' + IntToStr(ResultCode) +
          '. Yaki Pro includes its own copy of the runtime and should still start. ' +
          'If it does not, install: https://aka.ms/vs/17/release/vc_redist.x64.exe',
          mbInformation, MB_OK);
  end else
    if not WizardSilent() then
      MsgBox('The Visual C++ runtime was not installed (administrator approval was ' +
        'declined or failed). Yaki Pro includes its own copy of the runtime and should ' +
        'still start. If it does not, install: https://aka.ms/vs/17/release/vc_redist.x64.exe',
        mbInformation, MB_OK);
end;

procedure InitializeWizard();
begin
  if WebView2RuntimeMissing() and not WizardSilent() then
    MsgBox(
      'The Microsoft Edge WebView2 Runtime was not detected. Yaki Pro uses it ' +
      'for embedded web content. Install it before or after setup:' + #13#10 +
      WebView2Url,
      mbInformation, MB_OK);
end;
