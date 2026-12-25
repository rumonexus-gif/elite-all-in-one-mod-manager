param([ValidateSet('Menu','Check','Install','Prepare','Play','Updates','Reinstall','Enable','Disable','Uninstall','Apply')][string]$Mode='Menu',[string]$GamePath='', [string]$Store='', [string]$Components='EDHM,EDUP,Atmospheres',[switch]$Gui)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false);$OutputEncoding=[Console]::OutputEncoding
function Confirm-Manager([string]$question){
  if($Gui){
    [Console]::WriteLine("##CONFIRM##"+$question)
    return ([Console]::ReadLine() -eq 'JA')
  }
  return ((Read-Host ($question+' [JA/NEIN]')) -eq 'JA')
}
. (Join-Path $PSScriptRoot 'Find-Elite.ps1')
$selection=Resolve-EliteInstall $GamePath $Store
$root=$selection.Path
$storeName=$selection.Store
Write-Host "Gefunden: $storeName / $root ($($selection.Source))"
$pkg=Join-Path $PSScriptRoot 'Pakete'
$uiPath=Join-Path $env:LOCALAPPDATA 'EDHM-UI-V3\EDHM-UI-V3.exe'
$uiSettings=Join-Path $env:USERPROFILE 'EDHM_UI\Settings.json'
$launcherPath=Join-Path $env:LOCALAPPDATA 'EDUP\launcher\ed-up-launcher.exe'
$cfg=Get-EDUPConfig $storeName
$dll=Join-Path $root 'd3d11.dll'
$chain=Join-Path $root 'd3d11_edhm.dll'
$ini=Join-Path $root 'EDHM-ini\3rdPartyMods\Atmospheres.ini'
$edhmHash='C229E1D93A751C58381A2AB424FB4F12D81772410BC33661EC8501806955DE3C'
$edhmPatchedHash='AAE476B251C8FFF051DC0BB83CCD4B20A398D875E44BA75EA2DBB1EB21007250'
$edupHash='DE023936B7681391DC765F275DA1417816FC1C5DA821561450C92D49FFF28596'
$atmosHash='EFF3132EBD70C2B860EFA7F07FE5131F3E6746C7D355EF6C42A3CDF38E943488'
$launcherHash='C430859B050294844E78DBF27CB29BE75F62C37FE6840CC76312834B5761D49D'
$uiHash='FF9B1C3DB55B89CCC5BF256197924CA0D9497E9F55C0DDA17DEC102D0A83E6AD'
$edhmZipHash='FCEC29EEB414E8369DE86CD756A7D05DFDFE5EBCCBEE5E1B8921A3189973C866'
function Hash([string]$p){
  if(!(Test-Path -LiteralPath $p -PathType Leaf)){return ''}
  $st=[IO.File]::OpenRead($p);$sha=[Security.Cryptography.SHA256]::Create()
  try{return [BitConverter]::ToString($sha.ComputeHash($st)).Replace('-','')}finally{$st.Dispose();$sha.Dispose()}
}
function Get-Package([string]$name,[string]$url,[string]$hash){
  New-Item -ItemType Directory -Path $pkg -Force|Out-Null
  $dest=Join-Path $pkg $name
  if((Hash $dest) -ne $hash){
    Write-Host "Download: $name" -ForegroundColor Cyan
    $tmp=Join-Path $pkg ($name+'.'+[guid]::NewGuid().ToString('N')+'.part')
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp
    if((Hash $tmp) -ne $hash){throw "Pruefsumme ungueltig: $name"}
    Copy-Item -LiteralPath $tmp -Destination $dest -Force
    Remove-Item -LiteralPath $tmp
  }
  if((Hash $dest) -ne $hash){throw "Pruefung fehlgeschlagen: $name"}
  return $dest
}
function Ensure-Reference {
  $ref=Join-Path $PSScriptRoot 'Backups\EDHM-23-Referenz'
  New-Item -ItemType Directory -Path $ref -Force|Out-Null
  $zip=Join-Path $ref 'EDHM_Odyssey_v23.00.zip'
  if((Hash $zip) -ne $edhmZipHash){
    $download=Get-Package 'EDHM_Odyssey_v23.00.zip' 'https://raw.githubusercontent.com/psychicEgg/EDHM/main/Odyssey/EDHM_Odyssey_v23.00.zip' $edhmZipHash
    Copy-Item -LiteralPath $download -Destination $zip -Force
  }
  if((Hash $zip) -ne $edhmZipHash){throw 'EDHM-Archiv stimmt nicht.'}
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $refDll=Join-Path $ref 'd3d11.dll'
  if((Hash $refDll) -ne $edhmHash){
    $archive=[IO.Compression.ZipFile]::OpenRead($zip)
    try{[IO.Compression.ZipFileExtensions]::ExtractToFile($archive.GetEntry('d3d11.dll'),$refDll,$true)}finally{$archive.Dispose()}
  }
  if((Hash $refDll) -ne $edhmHash){throw 'EDHM-Referenz stimmt nicht.'}
  return $zip
}
function Read-ChainValue([string]$path){
  if(!(Test-Path -LiteralPath $path -PathType Leaf)){return ''}
  $m=[regex]::Matches((Get-Content -LiteralPath $path -Raw),'(?im)^[ \t]*real_dll[ \t]*=[ \t]*([^\r\n]*)\r?$')
  if($m.Count -gt 1){throw "Mehrdeutige real_dll-Einstellung: $path"}
  if(!$m.Count){return ''}
  return (($m[0].Groups[1].Value -split '[;#]',2)[0]).Trim().Trim('"')
}
function Repair-ChainSettings{
  $c=Get-EDUPConfig $storeName
  if(!(Test-Path -LiteralPath $c)){throw 'ED-UP-Konfiguration fehlt.'}
  if((Hash $chain) -notin @($edhmHash,$edhmPatchedHash,$atmosHash)){throw 'EDHM-Chain ist nicht eindeutig verifiziert.'}
  $flat=Join-Path (Split-Path $c) 'edup-flat.ini'
  foreach($file in @($c,$flat)){
    if(!(Test-Path -LiteralPath $file)){continue}
    $v=Read-ChainValue $file
    if($file -eq $c -and $v -eq 'd3d11_edhm.dll'){continue}
    if($file -eq $flat -and $v -in @('','d3d11_edhm.dll')){continue}
    if($v -notin @('','none','d3d11_edhm.dll')){
      Write-Host "Abweichende Einstellung in $(Split-Path $file -Leaf): $v" -ForegroundColor Yellow
      Write-Host 'Damit im Flachbildmodus EDHM und Atmospheres aktiv sind, muss diese Einstellung auf d3d11_edhm.dll zeigen. Eine andere Grafik-DLL kann dadurch deaktiviert werden.'
      if(!(Confirm-Manager 'Gesichert auf EDHM/Atmospheres umstellen?')){throw 'Andere Grafik-Konfiguration bleibt unveraendert.'}
    }
    $backup=$file+'.vor-AllInOne-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[guid]::NewGuid().ToString('N').Substring(0,6)
    Copy-Item -LiteralPath $file -Destination $backup
    $raw=Get-Content -LiteralPath $file -Raw
    $pattern='(?im)^[ \t]*real_dll[ \t]*=[^\r\n]*'
    if($raw -match $pattern){$raw=[regex]::Replace($raw,$pattern,'real_dll = d3d11_edhm.dll')}
    else{throw "Keine explizite Einstellung in $file gefunden; keine ungezielte Aenderung."}
    [IO.File]::WriteAllText($file,$raw,[Text.UTF8Encoding]::new($false))
    if((Read-ChainValue $file) -ne 'd3d11_edhm.dll'){Copy-Item -LiteralPath $backup -Destination $file -Force;throw 'Konfigurationspruefung fehlgeschlagen.'}
    Write-Host "ED-UP-Einstellung korrigiert und gesichert: $(Split-Path $file -Leaf)" -ForegroundColor Green
  }
}
function Ensure-AtmosReference{
  $ref=Join-Path $PSScriptRoot 'Backups\EDHM-23-Referenz'
  New-Item -ItemType Directory -Path $ref -Force|Out-Null
  $refDll=Join-Path $ref 'd3d11.dll'
  if((Hash $refDll) -eq $edhmHash){return}
  if((Hash $chain) -eq $edhmHash -or (Hash $dll) -eq $edhmHash){
    if((Hash $chain) -eq $edhmHash){Copy-Item -LiteralPath $chain -Destination $refDll -Force}else{Copy-Item -LiteralPath $dll -Destination $refDll -Force}
    if((Hash $refDll) -ne $edhmHash){throw 'Referenzkopie nicht verifiziert.'}
    Write-Host 'Originale EDHM-DLL bereits vorhanden; kein erneuter EDHM-Download.' -ForegroundColor Green
    return
  }
  $null=Ensure-Reference
}

