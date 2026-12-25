# Explicit uninstall only, with user confirmation and separate backups.
function Remove-SelectedMods([string[]]$names,[switch]$alreadyConfirmed){
  Require-Closed
  if(!$names.Count){throw 'Bitte mindestens einen Mod auswaehlen.'}
  if(Read-Profile){throw 'Bitte vor der Deinstallation zuerst alle vorhandenen Mods aktivieren. Dann greifen die Original-Deinstallationsroutinen auf die korrekte Dateikette zu.'}
  $st=Get-Status
  $removeHM=$names -contains 'EDHM'
  $removeUP=$names -contains 'EDUP'
  $removeAtmos=$names -contains 'Atmospheres'
  if($removeHM -and $st.Atmospheres -and !$removeAtmos){throw 'Atmospheres braucht EDHM. Bitte Atmospheres zur Deinstallation ebenfalls ausdruecklich auswaehlen.'}
  Write-Host ('Deinstallation: '+(@(if($removeAtmos){'Atmospheres'};if($removeHM){'EDHM + EDHM UI'};if($removeUP){'ED-UP + Launcher'}) -join ', ')) -ForegroundColor Cyan
  Write-Host 'HUD-Themes, persoenliche Einstellungen und Sicherungen bleiben erhalten. Die EDHM UI / ED-UP Launcher-App gilt fuer den ganzen Windows-Benutzer.'
  if(!$alreadyConfirmed -and !(Confirm-Manager ('Wirklich deinstallieren? '+(@(if($removeAtmos){'Atmospheres'};if($removeHM){'EDHM + EDHM UI'};if($removeUP){'ED-UP + Launcher'}) -join ', ')))){Write-Host 'Abgebrochen. Keine Aenderung.';return}
  Require-Closed
  $backup=Join-Path $profilePath ('Deinstallation-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
  New-Item -ItemType Directory -Path $backup -Force|Out-Null
  $files=@($dll,$chain,$ini,$cfg,(Join-Path (Split-Path $cfg) 'edup-flat.ini'),$vrFile,$vrOriginal)
  for($i=0;$i -lt $files.Count;$i++){if(Hash $files[$i]){Copy-ProfileFile $files[$i] (Join-Path $backup "$i.bak") (Hash $files[$i])}}
  $files|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $backup 'Dateien.json') -Encoding UTF8
  Write-Host "Sicherung: $backup"
  if($removeAtmos -and $st.Atmospheres){
    Ensure-AtmosReference
    & (Join-Path $PSScriptRoot 'Atmospheres-Helfer.ps1') -Mode Uninstall -GamePath $root -Store $storeName -Standalone:(!$st.EDUP)
    if((Get-LiveStatus).Atmospheres -or (Test-Path -LiteralPath $ini)){throw 'Atmospheres-Entfernung nicht bestaetigt.'}
  }
  $st=Get-LiveStatus
  if($removeUP -and $st.EDUP){
    $preserve=if(!$removeHM -and (Hash $chain) -in @($edhmHash,$edhmPatchedHash,$atmosHash)){Hash $chain}else{''}
    if($preserve){Copy-ProfileFile $chain (Join-Path $backup 'edhm-preserve.dll') $preserve}
    if((Hash $launcherPath) -ne $launcherHash){throw 'Originaler ED-UP-Launcher nicht verifiziert.'}
    $pr=Start-Process -FilePath $launcherPath -Verb RunAs -ArgumentList @('--uninstall','--dir',('"'+$root+'"')) -Wait -PassThru -WindowStyle Hidden
    if($pr.ExitCode -ne 0 -or (Hash $dll) -eq $edupHash -or (Hash $vrFile) -eq $vrHash){throw 'ED-UP-Deinstallation nicht bestaetigt.'}
    if($preserve){
      if((Hash $dll) -and (Hash $dll) -notin @($edhmHash,$edhmPatchedHash,$atmosHash)){throw 'ED-UP hat eine unbekannte DLL wiederhergestellt. EDHM-Sicherung bleibt erhalten.'}
      Copy-ProfileFile (Join-Path $backup 'edhm-preserve.dll') $dll $preserve
      if((Hash $chain) -eq $preserve){Remove-Item -LiteralPath $chain -Force}
    }
    $pr=Start-Process -FilePath $launcherPath -Verb RunAs -ArgumentList '--unregister' -Wait -PassThru -WindowStyle Hidden
    if($pr.ExitCode -ne 0){throw 'ED-UP-Launcher konnte nicht deregistriert werden.'}
    Write-Host 'ED-UP entfernt; andere Grafikkomponenten gesichert.'
  }
  $st=Get-LiveStatus
  if($removeHM){
    if($st.Atmospheres -or (Hash $dll) -eq $atmosHash -or (Hash $chain) -eq $atmosHash){throw 'Atmospheres muss zuerst erfolgreich entfernt werden.'}
    if($st.EDUP){Set-ProfileChain $cfg 'none';Set-ProfileChain (Join-Path (Split-Path $cfg) 'edup-flat.ini') 'none'}
    foreach($target in $dll,$chain){
      if((Hash $target) -in @($edhmHash,$edhmPatchedHash)){
        $name='EDHM-'+(Split-Path $target -Leaf)
        Copy-ProfileFile $target (Join-Path $backup $name) (Hash $target)
        Remove-Item -LiteralPath $target -Force
      }
    }
    # Keep settings, shared libraries and shader data. Remove only the EDHM loader
    # and UI; this prevents EDHM loading and preserves custom themes for reinstall.
    $msi=Get-ItemProperty -Path @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue|Where-Object {$_.DisplayName -eq 'EDHM-UI-V3' -and $_.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$'}|Select-Object -First 1
    if($msi){
      $pr=Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/x',$msi.PSChildName,'/passive','/norestart') -Verb RunAs -Wait -PassThru
      if($pr.ExitCode -notin @(0,3010,1605)){throw "EDHM-UI-Deinstallation fehlgeschlagen: $($pr.ExitCode)"}
    }
    if((Get-LiveStatus).EDHM -or (Test-Path -LiteralPath $uiPath)){throw 'EDHM-Deinstallation nicht vollstaendig bestaetigt.'}
    Write-Host 'EDHM-Lader und UI entfernt. HUD-Themes und modbezogene Daten bleiben fuer spaetere Neuinstallation erhalten.'
  }
  Write-Host 'Ausgewaehlte Deinstallation abgeschlossen.' -ForegroundColor Green
}

