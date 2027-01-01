import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/services/export/server_files.dart';

/// Windows, as a scheduled task that starts with the computer.
class WindowsFiles extends ServerFiles {
  WindowsFiles(super.settings) : super.base();

  static const _task = ServerFiles.service;
  static const _target = r'$target = "$env:ProgramFiles\OmniWireBroker"';

  // The flag file ends the loop in service.bat, should it outlive the task.
  static const _stop =
      '''
if (Test-Path "\$target\\logs") { Set-Content "\$target\\logs\\stop" stop }
Stop-ScheduledTask -TaskName $_task -ErrorAction SilentlyContinue
Get-Process mqtts-broker -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1''';

  static const _admin = r'''
$ErrorActionPreference = 'Stop'
$me = [Security.Principal.WindowsIdentity]::GetCurrent()
$admin = [Security.Principal.WindowsBuiltInRole]::Administrator
if (-not ([Security.Principal.WindowsPrincipal]$me).IsInRole($admin)) {
  throw 'Administrator rights are needed.'
}''';

  @override
  String get program => 'mqtts-broker.exe';

  @override
  String get installCommand =>
      'powershell -ExecutionPolicy Bypass -File install.ps1  (as Administrator)';

  @override
  String installScript(String folder) => "& '.\\$folder\\install.ps1'";

  @override
  String get statusScript =>
      '''
$_target
if (-not (Get-ScheduledTask -TaskName $_task -ErrorAction SilentlyContinue)) {
  'omniwire-state:missing'
  exit 0
}
if (Get-Process mqtts-broker -ErrorAction SilentlyContinue) { 'omniwire-state:running' } else { 'omniwire-state:stopped' }
Get-Content "\$target\\logs\\broker.log" -Tail 40 -ErrorAction SilentlyContinue''';

  @override
  String controlScript(DeployAction action) {
    // The wait lets it come up before its status is read.
    const start =
        'Start-ScheduledTask -TaskName $_task\nStart-Sleep -Seconds 3';
    return [
      _admin,
      _target,
      switch (action) {
        DeployAction.start => start,
        DeployAction.stop => _stop,
        DeployAction.restart => '$_stop\n$start',
        DeployAction.uninstall => r'& "$target\uninstall.ps1"',
        DeployAction.check ||
        DeployAction.deploy => throw ArgumentError(action),
      },
    ].join('\n');
  }

  @override
  Map<String, String> get files => {
    for (final MapEntry(:key, :value) in {
      'install.ps1': _install,
      'uninstall.ps1': _uninstall,
      'service.bat': _service,
      'README.txt': _readme,
    }.entries)
      key: value.replaceAll('\n', '\r\n'),
  };

  // A loop, because the task scheduler does not restart a program that ended.
  String get _service =>
      '''
@echo off
cd /d "%~dp0"
del logs\\stop 2>nul
:again
mqtts-broker.exe ${own ? quotedArguments('certs/server.crt', 'certs/server.key') : quotedArguments()} >> logs\\broker.log 2>&1
if exist logs\\stop exit /b
ping -n 6 127.0.0.1 >nul
if exist logs\\stop exit /b
goto again
''';

  // S-1-5-32-544 is Administrators, -18 the system, -19 Local Service: their
  // names differ between languages of Windows, these do not.
  String get _install => [
    '# Installs the OmniWire broker and starts it. Run again to update it.',
    _admin,
    r'Set-Location $PSScriptRoot',
    _target,
    if (own)
      for (final path in [settings.certificatePath, settings.keyPath])
        "if (-not (Test-Path -LiteralPath '$path')) "
            "{ throw 'Not found: $path' }",
    _stop,
    r'New-Item -ItemType Directory -Force $target, "$target\certs", "$target\logs" | Out-Null',
    '# Only administrators and the broker may read the logins and keys.',
    r"icacls $target /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-19:(OI)(CI)RX' | Out-Null",
    r"if ($LASTEXITCODE) { throw 'Could not protect the broker folder.' }",
    r'''icacls "$target\logs" /grant '*S-1-5-19:(OI)(CI)M' | Out-Null''',
    r"if ($LASTEXITCODE) { throw 'Could not let the broker write its log.' }",
    r'Copy-Item mqtts-broker.exe, users.json, service.bat, uninstall.ps1 $target -Force',
    if (made) r'Copy-Item certs\ca.crt, certs\server.crt, certs\server.key "$target\certs" -Force',
    if (own) ...[
      "Copy-Item -LiteralPath '${settings.certificatePath}' "
          '"\$target\\certs\\server.crt" -Force',
      "Copy-Item -LiteralPath '${settings.keyPath}' "
          '"\$target\\certs\\server.key" -Force',
    ],
    r'''
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument '/c service.bat' -WorkingDirectory $target
$trigger = New-ScheduledTaskTrigger -AtStartup
$account = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\LOCAL SERVICE' -LogonType ServiceAccount
$options = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable''',
    'Register-ScheduledTask -TaskName $_task -Action \$action '
        '-Trigger \$trigger -Principal \$account -Settings \$options '
        '-Force | Out-Null',
    'Start-ScheduledTask -TaskName $_task',
    r'''
Start-Sleep -Seconds 3
if (-not (Get-Process mqtts-broker -ErrorAction SilentlyContinue)) {
  Get-Content "$target\logs\broker.log" -Tail 20
  throw 'The broker did not start.'
}
Write-Host 'The broker is running and will start again after a reboot.'
''',
    "Write-Host 'Open TCP ports ${ports.join(', ')} in the firewall, for example:'",
    "Write-Host '  New-NetFirewallRule -DisplayName OmniWire -Direction Inbound "
        "-Protocol TCP -LocalPort ${ports.join(',')} -Action Allow'",
    '',
  ].join('\n');

  String get _uninstall => [
    '# Stops and removes the OmniWire broker.',
    _admin,
    _target,
    _stop,
    'Unregister-ScheduledTask -TaskName $_task -Confirm:\$false '
        '-ErrorAction SilentlyContinue',
    r'Remove-Item -Recurse -Force $target',
    "Write-Host 'Removed.'",
    '',
  ].join('\n');

  String get _readme => readmeText(
    system: 'Windows',
    install:
        'Install, on the server: unzip, open PowerShell as Administrator in the\n'
        'folder, and run:\n'
        '  powershell -ExecutionPolicy Bypass -File install.ps1',
    look:
        'Its log: C:\\Program Files\\OmniWireBroker\\logs\\broker.log\n'
        'It runs as the scheduled task $_task.',
    remove:
        'uninstall.ps1 in C:\\Program Files\\OmniWireBroker, as Administrator',
    renewal: 'The certificate was copied in: after renewing it, install again.',
  );
}