function Get-LiveStatus{
  $cfg=Get-EDUPConfig $storeName
  $uiVer=if(Test-Path -LiteralPath $uiPath){(Get-Item -LiteralPath $uiPath).VersionInfo.ProductVersion}else{''}
  $linked=$false
  if(Test-Path -LiteralPath $cfg){$flat=Join-Path (Split-Path $cfg) 'edup-flat.ini';$linked=((Read-ChainValue $cfg) -eq 'd3d11_edhm.dll' -and (Read-ChainValue $flat) -in @('','d3d11_edhm.dll'))}
  $pathOK=$false
  if(Test-Path -LiteralPath $uiSettings){try{$o=Get-Content -LiteralPath $uiSettings -Raw|ConvertFrom-Json;$pathOK=@($o.GameInstances|ForEach-Object games|Where-Object {$_.path -eq $root}).Count -gt 0}catch{}}
  $edupOK=(Hash $dll) -eq $edupHash
  $chainHash=Hash $chain
  $edhmOK=(($chainHash -in @($edhmHash,$edhmPatchedHash,$atmosHash)) -or ((Hash $dll) -in @($edhmHash,$edhmPatchedHash,$atmosHash))) -and (Test-Path -LiteralPath (Join-Path $root 'EDHM-ini')) -and (Test-Path -LiteralPath (Join-Path $root 'd3dx.ini'))
  $atmosOK=($chainHash -eq $atmosHash -or (Hash $dll) -eq $atmosHash) -and (Test-Path -LiteralPath $ini)
  if(!$atmosOK -and (Hash (Join-Path $root 'd3dx.ini')) -ne '40BCB6BF2AE27E526AC6D5769E0502878305672147F7BF52C0AA4644A8923B1C'){$edhmOK=$false}
  [pscustomobject]@{EDHM_UI=$uiVer;UI_Path=$pathOK;EDUP=$edupOK;Launcher=((Hash $launcherPath) -eq $launcherHash -and (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ED-UP'));EDHM=$edhmOK;Atmospheres=$atmosOK;Chain=$linked}
}
function Show-Status([switch]$InspectOnly){
  $conflict=$false
  if($InspectOnly -and !(Get-StandaloneState) -and !(Test-ExternalStandalone)){
    $drift=@(Get-ProfileDllDrift)
    if($drift.Count){
      $p=Read-Profile -AllowDllDrift
      $s=Get-LiveStatus
      # Show installed and last selected values, not a claim that the loaders are active.
      $s.EDHM=[bool]$p.InstalledHM;$s.EDUP=[bool]$p.InstalledUP;$s.Atmospheres=[bool]$p.InstalledAtmos
      $s.Chain=$false
      $s|Add-Member NoteProperty Active_EDHM ([bool]$p.ActiveHM)
      $s|Add-Member NoteProperty Active_EDUP ([bool]$p.ActiveUP)
      $s|Add-Member NoteProperty Active_Atmospheres ([bool]$p.ActiveAtmos)
      $conflict=$true
    }else{$s=Get-ManagerStatus}
  }else{$s=Get-ManagerStatus}
  if($conflict){
    Write-Host 'Profile_Conflict True'
    foreach($r in $drift){Write-Host "Profilkonflikt: $($r.Kind): $($r.Path) | Ist: $($r.Actual) | Soll: $($r.Expected)" -ForegroundColor Yellow}
    Write-Host 'Letzte gespeicherte Auswahl angezeigt, nicht der aktive Grafikzustand. Auswahl anwenden bietet eine gesicherte Reparatur an.' -ForegroundColor Yellow
  }
  foreach($n in 'EDHM_UI','UI_Path','EDUP','Launcher','EDHM','Atmospheres','Chain','Active_EDHM','Active_EDUP','Active_Atmospheres'){
    $value=$s.$n
    if($value -is [bool]){if($value){Write-Host ("{0,-18} Vorhanden / OK" -f $n) -ForegroundColor Green}else{Write-Host ("{0,-18} Fehlt / pruefen" -f $n) -ForegroundColor Yellow}}
    elseif($value){Write-Host ("{0,-18} {1}" -f $n,$value)}else{Write-Host ("{0,-18} Fehlt" -f $n) -ForegroundColor Yellow}
  }
  Show-Companions
  return $s
}
function Is-Complete($s){return ($s.EDHM_UI -eq '3.0.76' -and $s.UI_Path -and $s.EDUP -and $s.Launcher -and $s.EDHM -and $s.Atmospheres -and $s.Chain)}
function Start-CompatibleGame {
  if(Get-StandaloneState){Start-StandaloneGame;return}
  if(Test-ExternalStandalone){throw 'Externe Standalone-Ausgabe erkannt. Bitte ueber den originalen ED Atmospheres Launcher starten.'}
  $st=Get-Status
  $profile=Read-Profile
  if(!$st.Active_Atmospheres){
    if(!$profile -and $st.Active_EDUP -and $st.Launcher){Start-Process -FilePath $launcherPath -WindowStyle Normal;Write-Host 'ED-UP Launcher geoeffnet.';return}
    if($storeName -eq 'Steam'){Start-Process 'steam://rungameid/359320';Write-Host 'Elite ueber Steam gestartet.';return}
    $fl=Join-Path (Split-Path (Split-Path $root)) 'EDLaunch.exe'
    if(Test-Path -LiteralPath $fl){Start-Process -FilePath $fl -WindowStyle Normal;return}
    throw 'Bitte Elite ueber den gewohnten Store-Launcher starten.'
  }
  if((Hash $dll) -ne $atmosHash -and (!$st.Active_EDUP -or !$st.Chain)){throw 'Atmospheres-DLL-Kette nicht korrekt; bitte reparieren.'}
  $base=Join-Path $env:LOCALAPPDATA 'ED Atmospheres EDHM'
  $matches=@(Get-ChildItem -LiteralPath $base -Directory | Where-Object {Test-Path -LiteralPath (Join-Path $_.FullName 'installed.tsv')} | Where-Object {
    $game=Join-Path $_.FullName 'Program\helper\game.txt'
    (Test-Path -LiteralPath $game) -and ((Get-Content -LiteralPath $game -Raw).Trim() -eq $root)
  })
  if($matches.Count -ne 1){throw 'Atmospheres-Installationsdaten nicht eindeutig.'}
  $a=$matches[0].FullName; $program=Join-Path $a 'Program'
  $entries=Get-Content -LiteralPath (Join-Path $a 'installed.tsv')
  $checked=0
  foreach($line in $entries){
    $parts=$line -split '\t',2
    if($parts.Count -ne 2){continue}
    if($parts[1] -eq 'game/d3d11.dll'){
      if((Hash $chain) -ne $parts[0] -and (Hash $dll) -ne $parts[0]){throw 'Atmospheres-Grafik-DLL stimmt nicht mit Originalinstallation.'}
      continue
    }
    if($parts[1] -notmatch '^app/(helper/|runtime/)'){continue}
    $relative=$parts[1].Substring(4).Replace('/','\')
    $file=[IO.Path]::GetFullPath((Join-Path $program $relative))
    if(!$file.StartsWith($program+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ungueltiger Programmpfad.'}
    if((Hash $file) -ne $parts[0]){throw "Atmospheres-Datei wurde veraendert: $relative"}
    $checked++
  }
  if($checked -lt 10){throw 'Zu wenige Dateien geprueft.'}
  Write-Host "Kompatible DLL-Kette und $checked originale Klima-Helfer-Dateien verifiziert." -ForegroundColor Green
  $python=Join-Path $program 'runtime\pythonw.exe'; $launch=Join-Path $program 'helper\atmospheres_launcher.py'
  Start-Process -FilePath $python -ArgumentList @('-B',('"' + $launch + '"')) -WorkingDirectory (Split-Path $launch) -WindowStyle Normal
  Write-Host 'Klima-Helfer und offizieller Elite-Spielstart gestartet.'
}
function Require-Closed{
  $running=@(Get-Process|Where-Object ProcessName -match '^(EliteDangerous64|EDLaunch|EDHM-UI-V3|EDAtmospheres|ED Atmospheres.*|ed-up-launcher)$')
  if($running.Count){throw "Bitte beteiligte Programme schliessen: $($running.ProcessName -join ', ')"}
}
function Install-Base([string]$zip){
  if((Hash $zip) -ne $edhmZipHash){throw 'EDHM-Archiv stimmt nicht.'}
  $activeHash=Hash $dll
  if($activeHash -and $activeHash -notin @($edupHash,$edhmHash,$edhmPatchedHash)){throw 'Unbekannte aktive Direct3D-DLL; keine Datei wird ueberschrieben.'}
  $isEDUP=$activeHash -eq $edupHash
  $destDll=if($isEDUP){$chain}else{$dll}
  $oldHash=Hash $destDll
  if($oldHash -eq $atmosHash){throw 'Atmospheres ist bereits vorhanden; die kombinierte DLL wird nicht ueberschrieben.'}
  if($oldHash -and $oldHash -notin @($edhmHash,$edhmPatchedHash)){
    $old=(Get-Item -LiteralPath $destDll).VersionInfo
    $knownEDHM=(Hash (Join-Path $root 'd3dx.ini')) -eq '40BCB6BF2AE27E526AC6D5769E0502878305672147F7BF52C0AA4644A8923B1C' -and $old.ProductName -match '3Dmigoto'
    Write-Host "Abweichende EDHM-DLL: $($old.ProductName) $($old.FileVersion) / $oldHash" -ForegroundColor Yellow
    if(!$knownEDHM){
      Write-Host 'Diese DLL koennte zu einem anderen Grafikmod gehoeren. Sie wird nur nach ausdruecklicher Freigabe durch die originale EDHM-DLL ersetzt und vorher gesichert.'
      if(!(Confirm-Manager 'Originale EDHM-DLL einsetzen und vorherige Datei sichern?')){throw 'Vorhandene DLL bleibt unveraendert.'}
    }
  }
  $backup=Join-Path $PSScriptRoot ('Backups\EDHM-Basis-Reparatur-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
  New-Item -ItemType Directory -Path $backup -Force|Out-Null
  $changed=New-Object 'System.Collections.Generic.List[object]'
  # Validate linked EDHM directories before accessing files outside the game folder.
  $uiData=Join-Path $env:USERPROFILE 'EDHM_UI'
  $uiConfig=Join-Path $uiData 'Settings.json'
  if(Test-Path -LiteralPath $uiConfig){try{$u=(Get-Content -LiteralPath $uiConfig -Raw|ConvertFrom-Json).UserDataFolder;if($u){$uiData=[Environment]::ExpandEnvironmentVariables($u)}}catch{}}
  $knownLinks=@{'EDHM-ini'=(Join-Path $uiData 'ODYSS\EDHM\EDHM-Ini');'ShaderFixes'=(Join-Path $uiData 'ODYSS\EDHM\ShaderFixes')}
  foreach($n in $knownLinks.Keys){
    $path=Join-Path $root $n
    if(Test-Path -LiteralPath $path){$item=Get-Item -LiteralPath $path -Force;if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){
      if($item.LinkType -ne 'Junction' -or ([string]$item.Target).TrimEnd('\') -ne $knownLinks[$n].TrimEnd('\')){throw "Unbekannte Verknuepfung: $path"}
    }}
  }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $archive=[IO.Compression.ZipFile]::OpenRead($zip)
  try {
    foreach($e in $archive.Entries){
      $target=[IO.Path]::GetFullPath((Join-Path $root $e.FullName))
      if(!$target.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ungueltiger Archivpfad.'}
      if($e.FullName -eq 'd3d11.dll'){$target=$destDll}
      if(!$e.Name){New-Item -ItemType Directory -Path $target -Force|Out-Null;continue}
      $sha=[Security.Cryptography.SHA256]::Create();$stream=$e.Open()
      try{$expected=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose();$sha.Dispose()}
      if(Test-Path -LiteralPath $target){
        if((Hash $target) -eq $expected){continue}
        # Only the EDHM core DLL and its stock d3dx.ini require exact compatibility.
        # Existing HUD presets, shaders and other data are preserved.
        if($e.FullName -notin @('d3d11.dll','d3dx.ini')){continue}
        if($e.FullName -eq 'd3d11.dll' -and (Hash $target) -eq $edhmPatchedHash){continue}
        $saved=Join-Path $backup (Split-Path $target -Leaf)
        Copy-Item -LiteralPath $target -Destination $saved
        if((Hash $saved) -ne (Hash $target)){throw "Sicherung fehlgeschlagen: $target"}
        $changed.Add([pscustomobject]@{Target=$target;Backup=$saved})
        Write-Host "Vorhandene Datei gesichert: $(Split-Path $target -Leaf)"
      }else{$changed.Add([pscustomobject]@{Target=$target;Backup=''})}
      New-Item -ItemType Directory -Path (Split-Path $target) -Force|Out-Null
      $tmp=Join-Path $backup ([guid]::NewGuid().ToString('N')+'.tmp')
      [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$tmp,$false)
      if((Hash $tmp) -ne $expected){throw 'Archivdatei stimmt nicht.'}
      Copy-Item -LiteralPath $tmp -Destination $target -Force
      if((Hash $target) -ne $expected){throw "Kopierpruefung fehlgeschlagen: $target"}
      Remove-Item -LiteralPath $tmp
    }
    if((Hash $destDll) -notin @($edhmHash,$edhmPatchedHash)){throw 'EDHM-DLL nicht bestaetigt.'}
    if((Hash (Join-Path $root 'd3dx.ini')) -ne '40BCB6BF2AE27E526AC6D5769E0502878305672147F7BF52C0AA4644A8923B1C'){throw 'EDHM-Konfiguration nicht bestaetigt.'}
    if($isEDUP -and (Hash $dll) -ne $edupHash){throw 'ED-UP-DLL veraendert!'}
    Write-Host "EDHM 23.00 geprueft/repariert: $(Split-Path $destDll -Leaf). ED-UP bleibt unveraendert." -ForegroundColor Green
  }catch{
    for($i=$changed.Count-1;$i -ge 0;$i--){
      $r=$changed[$i]
      if($r.Backup){Copy-Item -LiteralPath $r.Backup -Destination $r.Target -Force}
      elseif(Test-Path -LiteralPath $r.Target -PathType Leaf){Remove-Item -LiteralPath $r.Target -Force}
    }
    throw
  }finally{$archive.Dispose()}
}
function Set-UIPath{
  if(!(Test-Path -LiteralPath $uiSettings)){
    $template=Join-Path $PSScriptRoot 'EDHM-UI-Startprofil.json'
    if(!(Test-Path -LiteralPath $template)){throw 'EDHM UI einmal starten und schliessen, damit die Einstellungen erzeugt werden.'}
    New-Item -ItemType Directory -Path (Split-Path $uiSettings) -Force|Out-Null
    Copy-Item -LiteralPath $template -Destination $uiSettings
  }
  $s=Get-Content -LiteralPath $uiSettings -Raw|ConvertFrom-Json
  if(@($s.GameInstances|ForEach-Object games|Where-Object path -eq $root).Count){return}
  $g=@($s.GameInstances|Where-Object instance -eq $storeName|ForEach-Object games|Where-Object name -eq 'Odyssey (Live)')
  if($g.Count -ne 1 -or $g[0].path){throw 'EDHM UI hat einen anderen Spielpfad; nicht automatisch aendern.'}
  if(!$s.UserDataFolder){$s.UserDataFolder=Join-Path $env:USERPROFILE 'EDHM_UI'}
  $g[0].path=$root;$s.ActiveInstance=($storeName+' (Odyssey (Live))');$s.FirstRun=$false
  Copy-Item -LiteralPath $uiSettings -Destination ($uiSettings+'.vor-AllInOne-'+(Get-Date -Format yyyyMMdd-HHmmss))
  $s|ConvertTo-Json -Depth 20|Set-Content -LiteralPath $uiSettings -Encoding UTF8
}
function Register-Launcher([string]$setup){
  if((Hash $launcherPath) -eq $launcherHash -and (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ED-UP')){return}
  Write-Host 'Registriere den offiziellen ED-UP-Launcher.'
  $r=Start-Process -FilePath $setup -Verb RunAs -PassThru -WindowStyle Normal
  for($i=0;$i -lt 30;$i++){if((Hash $launcherPath) -eq $launcherHash -and (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ED-UP')){break};Start-Sleep -Seconds 1}
  if((Hash $launcherPath) -ne $launcherHash -or !(Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ED-UP')){throw 'Launcher-Registrierung nicht bestaetigt.'}
  foreach($a in Get-Process -Name 'ed-up-launcher' -ErrorAction SilentlyContinue){if($a.Path -eq $launcherPath){[void]$a.CloseMainWindow()}}
  Start-Sleep -Seconds 1
}
function Is-SelectedComplete($s){
  if($wantEDHM -and ($s.EDHM_UI -ne '3.0.76' -or !$s.UI_Path -or !$s.EDHM)){return $false}
  if($wantEDUP -and (!$s.EDUP -or !$s.Launcher)){return $false}
  if($wantAtmos -and !$s.Atmospheres){return $false}
  if($s.EDUP -and $s.EDHM -and ($wantEDHM -or $wantEDUP -or $wantAtmos) -and !$s.Chain){return $false}
  return $true
}
function Check-Updates {
  $headers=@{'User-Agent'='Elite All-in-One'}
  Write-Host 'Pruefe die offiziellen Release-Quellen ...'
  foreach($repo in 'BlueMystical/EDHM_UI','characterecho-sean/ed-unofficial-patch'){
    try{$r=Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -TimeoutSec 20
      $tested=if($repo -match 'EDHM_UI'){'v3.0.76'}else{'v0.25.2'}
      Write-Host "$repo : Aktuell $($r.tag_name) | Kompatibilitaetsprofil $tested"
      if($r.tag_name -ne $tested){Write-Host 'Neue Version verfuegbar; Kombination muss vor dem Update geprueft werden.' -ForegroundColor Yellow}
    }catch{Write-Host "$repo : Quelle derzeit nicht erreichbar." -ForegroundColor Yellow}
  }
  try{
    $r=Invoke-RestMethod -Uri 'https://api.github.com/repos/psychicEgg/EDHM/contents/Odyssey' -Headers $headers -TimeoutSec 20
    $v=@($r|Where-Object name -match '^EDHM_Odyssey_v.*\.zip$'|Select-Object -ExpandProperty name)
    Write-Host "EDHM Originalpaket: $($v -join ', ')"
  }catch{Write-Host 'EDHM-Quelle derzeit nicht erreichbar.' -ForegroundColor Yellow}
  try{
    $r=Invoke-WebRequest -UseBasicParsing -Uri 'https://edatmospheres.com/' -TimeoutSec 20
    $versions=@([regex]::Matches($r.Content,'202\d\.\d{2}\.\d{2}\.\d+')|ForEach-Object Value|Sort-Object -Unique)
    Write-Host "Atmospheres Website: $($versions -join ', '); Profile: Standalone 2026.12.23.1 / EDHM 2026.12.23.2."
  }catch{Write-Host 'Atmospheres-Website derzeit nicht automatisch abrufbar.' -ForegroundColor Yellow}
  Write-Host 'Installieren/Aktualisieren nutzt nur die geprueften Versionen; neuere Releases werden nicht blind eingespielt.'
}
function Invoke-EDUPInstall([string]$setup,[switch]$Repair){
  $oldHash=Hash $dll
  if($oldHash -eq $edupHash -and !$Repair){return}
  if($oldHash -and $oldHash -notin @($edupHash,$edhmHash,$edhmPatchedHash,$atmosHash)){
    if((Get-Item -LiteralPath $dll).VersionInfo.ProductName -ne 'ED Unofficial Patch'){throw 'Unbekannte aktive Direct3D-DLL; ED-UP wird nicht blind installiert.'}
  }
  $release=Invoke-RestMethod -Uri 'https://api.github.com/repos/characterecho-sean/ed-unofficial-patch/releases/latest' -Headers @{'User-Agent'='Elite All-in-One'} -TimeoutSec 20
  if($release.tag_name -ne 'v0.25.2'){throw 'ED-UP hat eine neuere, noch nicht gepruefte Version. Vorhandene Dateien bleiben erhalten.'}
  $backup=Join-Path $PSScriptRoot ('Backups\ED-UP-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
  New-Item -ItemType Directory -Path $backup -Force|Out-Null
  foreach($f in $dll,$chain,(Get-EDUPConfig $storeName)){if(Test-Path -LiteralPath $f -PathType Leaf){Copy-Item -LiteralPath $f -Destination (Join-Path $backup (Split-Path $f -Leaf)) -Force}}
  $previousAtmos=if((Hash $chain) -eq $atmosHash){$chain}elseif((Hash $dll) -eq $atmosHash){$dll}else{$null}
  if($previousAtmos){Copy-Item -LiteralPath $previousAtmos -Destination (Join-Path $backup 'Atmospheres-Chain.dll') -Force}
  Write-Host 'Installiere oder repariere ED-UP mit dem offiziellen Launcher.'
  $args=@('--update','--install','--dir',('"' + $root + '"'),'--scope','both')
  if($Repair -and $oldHash -eq $edupHash){$args=@('--update','--repair','--dir',('"' + $root + '"'))}
  $proc=Start-Process -FilePath $setup -ArgumentList $args -Verb RunAs -Wait -PassThru -WindowStyle Hidden
  if($proc.ExitCode -ne 0 -or (Hash $dll) -ne $edupHash){throw "ED-UP-Installation nicht bestaetigt: $($proc.ExitCode). Vorherige Dateien: $backup"}
  if($previousAtmos -and (Hash $chain) -ne $atmosHash){
    Copy-Item -LiteralPath (Join-Path $backup 'Atmospheres-Chain.dll') -Destination $chain -Force
    if((Hash $chain) -ne $atmosHash){throw 'Atmospheres-DLL konnte nicht wieder eingebunden werden.'}
  }
}
function Install-SelectedGraphics([string]$Mode,[string[]]$selected){
  $wantAtmos=$selected -contains 'Atmospheres'
  $wantEDHM=($selected -contains 'EDHM') -or $wantAtmos
  $wantEDUP=$selected -contains 'EDUP'
  $status=Get-Status
  if(!$wantEDHM -and !$wantEDUP -and !$wantAtmos){throw 'Bitte mindestens einen Mod auswaehlen.'}
  if($wantAtmos -and !($selected -contains 'EDHM')){Write-Host 'Atmospheres benoetigt EDHM 23.00; EDHM wird automatisch beruecksichtigt.'}
  $force=$Mode -eq 'Reinstall'
  if($Mode -eq 'Install' -and (Is-SelectedComplete $status)){Write-Host 'Auswahl bereits korrekt eingerichtet. Keine Aenderungen erforderlich.' -ForegroundColor Green;return}
  if($Mode -in @('Install','Reinstall')){Require-Closed}
  $setupUI=$null; $setupUP=$null; $edhmZip=$null
  $needUI=$wantEDHM -and (!$status.EDHM_UI -or $status.EDHM_UI -ne '3.0.76' -or $force)
  $needUP=$wantEDUP -and (!$status.EDUP -or !$status.Launcher -or $force)
  if($wantEDHM -and ($Mode -eq 'Prepare' -or $needUI)){
    $setupUI=Get-Package 'edhm-ui-v3-windows-x64.exe' 'https://github.com/BlueMystical/EDHM_UI/releases/download/v3.0.76/edhm-ui-v3-windows-x64.exe' $uiHash
  }elseif($wantEDHM){Write-Host 'EDHM UI vorhanden; kein Download.'}
  if($wantEDUP -and ($Mode -eq 'Prepare' -or $needUP)){
    if($Mode -ne 'Prepare' -and (Hash $launcherPath) -eq $launcherHash){$setupUP=$launcherPath;Write-Host 'Vorhandener ED-UP-Launcher wird verwendet.'}
    else{$setupUP=Get-Package 'ed-up-launcher.exe' 'https://github.com/characterecho-sean/ed-unofficial-patch/releases/download/v0.25.2/ed-up-launcher.exe' $launcherHash}
  }elseif($wantEDUP){Write-Host 'ED-UP und Launcher vorhanden; kein Download.'}
  if($wantEDHM -and ($Mode -eq 'Prepare' -or !$status.EDHM -or $force)){$edhmZip=Ensure-Reference}
  if($Mode -eq 'Prepare'){
    if($wantAtmos){& (Join-Path $PSScriptRoot 'Atmospheres-Helfer.ps1') -Mode Download -GamePath $root -Store $storeName}
    Write-Host 'Die ausgewaehlten Pakete sind geprueft.';return
  }
  if($needUI){
    if($status.EDHM_UI -and [version]$status.EDHM_UI -gt [version]'3.0.76'){throw 'Neuere EDHM-UI-Version ist vorhanden; kein Downgrade.'}
    Write-Host 'Installiere oder aktualisiere EDHM UI V3.0.76 mit der normalen Windows-Administratorfreigabe.'
    if($force -and $status.EDHM_UI -eq '3.0.76'){
      $msi=Get-ItemProperty -Path @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue|Where-Object {$_.DisplayName -eq 'EDHM-UI-V3' -and $_.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$'}|Select-Object -First 1
      if($msi){$proc=Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/fa',$msi.PSChildName,'/qn','/norestart') -Verb RunAs -WindowStyle Hidden -Wait -PassThru}
      else{$proc=Start-Process -FilePath $setupUI -ArgumentList @('/exenoui','/qn','/norestart') -Verb RunAs -WindowStyle Hidden -Wait -PassThru}
    }else{$proc=Start-Process -FilePath $setupUI -ArgumentList @('/exenoui','/qn','/norestart') -Verb RunAs -WindowStyle Hidden -Wait -PassThru}
    if($proc.ExitCode -notin @(0,3010) -or !(Test-Path -LiteralPath $uiPath) -or (Get-Item -LiteralPath $uiPath).VersionInfo.ProductVersion -ne '3.0.76'){throw "UI-Installation nicht bestaetigt: $($proc.ExitCode)"}
  }
  Require-Closed
  # An installed older ED-UP must be updated before trying to repair its chained EDHM.
  if($wantEDUP -and (Hash $dll) -and (Hash $dll) -ne $edupHash -and (Get-Item -LiteralPath $dll).VersionInfo.ProductName -eq 'ED Unofficial Patch'){
    Invoke-EDUPInstall $setupUP -Repair:$force
  }
  $status=Get-Status
  if($wantEDHM){
    if(!$status.EDHM -or ($force -and !$status.Atmospheres)){
      if(!$edhmZip){$edhmZip=Ensure-Reference}
      Install-Base $edhmZip
    }elseif($force -and $status.Atmospheres){Write-Host 'Kombinierte Atmospheres/EDHM-DLL wird erhalten; Originalreferenz und EDHM-UI wurden geprueft.'}
    Set-UIPath
  }
  if($wantEDUP){
    if((Hash $dll) -ne $edupHash -or $force){Invoke-EDUPInstall $setupUP -Repair:$force}
    if(!(Get-Status).Launcher){Register-Launcher $setupUP}
  }
  Require-Closed
  $status=Get-Status
  if($status.EDUP -and $status.EDHM -and ($wantEDHM -or $wantAtmos -or $wantEDUP)){Repair-ChainSettings}
  $status=Get-Status
  if($wantAtmos -and (!$status.Atmospheres -or $force)){
    if((Test-Path -LiteralPath $ini) -and !$status.Atmospheres){throw 'Atmospheres ist teilweise vorhanden. Keine automatische Deinstallation; die Sicherung kann gezielt repariert werden.'}
    Ensure-AtmosReference
    $atmosMode=if($force -and $status.Atmospheres){'Reinstall'}else{'Install'}
    & (Join-Path $PSScriptRoot 'Atmospheres-Helfer.ps1') -Mode $atmosMode -GamePath $root -Store $storeName -Standalone:(!$status.EDUP)
  }
  $null=Show-Status
  $status=Get-Status
  if(!(Is-SelectedComplete $status)){throw 'Nicht alle ausgewaehlten Komponenten sind bestaetigt.'}
  Write-Host 'Auswahl installiert und geprueft. Abgewaehlte Mods wurden nicht deinstalliert.' -ForegroundColor Green
}
. (Join-Path $PSScriptRoot 'Mod-Activation.ps1')
. (Join-Path $PSScriptRoot 'Mod-Uninstall.ps1')
. (Join-Path $PSScriptRoot 'Companion-Tools.ps1')
. (Join-Path $PSScriptRoot 'Mod-Apply.ps1')
. (Join-Path $PSScriptRoot 'Mod-Standalone.ps1')
try{
  if(!(Test-Path -LiteralPath (Join-Path $root 'EliteDangerous64.exe'))){throw 'Odyssey-Spielordner nicht gefunden.'}
  $selected=@($Components -split ','|ForEach-Object {$_.Trim()}|Where-Object {$_ -and $_ -ne 'NONE'})
  if(@($selected|Where-Object {$_ -notin @('EDHM','EDUP','Atmospheres','EDCoPilot','SrvSurvey','EDDiscovery')}).Count){throw 'Ungueltige Mod-Auswahl.'}
  $extras=@($selected|Where-Object {$_ -in @('EDCoPilot','SrvSurvey','EDDiscovery')})
  $selected=@($selected|Where-Object {$_ -in @('EDHM','EDUP','Atmospheres')})
  $wantAtmos=$selected -contains 'Atmospheres'
  $wantEDHM=($selected -contains 'EDHM') -or $wantAtmos
  $wantEDUP=$selected -contains 'EDUP'
  if($Mode -eq 'Apply'){
    if(!(Get-StandaloneState) -and !(Test-ExternalStandalone) -and @(Get-ProfileDllDrift).Count){
      if(!(Repair-ProfileDllDrift)){return}
      $null=Show-Status
      Write-Host 'Bitte Auswahl kontrollieren und erneut anwenden.'
      return
    }
    $null=Show-Status
    Check-Updates
    Invoke-CompanionAction 'Updates' @($companionCatalog.Keys)
    Invoke-ManagerProfile $selected $extras
    return
  }
  if($Mode -eq 'Uninstall'){Invoke-ManagerUninstall $selected $extras;return}
  if($Mode -eq 'Menu'){throw 'Bitte das grafische Programm START.exe verwenden.'}
  if($Mode -eq 'Updates'){Check-Updates;Invoke-CompanionAction 'Updates' @($companionCatalog.Keys);return}
  if($Mode -eq 'Play'){Start-CompatibleGame;Start-Companions;return}
  if($Mode -eq 'Check'){$null=Show-Status -InspectOnly;return}
  if($Mode -eq 'Reinstall' -and 'Atmospheres' -in $selected -and 'EDHM' -notin $selected){
    $standaloneActive=Get-StandaloneState
    if(!$standaloneActive){throw 'Bitte Standalone zuerst ueber Auswahl anwenden aktivieren; danach kann die aktive Ausgabe gezielt repariert werden.'}
    if('EDUP' -in $selected){throw 'Standalone und ED-UP bitte einzeln neu installieren, damit die Profile erhalten bleiben.'}
    Require-Closed;Ensure-StandalonePackage;Disable-Standalone;Enable-Standalone ([bool]$standaloneActive.WithUP)
    foreach($n in $extras){Install-Companion $n $true}
    $null=Show-Status;return
  }
  if(Get-StandaloneState){throw 'Bitte zunaechst das Standalone-Profil ueber Auswahl anwenden wechseln.'}
  if($Mode -eq 'Install' -and 'Atmospheres' -in $selected -and 'EDHM' -notin $selected){Invoke-ManagerProfile $selected $extras;return}
  if($extras.Count -and $Mode -in @('Enable','Disable','Uninstall','Install','Reinstall','Prepare')){Invoke-CompanionAction $Mode $extras;if(!$selected.Count){$null=Show-Status;return}}
  if($Mode -in @('Enable','Disable')){if(!$selected.Count){throw 'Bitte mindestens einen Mod auswaehlen.'};Set-ModActivation ($Mode -eq 'Enable') $selected;$null=Show-Status;return}
  if($Mode -eq 'Uninstall'){Remove-SelectedMods $selected;$null=Show-Status;return}
  if($Mode -in @('Install','Reinstall') -and (Read-Profile)){throw 'Deaktivierte Mods sind weiterhin installiert. Bitte fuer Installation/Neuinstallation zuerst alle vorhandenen Mods aktivieren.'}
  $status=Show-Status
  if($Mode -eq 'Check'){if($selected.Count -and (Is-SelectedComplete $status)){Write-Host 'Gewaehlte Komponenten sind korrekt eingerichtet.' -ForegroundColor Green};return}
  Install-SelectedGraphics $Mode $selected
}catch{Write-Host "STOP: $_" -ForegroundColor Red;exit 1}


