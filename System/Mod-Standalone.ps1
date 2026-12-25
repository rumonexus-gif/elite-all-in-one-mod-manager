# Standalone uses its original, independently verified payload, not the EDHM build.
# Keep the entire overlay reversible and do not write into junctions or unknown wrappers.
$standaloneDir=Join-Path $profilePath 'AT-S1'
$standaloneState=Join-Path $profilePath 'standalone-active.json'
$standalonePending=Join-Path $profilePath 'standalone-pending.json'
$standaloneManifestHash='9C13D2DE6103C2C2D2A9C617FF68F899160C099CB35642ED622A0ABD7CF90426'
function Get-StandaloneEntries {
  $manifest=Join-Path $standaloneDir 'manifest.sha256'
  if((Hash $manifest) -ne $standaloneManifestHash){throw 'Standalone-Manifest fehlt oder ist nicht verifiziert.'}
  $rows=@(Get-Content -LiteralPath $manifest|ForEach-Object{
    if($_ -notmatch '^([0-9a-f]{64})\t((?:game|app)/[A-Za-z0-9._+/ ()-]+)$'){throw 'Ungueltige Standalone-Dateiliste.'}
    $h=$Matches[1].ToUpperInvariant();$rel=$Matches[2]
    if(@($rel.Split('/')|Where-Object {$_ -in @('','..','.')}).Count){throw 'Ungueltiger Standalone-Pfad.'}
    [pscustomobject]@{Hash=$h;Relative=$rel}
  })
  if($rows.Count -ne 1166 -or @($rows.Relative|Sort-Object -Unique).Count -ne $rows.Count){throw 'Standalone-Dateiliste unvollstaendig.'}
  return $rows
}
function Test-ExternalStandalone {
  return (!(Test-Path -LiteralPath $standaloneState) -and (Hash (Join-Path $root 'd3dx.ini')) -eq '32B69C2159D628E8A38ECB04330E5E3AD8565E59C264BC901DB80940FACFB074' -and ((Hash $dll) -eq $atmosHash -or ((Hash $dll) -eq $edupHash -and (Hash $chain) -eq $atmosHash)))
}
function Test-StandaloneInstalled {return (Hash (Join-Path $standaloneDir 'manifest.sha256')) -eq $standaloneManifestHash}
function Get-StandaloneState {
  if(Test-Path -LiteralPath $standalonePending){throw "Standalone-Profilwechsel unterbrochen. Sicherung: $standalonePending"}
  if(!(Test-Path -LiteralPath $standaloneState)){return $null}
  $s=Get-Content -LiteralPath $standaloneState -Raw|ConvertFrom-Json
  if($s.Root -ne $root -or $s.Backup -notmatch '^Standalone-[0-9a-f]{32}$'){throw 'Standalone-Profil ungueltig.'}
  return $s
}
function Get-ManagerStatus {
  $a=Get-StandaloneState
  if($a){$s=$a.BaseStatus;$s.Atmospheres=$true;$s.Active_Atmospheres=$true;$s.Active_EDHM=$false;return $s}
  if(Test-ExternalStandalone){
    $s=Get-LiveStatus
    $s.EDHM=$false;$s.Atmospheres=$true
    $s|Add-Member NoteProperty Active_EDHM $false
    $s|Add-Member NoteProperty Active_EDUP ([bool]$s.EDUP)
    $s|Add-Member NoteProperty Active_Atmospheres $true
    return $s
  }
  $s=Get-Status
  if(Test-StandaloneInstalled){$s.Atmospheres=$true}
  return $s
}
function Get-ManagerActivation {
  $s=Get-ManagerStatus
  [pscustomobject]@{EDHM=[bool]$s.Active_EDHM;EDUP=[bool]$s.Active_EDUP;Atmospheres=[bool]$s.Active_Atmospheres}
}
function Ensure-StandalonePackage {
  if(Test-StandaloneInstalled){
    foreach($r in Get-StandaloneEntries){if((Hash (Join-Path $standaloneDir $r.Relative)) -ne $r.Hash){throw "Standalone-Paket beschaedigt: $($r.Relative)"}}
    return
  }
  $zip=Get-Package 'ED-Atmospheres-Standalone-2026.12.23.1.zip' 'https://edatmospheres.com/api/download?version=2026.12.23.1' 'E617F1202201EC535942CEACD60AB91BB738010CEB10088669B5F683512B1D1D'
  New-Item -ItemType Directory -Path $profilePath -Force|Out-Null
  $temp=Join-Path $profilePath ('S-'+[guid]::NewGuid().ToString('N').Substring(0,12))
  New-Item -ItemType Directory -Path $temp|Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $outer=[IO.Compression.ZipFile]::OpenRead($zip)
  $exe=Join-Path $temp 'Setup.exe'
  try{
    $entry=@($outer.Entries|Where-Object FullName -eq 'ED Atmospheres Setup.exe')
    if($entry.Count -ne 1){throw 'Standalone-Setup nicht eindeutig.'}
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry[0],$exe,$false)
  }finally{$outer.Dispose()}
  if((Hash $exe) -ne '4DE68C687BC12115B7EE8224FA4BE76AA73E1A3D262FD541196A290B844937A7'){throw 'Original-Standalone-Setup nicht verifiziert.'}
  # Exact embedded original ZIP from the pinned setup; no binary modification or execution.
  $payload=Join-Path $temp 'payload.zip'
  $inputStream=[IO.File]::OpenRead($exe);$outputStream=[IO.File]::Create($payload)
  try{
    $inputStream.Position=1618564;$left=82154607;$buffer=New-Object byte[] 1048576
    while($left -gt 0){$n=$inputStream.Read($buffer,0,[Math]::Min($buffer.Length,$left));if(!$n){throw 'Standalone-Payload abgeschnitten.'};$outputStream.Write($buffer,0,$n);$left-=$n}
  }finally{$outputStream.Dispose();$inputStream.Dispose()}
  if((Hash $payload) -ne 'C9B4E53845284BF425E76CF67B967562B126A8E577C05EBF46F4000D7FF43F77'){throw 'Standalone-Payload nicht verifiziert.'}
  $stage=Join-Path $temp 'files'
  New-Item -ItemType Directory -Path $stage|Out-Null
  $inner=[IO.Compression.ZipFile]::OpenRead($payload)
  try{
    foreach($entry in $inner.Entries){
      $rel=$entry.FullName
      if($rel -ne 'manifest.sha256' -and ($rel -notmatch '^(game|app)/[A-Za-z0-9._+/ ()-]+$' -or @($rel.Split('/')|Where-Object {$_ -in @('','..','.')}).Count)){throw "Ungueltiger Archivpfad: $rel"}
      $dest=Join-Path $stage $rel
      New-Item -ItemType Directory -Path (Split-Path $dest) -Force|Out-Null
      [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$dest,$false)
    }
  }finally{$inner.Dispose()}
  if(Test-Path -LiteralPath $standaloneDir){throw "Unbekannte Standalone-Dateien im Profil: $standaloneDir"}
  Move-Item -LiteralPath $stage -Destination $standaloneDir
  foreach($r in Get-StandaloneEntries){if((Hash (Join-Path $standaloneDir $r.Relative)) -ne $r.Hash){throw "Standalone-Datei stimmt nicht: $($r.Relative)"}}
  Remove-Item -LiteralPath $temp -Recurse -Force
  Write-Host 'Originales Standalone-Paket 2026.12.23.1 geprueft. EDHM wird nicht benoetigt.' -ForegroundColor Green
}
function Assert-StandaloneSafePath([string]$path,[string]$base){
  $full=[IO.Path]::GetFullPath($path);$base=[IO.Path]::GetFullPath($base).TrimEnd('\');$prefix=$base+'\'
  if(!$full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){throw "Ungueltiger Profilpfad: $path"}
  for($p=$full;$p.Length -gt $base.Length;$p=Split-Path $p){
    if(Test-Path -LiteralPath $p){$i=Get-Item -LiteralPath $p -Force;if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Standalone: unerwartete Verknuepfung: $p"}}
  }
}
function Get-StandaloneTarget($row,[bool]$withUP){
  if($row.Relative -eq 'game/d3d11.dll' -and $withUP){return $chain}
  return Join-Path $root $row.Relative.Substring(5)
}
function Restore-StandaloneRows($state){
  $backup=Join-Path $profilePath $state.Backup
  foreach($r in $state.Rows){
    $path=[string]$r.Path
    $allowedConfig=@($cfg,(Join-Path (Split-Path $cfg) 'edup-flat.ini'))
    if($path -notin $allowedConfig){Assert-StandaloneSafePath $path $root}else{Test-ProfileLeaf $path}
    if($r.OldHash){
      $source=Join-Path $backup $r.File
      Assert-StandaloneSafePath $source $backup
      if((Hash $source) -ne $r.OldHash){throw "Standalone-Sicherung fehlt: $source"}
    }
  }
  foreach($r in $state.Rows){Set-ProfileTarget $r.Path (Join-Path $backup $r.File) ([string]$r.OldHash)}
}
function Enable-Standalone([bool]$withUP){
  Require-Closed
  if(Get-StandaloneState){throw 'Standalone bereits aktiv.'}
  $base=Get-Status
  if($base.Active_EDHM -or $base.Active_Atmospheres -or [bool]$base.Active_EDUP -ne $withUP){throw 'Erst die EDHM-Grafikkette deaktivieren.'}
  if((Hash $dll) -ne $(if($withUP){$edupHash}else{''}) -or (Hash $chain)){throw 'Unbekannte Direct3D-DLL vorhanden; Standalone wird nicht ungeprueft eingebunden.'}
  Ensure-StandalonePackage
  $backupName='Standalone-'+[guid]::NewGuid().ToString('N')
  $backup=Join-Path $profilePath $backupName;New-Item -ItemType Directory -Path $backup|Out-Null
  $rows=New-Object 'System.Collections.Generic.List[object]'
  $privateSettings=Join-Path $profilePath 'Standalone-user-settings.ini'
  $gameEntries=@(Get-StandaloneEntries|Where-Object Relative -like 'game/*')
  if('game/d3d11.dll' -notin $gameEntries.Relative -or 'game/d3dx.ini' -notin $gameEntries.Relative){throw 'Standalone-Dateiliste unvollstaendig.'}
  foreach($entry in $gameEntries){
    $target=Get-StandaloneTarget $entry $withUP
    Assert-StandaloneSafePath $target $root;Test-ProfileLeaf $target
    $before=Hash $target
    $source=Join-Path $standaloneDir $entry.Relative
    $desiredHash=$entry.Hash
    if($entry.Relative -eq 'game/d3dx_user.ini' -and (Hash $privateSettings)){$source=$privateSettings;$desiredHash=Hash $privateSettings}
    if($before -eq $desiredHash -and $entry.Relative -ne 'game/d3dx_user.ini'){continue}
    # The two original configuration files can replace backed-up EDHM configs. Other
    # changed resources might belong to another graphics mod; refuse rather than overwrite.
    if($before -and $entry.Relative -notin @('game/d3dx.ini','game/d3dx_user.ini')){throw "Andere Grafikdatei vorhanden: $target. Keine Ueberschreibung."}
    $name="$($rows.Count).bak"
    if($before){Copy-ProfileFile $target (Join-Path $backup $name) $before}
    $rows.Add([pscustomobject]@{Path=$target;File=$name;OldHash=$before;NewHash=$desiredHash;Source=$entry.Relative;SourcePath=$source})
  }
  if($withUP){
    foreach($f in $cfg,(Join-Path (Split-Path $cfg) 'edup-flat.ini')){
      if(!(Test-Path -LiteralPath $f)){continue}
      Test-ProfileLeaf $f
      $oldHash=Hash $f;$name="$($rows.Count).bak"
      Copy-ProfileFile $f (Join-Path $backup $name) $oldHash
      $rows.Add([pscustomobject]@{Path=$f;File=$name;OldHash=$oldHash;NewHash='';Source='CHAIN'})
    }
  }
  $state=[pscustomobject]@{Root=$root;Backup=$backupName;Rows=@($rows.ToArray());BaseStatus=$base;WithUP=$withUP}
  $state|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $standalonePending -Encoding UTF8
  try{
    foreach($r in $rows){
      if($r.Source -eq 'CHAIN'){Set-ProfileChain $r.Path 'd3d11_edhm.dll';$r.NewHash=Hash $r.Path}
      else{
        New-Item -ItemType Directory -Path (Split-Path $r.Path) -Force|Out-Null
        Set-ProfileTarget $r.Path $r.SourcePath $r.NewHash
      }
    }
    $state|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $standalonePending -Encoding UTF8
    Move-Item -LiteralPath $standalonePending -Destination $standaloneState
    Write-Host 'Standalone aktiv; EDHM bleibt unveraendert installiert und AUS.' -ForegroundColor Green
  }catch{
    $failure=$_;Restore-StandaloneRows $state
    Move-Item -LiteralPath $standalonePending -Destination (Join-Path $backup 'rolled-back.json')
    throw $failure
  }
}
function Disable-Standalone {
  Require-Closed
  $state=Get-StandaloneState;if(!$state){return}
  $backup=Join-Path $profilePath $state.Backup
  if(@(Get-Process -Name pythonw -ErrorAction SilentlyContinue|Where-Object {$_.Path -like "$standaloneDir*"}).Count){throw 'Bitte den Standalone-Klimahelfer schliessen.'}
  foreach($r in $state.Rows){
    $actual=Hash $r.Path
    if($r.Source -eq 'game/d3dx_user.ini' -and $actual -and $actual -ne $r.NewHash){
      # Preserve personal runtime settings separately before restoring base.
      Copy-ProfileFile $r.Path (Join-Path $backup 'Standalone-user-settings.ini') $actual
      Copy-ProfileFile $r.Path (Join-Path $profilePath 'Standalone-user-settings.ini') $actual
      continue
    }
    if($actual -ne $r.NewHash){throw "Standalone-Datei ausserhalb des Managers veraendert: $($r.Path). Sicherung bleibt erhalten."}
  }
  Copy-Item -LiteralPath $standaloneState -Destination $standalonePending
  Restore-StandaloneRows $state
  Move-Item -LiteralPath $standaloneState -Destination (Join-Path $backup 'completed.json')
  Remove-Item -LiteralPath $standalonePending
  Write-Host 'Standalone deaktiviert; vorherige Grafikdateien wiederhergestellt.'
}
function Start-StandaloneGame {
  $state=Get-StandaloneState;if(!$state){throw 'Standalone nicht aktiv.'}
  $activeDll=if($state.WithUP){$chain}else{$dll}
  if((Hash $activeDll) -ne $atmosHash -or (Hash (Join-Path $root 'd3dx.ini')) -ne '32B69C2159D628E8A38ECB04330E5E3AD8565E59C264BC901DB80940FACFB074'){throw 'Standalone-Grafikkette stimmt nicht.'}
  if($state.WithUP -and ((Hash $dll) -ne $edupHash -or (Read-ChainValue $cfg) -ne 'd3d11_edhm.dll')){throw 'Standalone / ED-UP-Kette stimmt nicht.'}
  foreach($r in @(Get-StandaloneEntries|Where-Object Relative -like 'app/*')){if((Hash (Join-Path $standaloneDir $r.Relative)) -ne $r.Hash){throw "Standalone-Helfer wurde veraendert: $($r.Relative)"}}
  $helper=Join-Path $standaloneDir 'app\helper'
  [IO.File]::WriteAllText((Join-Path $helper 'game.txt'),$root,[Text.UTF8Encoding]::new($false))
  Start-Process -FilePath (Join-Path $standaloneDir 'app\runtime\pythonw.exe') -ArgumentList @('-B',('"' +(Join-Path $helper 'atmospheres_launcher.py')+'"')) -WorkingDirectory $helper -WindowStyle Normal
  Write-Host 'Originaler Standalone-Klimahelfer und Elite gestartet.'
}

function Invoke-ManagerProfile([string[]]$graphics,[string[]]$extras){
  if(Test-ExternalStandalone){throw 'Originale externe Standalone-Installation erkannt. Bitte im Original-Setup Restore previous files waehlen, damit der Manager das Profil gesichert uebernehmen kann.'}
  $old=Get-StandaloneState
  $standalone='Atmospheres' -in $graphics -and 'EDHM' -notin $graphics
  $baseGraphics=@($graphics|Where-Object {$_ -ne 'Atmospheres' -or !$standalone})
  if($old -and $standalone -and [bool]$old.WithUP -eq ('EDUP' -in $graphics)){
    $flags=Get-CompanionFlags
    $sameExtras=@($companionCatalog.Keys|Where-Object {[bool]$flags[$_] -ne ($_ -in $extras) -or ($_ -in $extras -and !(Get-Companion $_))}).Count -eq 0
    if($sameExtras){Write-Host 'Standalone-Auswahl bereits aktiv; keine Neuinstallation oder Profilwechsel.';$null=Show-Status;return}
  }
  if(!$old -and !$standalone){Invoke-DesiredProfile $graphics $extras;return}
  $variant=if($standalone){'Standalone 2026.12.23.1 (kein EDHM; ED-UP-Kette experimentell)'}elseif('Atmospheres' -in $graphics){'EDHM-Ausgabe 2026.12.23.2'}else{'AUS'}
  Write-Host "Atmospheres: $variant. Die Haken bestimmen das Profil; nicht ausgewaehlte Mods bleiben installiert."
  if(!(Confirm-Manager ("Auswahl anwenden? Atmospheres: $variant. "+(@($graphics)+@($extras) -join ', ')+". Grafikdateien werden vor einem Variantenwechsel gesichert."))){Write-Host 'Abgebrochen. Keine Aenderung.';return}
  if($standalone){Ensure-StandalonePackage}
  if($old){Disable-Standalone}
  $oldBase=Get-Activation
  $oldNames=@('EDHM','EDUP','Atmospheres'|Where-Object {$oldBase.$_})
  try{
    Invoke-DesiredProfile $baseGraphics $extras -alreadyConfirmed
    $baseActive=Get-Activation
    foreach($n in 'EDHM','EDUP','Atmospheres'){if([bool]$baseActive.$n -ne ($n -in $baseGraphics)){throw 'Basisauswahl wurde nicht bestaetigt.'}}
    if($standalone){Enable-Standalone ('EDUP' -in $graphics)}
    $null=Show-Status
  }catch{
    $failure=$_
    try{
      if(!(Get-StandaloneState)){
        Set-ModActivation $true $oldNames -exact -alreadyConfirmed
        if($old){Enable-Standalone ([bool]$old.WithUP)}
      }
    }catch{Write-Host "Vorheriges Profil konnte nicht sicher wiederhergestellt werden: $_" -ForegroundColor Yellow}
    throw $failure
  }
}
function Invoke-ManagerUninstall([string[]]$graphics,[string[]]$extras){
  if(!$graphics.Count){Invoke-SelectedUninstall $graphics $extras;return}
  if(Test-ExternalStandalone){throw 'Externe Standalone-Installation erkannt. Bitte fuer diese Ausgabe das offizielle Setup zum Entfernen oder Wiederherstellen verwenden.'}
  $old=Get-StandaloneState
  $st=Get-ManagerStatus
  $removeAtmos='Atmospheres' -in $graphics
  # The EDHM edition must be restored by its original installer before EDHM can
  # be removed. Keep Atmospheres as its separately verified standalone variant.
  $combined=if($old){[bool]$old.BaseStatus.Atmospheres}else{[bool](Get-Status).Atmospheres}
  $convert='EDHM' -in $graphics -and $combined -and !$removeAtmos
  if(!$old -and !$convert -and !($removeAtmos -and (Test-StandaloneInstalled))){Invoke-SelectedUninstall $graphics $extras;return}
  $message="Wirklich deinstallieren? "+(@($graphics)+@($extras) -join ', ')+'. Andere Mods bleiben installiert.'
  if($convert){$message+=" Atmospheres wechselt zur eigenstaendigen Standalone-Ausgabe, weil die aktuelle EDHM-Ausgabe an EDHM gebunden ist. Das Original-Setup stellt zuerst die EDHM-Dateien wieder her."}
  if(!(Confirm-Manager $message)){Write-Host 'Abgebrochen. Keine Aenderung.';return}
  Require-Closed
  if($convert){Ensure-StandalonePackage}
  if($old){Disable-Standalone}
  $baseNames=@($graphics|Where-Object {$_ -ne 'Atmospheres' -or $combined})
  if($convert){$baseNames+=@('Atmospheres')}
  if($baseNames.Count -or $extras.Count){Invoke-SelectedUninstall $baseNames $extras -alreadyConfirmed}
  if($removeAtmos -and (Test-StandaloneInstalled)){
    $archive=Join-Path $profilePath ('Standalone-deinstalliert-'+[guid]::NewGuid().ToString('N'))
    Move-Item -LiteralPath $standaloneDir -Destination $archive
    Write-Host "Standalone aus der Verwaltung entfernt; Einstellungen und Dateien gesichert: $archive"
  }
  if(!$removeAtmos -and ($old -or ($convert -and $st.Active_Atmospheres))){
    $baseActive=Get-Activation
    Set-ModActivation $true @(if($baseActive.EDUP){'EDUP'}) -exact -alreadyConfirmed
    Enable-Standalone ([bool]$baseActive.EDUP)
  }
  $null=Show-Status
}
