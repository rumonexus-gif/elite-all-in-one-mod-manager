param([ValidateSet('Menu','Check','Install','Restore','Download','Reinstall','Uninstall')][string]$Mode='Menu',[string]$GamePath='', [string]$Store='', [switch]$Standalone)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false);$OutputEncoding=[Console]::OutputEncoding
. (Join-Path $PSScriptRoot 'Find-Elite.ps1')
$selection=Resolve-EliteInstall $GamePath $Store
$root=$selection.Path
$storeName=$selection.Store
Write-Host "Gefunden: $storeName / $root ($($selection.Source))"
$packageName='ED-Atmospheres-EDHM-2026.12.23.2-Windows-x64.zip'
$package=Join-Path $PSScriptRoot $packageName
$installer=Join-Path $PSScriptRoot 'ED Atmospheres EDHM Setup.exe'
$packageHash='C070E709E22EAF02FFB35D1DE227CA72A41913C3FCD29F30275C4205C3DE8227'
$downloadUrl='https://edatmospheres.com/api/download?version=2026.12.23.2'
$cfg=Get-EDUPConfig $storeName
$dll=Join-Path $root 'd3d11.dll'
$chain=Join-Path $root 'd3d11_edhm.dll'
$ini=Join-Path $root 'EDHM-ini\3rdPartyMods\Atmospheres.ini'
$backupRoot=Join-Path $PSScriptRoot 'Backups'
$originalHash='AAE476B251C8FFF051DC0BB83CCD4B20A398D875E44BA75EA2DBB1EB21007250'
$installerHash='B24EF54119006CFE199189066020BC16CAB7977E48F6426FA4EB40CD38B49B22'
$referenceDll=Join-Path $PSScriptRoot 'Backups\EDHM-23-Referenz\d3d11.dll'
$referenceHash='C229E1D93A751C58381A2AB424FB4F12D81772410BC33661EC8501806955DE3C'
function Hash([string]$p){
  if(!(Test-Path -LiteralPath $p -PathType Leaf)){return ''}
  $st=[IO.File]::OpenRead($p);$sha=[Security.Cryptography.SHA256]::Create()
  try{return [BitConverter]::ToString($sha.ComputeHash($st)).Replace('-','')}finally{$st.Dispose();$sha.Dispose()}
}
function CopyVerified([string]$source,[string]$target) {
  $expected=Hash $source
  if(!$expected){throw "Quelldatei fehlt: $source"}
  Copy-Item -LiteralPath $source -Destination $target -Force
  if((Hash $target) -ne $expected){throw "Kopierpruefung fehlgeschlagen: $target"}
}
function EnsureInstaller {
  if($Mode -ne 'Download' -and (Hash $installer) -eq $installerHash){Write-Host 'Gepruefte EXE im Helferordner vorhanden; kein erneuter Download noetig.' -ForegroundColor Green;return}
  if((Hash $package) -ne $packageHash){
    Write-Host 'Lade ED Atmospheres EDHM 2026.12.23.2 von der offiziellen Website herunter ...'
    $tmp=Join-Path $PSScriptRoot ($packageName+'.'+[guid]::NewGuid().ToString('N')+'.part')
    try {Invoke-WebRequest -UseBasicParsing -Uri $downloadUrl -OutFile $tmp} catch {throw 'Der Hersteller-Download ist derzeit fuer automatische HTTP-Anfragen gesperrt. Bitte offizielles ZIP im Helferordner speichern.'}
    if((Hash $tmp) -ne $packageHash){throw "Download hat eine unerwartete SHA256-Pruefsumme; Datei nicht verwendet: $tmp"}
    CopyVerified $tmp $package
    Remove-Item -LiteralPath $tmp
  }
  if((Hash $package) -ne $packageHash){throw 'ZIP-Pruefsumme falsch.'}
  if((Hash $installer) -ne $installerHash){
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($package)
    try{
      $entry=@($archive.Entries | Where-Object Name -eq 'ED Atmospheres EDHM Setup.exe')
      if($entry.Count -ne 1){throw 'Setup nicht eindeutig im ZIP gefunden.'}
      $temp=Join-Path $PSScriptRoot ('Setup-'+[guid]::NewGuid().ToString('N')+'.tmp')
      [IO.Compression.ZipFileExtensions]::ExtractToFile($entry[0],$temp,$false)
      if((Hash $temp) -ne $installerHash){throw 'Entpackte EXE stimmt nicht mit dem Original ueberein.'}
      CopyVerified $temp $installer
      Remove-Item -LiteralPath $temp
    }finally{$archive.Dispose()}
  }
  Write-Host "Download und Installer geprueft: $PSScriptRoot" -ForegroundColor Green
}
function TestSetup {
  if(!(Test-Path -LiteralPath (Join-Path $root 'EliteDangerous64.exe'))){throw 'Odyssey-Ordner nicht gefunden.'}
  if((Hash $installer) -ne $installerHash){throw 'Installer fehlt oder SHA256 stimmt nicht.'}
  if($Standalone){
    if((Hash $dll) -notin @($originalHash,$referenceHash)){throw 'Standalone: EDHM-Original-DLL fehlt.'}
  }else{
  if(!(Test-Path -LiteralPath $cfg)){throw 'ED-UP-Konfiguration fehlt.'}
  $cm=[regex]::Match((Get-Content -LiteralPath $cfg -Raw),'(?im)^[ \t]*real_dll[ \t]*=[ \t]*([^\r\n]*)\r?$')
  if(!$cm.Success -or (($cm.Groups[1].Value -split '[;#]',2)[0]).Trim().Trim('"') -ne 'd3d11_edhm.dll'){throw 'ED-UP laedt nicht die erwartete EDHM-Datei.'}
  $flat=Join-Path (Split-Path $cfg) 'edup-flat.ini'
  if(Test-Path -LiteralPath $flat){
    $m=[regex]::Match((Get-Content -LiteralPath $flat -Raw),'(?im)^[ \t]*real_dll[ \t]*=[ \t]*([^\r\n]*)\r?$')
    if($m.Success -and (($m.Groups[1].Value -split '[;#]',2)[0]).Trim().Trim('"') -notin @('','d3d11_edhm.dll')){throw 'Abweichende Flat-Chain-Einstellung.'}
  }
  if(!(Test-Path -LiteralPath $dll)){throw 'Aktive Grafik-DLL fehlt.'}
  $product=(Get-Item -LiteralPath $dll).VersionInfo.ProductName
  if($product -ne 'ED Unofficial Patch'){throw "Aktive DLL ist nicht ED-UP: $product"}
  if((Hash $chain) -notin @($originalHash,$referenceHash)){throw 'EDHM-DLL ist nicht das bekannte Original. Keine Aenderung.'}
  }
  if((Hash $referenceDll) -ne $referenceHash){throw 'Original EDHM 23.00 Referenz fehlt oder stimmt nicht.'}
  if((Hash (Join-Path $root 'd3dx.ini')) -ne '40BCB6BF2AE27E526AC6D5769E0502878305672147F7BF52C0AA4644A8923B1C'){throw 'EDHM-Konfiguration stimmt nicht mit Version 23.00 ueberein.'}
  if(Test-Path -LiteralPath $ini){throw 'Atmospheres.ini existiert schon; zuerst Installationszustand pruefen.'}
  Write-Host "OK: ED-UP $((Get-Item -LiteralPath $dll).VersionInfo.FileVersion), original EDHM 23.00 Referenz, passende Installer-Pruefsumme, korrekte DLL-Kette." -ForegroundColor Green
}
function RequireClosed {
  $running=@(Get-Process | Where-Object {$_.ProcessName -match '^(EliteDangerous64|EDLaunch|EDHM-UI-V3|ED Atmospheres.*|ed-up-launcher|edup-launcher)$'})
  if($running.Count){throw "Bitte zuerst Elite, EDHM UI, ED-UP-Launcher und Atmospheres Setup schliessen: $($running.ProcessName -join ', ')"}
}
function SaveBackup {
  $folder=Join-Path $backupRoot ((Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
  New-Item -ItemType Directory -Path $folder -Force | Out-Null
  CopyVerified $dll (Join-Path $folder 'd3d11.dll')
  if(Test-Path -LiteralPath $chain){CopyVerified $chain (Join-Path $folder 'd3d11_edhm.dll')}
  if(Test-Path -LiteralPath $cfg){CopyVerified $cfg (Join-Path $folder 'edup.ini')}
  foreach($n in @('d3dx.ini','d3dcompiler_47.dll','EDHM-ini','ShaderFixes','PlanetShaders')){
    $src=Join-Path $root $n
    if(Test-Path -LiteralPath $src){Copy-Item -LiteralPath $src -Destination (Join-Path $folder $n) -Recurse -Force}
  }
  Set-Content -LiteralPath (Join-Path $folder 'state.txt') -Value 'PREPARED' -Encoding UTF8
  Write-Host "Sicherung: $folder"
  return $folder
}
function StageLinks([string]$folder) {
  $uiData=Join-Path $env:USERPROFILE 'EDHM_UI'
  $uiConfig=Join-Path $uiData 'Settings.json'
  if(Test-Path -LiteralPath $uiConfig){$v=(Get-Content -LiteralPath $uiConfig -Raw|ConvertFrom-Json).UserDataFolder;if($v){$uiData=[Environment]::ExpandEnvironmentVariables($v)}}
  $known=@{'EDHM-ini'=(Join-Path $uiData 'ODYSS\EDHM\EDHM-Ini'); 'ShaderFixes'=(Join-Path $uiData 'ODYSS\EDHM\ShaderFixes')}
  foreach($n in @('EDHM-ini','ShaderFixes')){
    $p=Join-Path $root $n; $i=Get-Item -LiteralPath $p -Force
    if(($i.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0){continue}
    $target=[IO.Path]::GetFullPath([string]$i.Target).TrimEnd('\')
    if($i.LinkType -ne 'Junction' -or $target -ne $known[$n]){throw "Unbekannte Verknuepfung: $p -> $target"}
    if(@(Get-ChildItem -LiteralPath $target -Force -Recurse | Where-Object {($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0}).Count){throw "Verschachtelte Verknuepfung in $target"}
    $stash="$n.atmospheres-link-"+(Split-Path $folder -Leaf)
    $record=[pscustomobject]@{Name=$n;Target=$target;Stash=$stash}
    $record | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $folder "$n.link.json") -Encoding UTF8
    Rename-Item -LiteralPath $p -NewName $stash
    Copy-Item -LiteralPath $target -Destination $p -Recurse -Force
    if(((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw "Lokale Kopie ist noch verknuepft: $p"}
    Write-Host "Verknuepfung gesichert und lokale Kopie erstellt: $n"
  }
}
function RestoreLinks([string]$folder,[bool]$commit) {
  foreach($n in @('EDHM-ini','ShaderFixes')){
    $rec=Join-Path $folder "$n.link.json"
    if(!(Test-Path -LiteralPath $rec)){continue}
    $r=Get-Content -LiteralPath $rec -Raw | ConvertFrom-Json
    $p=Join-Path $root $n; $stash=Join-Path $root $r.Stash
    if(!(Test-Path -LiteralPath $stash)){continue}
    $link=Get-Item -LiteralPath $stash -Force
    if($link.LinkType -ne 'Junction' -or ([string]$link.Target).TrimEnd('\') -ne $r.Target){throw "Gesicherte Verknuepfung stimmt nicht: $stash"}
    if(Test-Path -LiteralPath $p){
      if(((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw "Unerwartete Verknuepfung: $p"}
      $result=Join-Path $folder ("$n.installer-result")
      if(!(Test-Path -LiteralPath $result)){
        Copy-Item -LiteralPath $p -Destination $result -Recurse -Force
      }
      if($commit){
        foreach($f in Get-ChildItem -LiteralPath $result -Recurse -File -Force){
          $rel=$f.FullName.Substring($result.Length+1)
          $dest=Join-Path $r.Target $rel
          if((Hash $dest) -ne (Hash $f.FullName)){
            $parent=Split-Path $dest
            New-Item -Path $parent -ItemType Directory -Force | Out-Null
            CopyVerified $f.FullName $dest
          }
        }
      }
      # This exact directory is our own temporary, verified physical copy, not the original junction.
      $resolved=(Resolve-Path -LiteralPath $p).Path
      if($resolved -ne (Join-Path $root $n) -or $n -notin @('EDHM-ini','ShaderFixes')){throw 'Falscher temporaerer Ordner'}
      Remove-Item -LiteralPath $resolved -Recurse -Force
    }
    Rename-Item -LiteralPath $stash -NewName $n
    Write-Host "Originalverknuepfung wiederhergestellt: $n"
  }
}
function RestoreCore([string]$folder) {
  RestoreLinks $folder $false
  if(Test-Path -LiteralPath (Join-Path $folder 'd3d11_edhm.dll')){CopyVerified (Join-Path $folder 'd3d11_edhm.dll') $chain}
  CopyVerified (Join-Path $folder 'd3d11.dll') $dll
  if(Test-Path -LiteralPath $ini){
    $saved=Join-Path $folder ('Atmospheres.ini.deactivated-'+[guid]::NewGuid().ToString('N'))
    Move-Item -LiteralPath $ini -Destination $saved
  }
  Set-Content -LiteralPath (Join-Path $folder 'state.txt') -Value 'RESTORED' -Encoding UTF8
  Write-Host 'Originale Grafik-DLLs wiederhergestellt. Atmospheres-Konfiguration deaktiviert.' -ForegroundColor Green
}
function Prepare-AtmosReinstall {
  RequireClosed
  $expected='EFF3132EBD70C2B860EFA7F07FE5131F3E6746C7D355EF6C42A3CDF38E943488'
  $active=if($Standalone){$dll}else{$chain}
  if((Hash $active) -ne $expected -or !(Test-Path -LiteralPath $ini)){throw 'Vorhandene Atmospheres-Version ist nicht eindeutig verifiziert.'}
  if((Hash $referenceDll) -ne $referenceHash){throw 'Originale EDHM-Referenz fuer Neuinstallation fehlt.'}
  $base=Join-Path $env:LOCALAPPDATA 'ED Atmospheres EDHM'
  $install=@(Get-ChildItem -LiteralPath $base -Directory | Where-Object {
    $game=Join-Path $_.FullName 'Program\helper\game.txt'
    (Test-Path -LiteralPath $game) -and ((Get-Content -LiteralPath $game -Raw).Trim() -eq $root) -and (Test-Path -LiteralPath (Join-Path $_.FullName 'installed.tsv'))
  })
  if($install.Count -ne 1){throw 'Atmospheres-Installationsdaten nicht eindeutig.'}
  $folder=SaveBackup
  $install=$install[0].FullName
  $archive=Join-Path $folder 'Atmospheres-Original'
  Copy-Item -LiteralPath $install -Destination $archive -Recurse -Force
  $gameArchive=Join-Path $folder 'Atmospheres-Game'
  New-Item -ItemType Directory -Path $gameArchive -Force|Out-Null
  $entries=Get-Content -LiteralPath (Join-Path $install 'installed.tsv')
  foreach($line in $entries){
    $p=$line -split '\t',2
    if($p.Count -ne 2 -or $p[1] -notlike 'game/*' -or $p[1] -eq 'game/d3d11.dll'){continue}
    $rel=$p[1].Substring(5).Replace('/','\')
    $source=[IO.Path]::GetFullPath((Join-Path $root $rel))
    $target=[IO.Path]::GetFullPath((Join-Path $gameArchive $rel))
    if(!$source.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or !$target.StartsWith($gameArchive+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ungueltiger Installationspfad.'}
    if(Test-Path -LiteralPath $source -PathType Leaf){New-Item -ItemType Directory -Path (Split-Path $target) -Force|Out-Null;CopyVerified $source $target}
  }
  Write-Host "Vollstaendige Atmospheres-Sicherung: $folder"
  try{
    StageLinks $folder
    if(!$Standalone){CopyVerified (Join-Path $folder 'd3d11_edhm.dll') $dll}
    Write-Host $(if($Mode -eq 'Uninstall'){'Deinstallation: Im Original-Setup Restore previous files klicken, bestaetigen und Setup schliessen.'}else{'Neuinstallation Schritt 1: Im Original-Setup Restore previous files klicken, bestaetigen und Setup schliessen.'})
    $proc=Start-Process -FilePath $installer -Verb RunAs -WorkingDirectory (Split-Path $installer) -WindowStyle Normal -PassThru -Wait
    if((Hash $dll) -ne $referenceHash -or (Test-Path -LiteralPath $ini)){throw 'Wiederherstellung durch Originalinstaller nicht bestaetigt.'}
    RestoreLinks $folder $false
    if(Test-Path -LiteralPath $ini){Move-Item -LiteralPath $ini -Destination (Join-Path $folder 'Atmospheres.ini.vor-Neuinstallation')}
    if(!$Standalone){CopyVerified $referenceDll $chain;CopyVerified (Join-Path $folder 'd3d11.dll') $dll}
    Set-Content -LiteralPath (Join-Path $folder 'state.txt') -Value 'READY_REINSTALL' -Encoding UTF8
    Write-Host $(if($Mode -eq 'Uninstall'){'Alte Atmospheres-Installation gesichert und entfernt.'}else{'Alte Atmospheres-Installation gesichert; Neuinstallation wird gestartet.'}) -ForegroundColor Green
  }catch{
    RestoreLinks $folder $false
    CopyVerified (Join-Path $folder 'd3d11.dll') $dll
    if(Test-Path -LiteralPath (Join-Path $folder 'd3d11_edhm.dll')){CopyVerified (Join-Path $folder 'd3d11_edhm.dll') $chain}
    foreach($f in Get-ChildItem -LiteralPath $gameArchive -Recurse -File){$rel=$f.FullName.Substring($gameArchive.Length+1);$dest=Join-Path $root $rel;New-Item -ItemType Directory -Path (Split-Path $dest) -Force|Out-Null;CopyVerified $f.FullName $dest}
    if(!(Test-Path -LiteralPath $install)){Copy-Item -LiteralPath $archive -Destination $install -Recurse -Force}
    Set-Content -LiteralPath (Join-Path $folder 'state.txt') -Value 'REINSTALL_PREP_FAILED' -Encoding UTF8
    throw
  }
}

try {
  if($Mode -eq 'Menu'){
    Write-Host "ED ATMOSPHERES / EDHM / ED-UP - Installationshelfer"
    Write-Host '1 = Nur pruefen   2 = Installieren   3 = Vorherige DLL-Kette wiederherstellen   4 = Download'
    switch(Read-Host 'Auswahl'){ '1' {$Mode='Check'} '2' {$Mode='Install'} '3' {$Mode='Restore'} '4' {$Mode='Download'} default {return} }
  }
  if($Mode -eq 'Download'){EnsureInstaller;return}
  if($Mode -eq 'Check'){TestSetup;return}
  if($Mode -eq 'Restore'){
    RequireClosed
    $folders=@(Get-ChildItem -LiteralPath $backupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Where-Object {Test-Path -LiteralPath (Join-Path $_.FullName 'state.txt')})
    if(!$folders.Count){throw 'Keine Sicherung gefunden.'}
    $folder=$folders[0].FullName
    Write-Host "Letzte Sicherung: $folder"
    if((Read-Host 'Originale Grafik-DLLs wiederherstellen? JA eingeben') -ne 'JA'){return}
    RestoreCore $folder
    Write-Host 'Fuer die vollstaendige Entfernung der Atmospheres-App den Originalinstaller verwenden; Sicherung nicht loeschen.'
    return
  }
  EnsureInstaller
  RequireClosed
  if($Mode -eq 'Uninstall'){Prepare-AtmosReinstall; Write-Host 'Atmospheres durch Originalsetup entfernt.';return}
  if($Mode -eq 'Reinstall'){Prepare-AtmosReinstall; $Mode='Install'}
  TestSetup
  Write-Host 'Testkombination: ED-UP bleibt aktiv und laedt danach die Atmospheres-EDHM-DLL. Im Spiel noch nicht getestet.'
  Write-Host 'Installation gewaehlt. Erstelle Sicherung ...' -ForegroundColor Cyan
  $folder=SaveBackup
  try {
    StageLinks $folder
    CopyVerified $referenceDll $dll
    New-Item -ItemType Directory -Path (Split-Path $ini) -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $folder 'state.txt') -Value 'SETUP_RUNNING' -Encoding UTF8
    Write-Host 'Originalinstaller wird geoeffnet. Install EDHM build klicken und Setup anschliessend schliessen.'
    $proc=Start-Process -FilePath $installer -Verb RunAs -WorkingDirectory (Split-Path $installer) -WindowStyle Normal -PassThru -Wait
    $newHash=Hash $dll
    if($newHash -ne 'EFF3132EBD70C2B860EFA7F07FE5131F3E6746C7D355EF6C42A3CDF38E943488' -or !(Test-Path -LiteralPath $ini)){throw 'Installation nicht vollstaendig nachgewiesen (Abbruch oder Fehler).'}
    CopyVerified $dll (Join-Path $folder 'd3d11_atmospheres_edhm.dll')
    if(!$Standalone){CopyVerified (Join-Path $folder 'd3d11_atmospheres_edhm.dll') $chain}
    RestoreLinks $folder $true
    if(!$Standalone){CopyVerified (Join-Path $folder 'd3d11.dll') $dll}
    $newState=if($Standalone){'STANDALONE_INSTALLED'}else{'CHAIN_INSTALLED'}
    Set-Content -LiteralPath (Join-Path $folder 'state.txt') -Value $newState -Encoding UTF8
    Write-Host 'Dateikette geprueft: ED-UP -> Atmospheres/EDHM. Bitte Elite neu starten und F2/HUD testen.' -ForegroundColor Green
    Write-Host "Bei Problemen: Alle beteiligten Apps schliessen, Helfer erneut starten und Option 3 waehlen."
  } catch {
    Write-Host "Installation fehlgeschlagen: $_" -ForegroundColor Yellow
    RestoreCore $folder
    throw
  }
} catch {
  Write-Host "STOP: $_" -ForegroundColor Red
  exit 1
}















