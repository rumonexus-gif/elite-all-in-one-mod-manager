# Reversible loader profiles. No vendor application or personal settings are removed.
$profileKey=[BitConverter]::ToString(([Security.Cryptography.SHA256]::Create()).ComputeHash([Text.Encoding]::UTF8.GetBytes($root.ToLowerInvariant()))).Replace('-','')
$profilePath=Join-Path $env:LOCALAPPDATA ("EliteAllInOne\Profiles\"+$profileKey)
$profileState=Join-Path $profilePath 'state.json'
$pending=Join-Path $profilePath 'pending.json'
$vrFile=Join-Path $root 'Openvr\win64\openvr_api.dll'
$vrOriginal=Join-Path $root 'Openvr\win64\openvr_api_orig.dll'
$vrHash='7C85FCF65609B95BFEEB3FA01A5C8D656BD40AFD4C6EC1523FBDE2917C1CF864'
function Read-Profile([switch]$AllowDllDrift){
  if(Test-Path -LiteralPath $pending){throw "Eine abgebrochene Profil-Aenderung braucht Wiederherstellung. Sicherung: $pending"}
  if(!(Test-Path -LiteralPath $profileState)){return $null}
  $p=Get-Content -LiteralPath $profileState -Raw|ConvertFrom-Json
  if($p.Root -ne $root -or $p.Version -ne 1){throw 'Profil gehoert nicht zu diesem Spielordner.'}
  if($p.Cache -notmatch '^Cache-[0-9a-f]{32}$'){throw 'Ungueltiger Profil-Speicher.'}
  $cacheDir=Join-Path $profilePath $p.Cache
  if($p.InstalledHM -and ($p.HMHash -notin @($edhmHash,$edhmPatchedHash) -or (Hash (Join-Path $cacheDir 'edhm.dll')) -ne $p.HMHash)){throw 'EDHM-Profilsicherung fehlt oder ist beschaedigt.'}
  if($p.InstalledUP -and (Hash (Join-Path $cacheDir 'edup.dll')) -ne $edupHash){throw 'ED-UP-Profilsicherung fehlt oder ist beschaedigt.'}
  if($p.InstalledAtmos -and ((Hash (Join-Path $cacheDir 'atmos.dll')) -ne $atmosHash -or (Hash (Join-Path $cacheDir 'atmos.ini')) -ne $p.IniHash)){throw 'Atmospheres-Profilsicherung fehlt oder ist beschaedigt.'}
  foreach($pair in @(@($dll,$p.PrimaryHash),@($chain,$p.ChainHash),@($vrFile,$p.VRHash))){
    if((Hash $pair[0]) -ne [string]$pair[1] -and !($AllowDllDrift -and $pair[0] -in @($dll,$chain))){throw "Grafikdatei ausserhalb des Managers veraendert: $($pair[0]). Keine automatische Ueberschreibung."}
  }
  if($p.InstalledAtmos -and (Test-Path -LiteralPath $ini -PathType Leaf) -ne [bool]$p.ActiveAtmos){throw 'Atmospheres-Konfiguration wurde ausserhalb des Managers veraendert.'}
  if($p.ActiveUP){
    $v=Read-ChainValue $cfg
    if(($p.ActiveHM -and $v -ne 'd3d11_edhm.dll') -or (!$p.ActiveHM -and $v -ne 'none')){throw 'ED-UP-Kette wurde ausserhalb des Managers veraendert.'}
    $f=Join-Path (Split-Path $cfg) 'edup-flat.ini'
    $fv=Read-ChainValue $f
    if((Test-Path -LiteralPath $f) -and (($p.ActiveHM -and $fv -notin @('','d3d11_edhm.dll')) -or (!$p.ActiveHM -and $fv -notin @('','none')))){throw 'ED-UP Flat-Kette wurde ausserhalb des Managers veraendert.'}
  }
  return $p
}
# Inspect only the two manager-owned Direct3D loader locations. All other
# profile, configuration and VR consistency checks remain strict.
function Get-ProfileDllDrift{
  $p=Read-Profile -AllowDllDrift
  if(!$p){return}
  $cache=Join-Path $profilePath $p.Cache
  $selectedHash=if($p.ActiveAtmos){$atmosHash}elseif($p.ActiveHM){[string]$p.HMHash}else{''}
  $source=if($p.ActiveAtmos){Join-Path $cache 'atmos.dll'}elseif($p.ActiveHM){Join-Path $cache 'edhm.dll'}else{''}
  $expectedPrimary=if($p.ActiveUP){$edupHash}else{$selectedHash}
  $expectedChain=if($p.ActiveUP){$selectedHash}else{''}
  if([string]$p.PrimaryHash -ne $expectedPrimary -or [string]$p.ChainHash -ne $expectedChain){throw 'Gespeicherte Grafikdateien stimmen nicht mit der Profilauswahl ueberein.'}
  $pairs=@(
    @{Path=$dll;Expected=$expectedPrimary;Source=$(if($p.ActiveUP){Join-Path $cache 'edup.dll'}else{$source})},
    @{Path=$chain;Expected=$expectedChain;Source=$(if($p.ActiveUP){$source}else{''})}
  )
  foreach($r in $pairs){
    Test-ProfileLeaf $r.Path
    $actual=Hash $r.Path
    if($actual -eq $r.Expected){continue}
    if($r.Expected -and (Hash $r.Source) -ne $r.Expected){throw 'Verifizierte Reparaturquelle fehlt.'}
    $r.Actual=$actual
    $r.Kind=if(!$actual){'Datei fehlt'}elseif($actual -in @($edhmHash,$edhmPatchedHash,$edupHash,$atmosHash)){'Bekannte Originaldatei'}else{'Unbekannte Datei'}
    [pscustomobject]$r
  }
}
function Repair-ProfileDllDrift{
  Require-Closed
  if(@(Get-Process -Name pythonw -ErrorAction SilentlyContinue|Where-Object {$_.Path -like '*ED Atmospheres EDHM*'}).Count){throw 'Bitte auch den Atmospheres-Klimahelfer schliessen.'}
  $drift=@(Get-ProfileDllDrift)
  if(!$drift.Count){return $true}
  foreach($r in $drift){Write-Host "Profilkonflikt: $($r.Kind): $($r.Path) | Ist: $($r.Actual) | Soll: $($r.Expected)" -ForegroundColor Yellow}
  $details=($drift|ForEach-Object {"$($_.Kind): $($_.Path)"}) -join ' | '
  if(!(Confirm-Manager ("Gespeichertes Grafikprofil reparieren? Abweichende Dateien werden vor dem Austausch verifiziert gesichert. Danach Auswahl erneut pruefen. | "+$details))){Write-Host 'Reparatur abgebrochen. Keine Aenderung.';return $false}
  Require-Closed
  $fresh=@(Get-ProfileDllDrift)
  if($fresh.Count -ne $drift.Count){throw 'Grafikdateien haben sich seit der Freigabe geaendert. Keine Aenderung.'}
  for($i=0;$i -lt $fresh.Count;$i++){if($fresh[$i].Path -ne $drift[$i].Path -or $fresh[$i].Actual -ne $drift[$i].Actual -or $fresh[$i].Expected -ne $drift[$i].Expected){throw 'Grafikdateien haben sich seit der Freigabe geaendert. Keine Aenderung.'}}
  $tx=Join-Path $profilePath ('Sicherung-Reparatur-'+[guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tx|Out-Null
  $rows=@()
  for($i=0;$i -lt $fresh.Count;$i++){
    $r=$fresh[$i];$saved=Join-Path $tx ("$i.bak")
    if($r.Actual){Copy-ProfileFile $r.Path $saved $r.Actual}
    $rows += [pscustomobject]@{Path=$r.Path;Hash=$r.Actual;Backup=$saved}
  }
  $rows|ConvertTo-Json -Depth 4|Set-Content -LiteralPath $pending -Encoding UTF8
  Write-Host "Sicherung: $tx"
  $changed=@()
  try{
    foreach($r in $fresh){
      if((Hash $r.Path) -ne $r.Actual){throw 'Datei seit Sicherung geaendert; Reparatur abgebrochen.'}
      $changed+=@($r.Path)
      Set-ProfileTarget $r.Path $r.Source $r.Expected
    }
    # Keep the recovery journal until all restored hashes are verified.
    foreach($r in $fresh){if((Hash $r.Path) -ne $r.Expected){throw 'Reparaturpruefung fehlgeschlagen.'}}
    Move-Item -LiteralPath $pending -Destination (Join-Path $tx 'completed.json')
  }catch{
    $failure=$_
    foreach($row in $rows){if($row.Path -in $changed){Set-ProfileTarget $row.Path $row.Backup $row.Hash}}
    Move-Item -LiteralPath $pending -Destination (Join-Path $tx 'rolled-back.json')
    throw $failure
  }
  $null=Read-Profile
  Write-Host 'Gespeichertes Grafikprofil repariert. Keine Mod wurde deinstalliert.' -ForegroundColor Green
  return $true
}
function Get-Activation{
  $p=Read-Profile
  if($p){return [pscustomobject]@{EDHM=[bool]$p.ActiveHM;EDUP=[bool]$p.ActiveUP;Atmospheres=[bool]$p.ActiveAtmos}}
  $h=Hash $dll;$c=Hash $chain
  $up=$h -eq $edupHash
  $hm=($h -in @($edhmHash,$edhmPatchedHash,$atmosHash)) -or ($up -and $c -in @($edhmHash,$edhmPatchedHash,$atmosHash) -and (Read-ChainValue $cfg) -eq 'd3d11_edhm.dll')
  $at=$hm -and (($h -eq $atmosHash) -or ($up -and $c -eq $atmosHash)) -and (Test-Path -LiteralPath $ini -PathType Leaf)
  [pscustomobject]@{EDHM=$hm;EDUP=$up;Atmospheres=$at}
}
function Get-Status{
  $s=Get-LiveStatus
  $p=Read-Profile
  if($p){$s.EDHM=[bool]$p.InstalledHM;$s.EDUP=[bool]$p.InstalledUP;$s.Atmospheres=[bool]$p.InstalledAtmos;$s.Chain=$true}
  $a=Get-Activation
  $s|Add-Member NoteProperty Active_EDHM $a.EDHM
  $s|Add-Member NoteProperty Active_EDUP $a.EDUP
  $s|Add-Member NoteProperty Active_Atmospheres $a.Atmospheres
  return $s
}
function Copy-ProfileFile([string]$from,[string]$to,[string]$expected){
  if(!$expected -or (Hash $from) -ne $expected){throw "Quelldatei nicht verifiziert: $from"}
  Copy-Item -LiteralPath $from -Destination $to -Force
  if((Hash $to) -ne $expected){throw "Kopierpruefung fehlgeschlagen: $to"}
}
function Test-ProfileLeaf([string]$path){
  if(Test-Path -LiteralPath $path){
    $item=Get-Item -LiteralPath $path -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Unerwartete Verknuepfung oder Ordner: $path"}
  }
}
function Set-ProfileTarget([string]$path,[string]$src,[string]$hashValue){
  Test-ProfileLeaf $path
  if((Hash $path) -eq $hashValue){return}
  if(!$hashValue){
    if(Test-Path -LiteralPath $path -PathType Leaf){Remove-Item -LiteralPath $path -Force}
  }else{Copy-ProfileFile $src $path $hashValue}
  if((Hash $path) -ne $hashValue){throw "Zielpruefung fehlgeschlagen: $path"}
}
function Set-ProfileChain([string]$file,[string]$value){
  if(!(Test-Path -LiteralPath $file)){return}
  $v=Read-ChainValue $file
  if($v -notin @('','none','d3d11_edhm.dll')){throw "Andere Grafik-DLL in $file. Keine Aenderung."}
  if($v -eq $value){return}
  $raw=[IO.File]::ReadAllText($file)
  $pattern='(?im)^[ \t]*real_dll[ \t]*=[^\r\n]*'
  if($raw -notmatch $pattern){if($file -eq $cfg){throw 'Keine real_dll-Zeile gefunden.'};return}
  [IO.File]::WriteAllText($file,[regex]::Replace($raw,$pattern,("real_dll = "+$value)),[Text.UTF8Encoding]::new($false))
  if((Read-ChainValue $file) -ne $value){throw 'Ketten-Konfiguration nicht bestaetigt.'}
}
function Set-ModActivation([bool]$enable,[string[]]$names,[switch]$exact,[switch]$alreadyConfirmed){
  Require-Closed
  if(@(Get-Process -Name pythonw -ErrorAction SilentlyContinue|Where-Object {$_.Path -like '*ED Atmospheres EDHM*'}).Count){throw 'Bitte auch den Atmospheres-Klimahelfer schliessen.'}
  $old=Read-Profile
  $status=Get-Status
  $a=Get-Activation
  $installed=@{EDHM=[bool]$status.EDHM;EDUP=[bool]$status.EDUP;Atmospheres=[bool]$status.Atmospheres}
  $desired=@{EDHM=[bool]$a.EDHM;EDUP=[bool]$a.EDUP;Atmospheres=[bool]$a.Atmospheres}
  if($exact){foreach($n in @('EDHM','EDUP','Atmospheres')){$desired[$n]=$false}}
  foreach($n in $names){
    if($enable -and !$installed[$n]){throw "$n ist nicht installiert. Bitte zuerst installieren."}
    $desired[$n]=$enable -and $installed[$n]
  }
  if($enable -and $desired.Atmospheres){if(!$installed.EDHM){throw 'Atmospheres braucht EDHM.'};$desired.EDHM=$true}
  if(!$enable -and !$desired.EDHM){$desired.Atmospheres=$false}
  $plan= @('EDHM','EDUP','Atmospheres')|ForEach-Object {"$_ : "+$(if($desired[$_]){'AN'}else{'AUS'})}
  Write-Host ("Geplante Aktivierung: "+($plan -join ' | ')) -ForegroundColor Cyan
  if(!$desired.EDUP -and $installed.EDUP){Write-Host 'ED-UP-Grafik-Hook und VR-Hook werden deaktiviert. Installierte Upscaling-Bibliotheken bleiben erhalten.'}
  if($desired.EDHM -eq $a.EDHM -and $desired.EDUP -eq $a.EDUP -and $desired.Atmospheres -eq $a.Atmospheres){Write-Host 'Auswahl ist bereits so eingestellt.';return}
  if(!$alreadyConfirmed -and !(Confirm-Manager ('Geplante Aktivierung: '+($plan -join ' | ')))){Write-Host 'Abgebrochen. Keine Aenderung.';return}
  Require-Closed
  foreach($path in $dll,$chain,$ini,$vrFile,$vrOriginal,$cfg,(Join-Path (Split-Path $cfg) 'edup-flat.ini')){Test-ProfileLeaf $path}
  $h=Hash $dll;$c=Hash $chain
  foreach($x in $h,$c){if($x -and $x -notin @($edupHash,$edhmHash,$edhmPatchedHash,$atmosHash)){throw 'Unbekannte Grafik-DLL. Keine Aenderung.'}}
  if(!$old -and $installed.EDUP -and (Hash $dll) -ne $edupHash){throw 'ED-UP-Installation nicht eindeutig.'}
  if(!$old -and $installed.Atmospheres -and !$a.Atmospheres){throw 'Atmospheres-Kette ist nicht eindeutig. Bitte zuerst reparieren.'}
  if(!$old -and $installed.EDHM -and !$a.EDHM){throw 'EDHM-Kette ist nicht eindeutig. Bitte zuerst reparieren.'}
  New-Item -ItemType Directory -Path $profilePath -Force|Out-Null
  $cache=Join-Path $profilePath ('Cache-'+[guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $cache -Force|Out-Null
  $upSource=if($h -eq $edupHash){$dll}elseif($old -and $old.InstalledUP){Join-Path $profilePath "$($old.Cache)\edup.dll"}else{''}
  $hmSource=if($h -in @($edhmHash,$edhmPatchedHash)){$dll}elseif($c -in @($edhmHash,$edhmPatchedHash)){$chain}elseif($old -and $old.HMHash){Join-Path $profilePath "$($old.Cache)\edhm.dll"}else{''}
  $atSource=if($h -eq $atmosHash){$dll}elseif($c -eq $atmosHash){$chain}elseif($old -and $old.InstalledAtmos){Join-Path $profilePath "$($old.Cache)\atmos.dll"}else{''}
  if($installed.EDUP){Copy-ProfileFile $upSource (Join-Path $cache 'edup.dll') $edupHash}
  if($installed.Atmospheres){Copy-ProfileFile $atSource (Join-Path $cache 'atmos.dll') $atmosHash}
  if($installed.EDHM -and !$hmSource){
    # The combined EDHM/Atmospheres binary cannot be used for EDHM alone.
    Ensure-AtmosReference
    $hmSource=Join-Path $PSScriptRoot 'Backups\EDHM-23-Referenz\d3d11.dll'
  }
  $hmHash=''
  if($installed.EDHM){
    $hmHash=Hash $hmSource
    if($hmHash -notin @($edhmHash,$edhmPatchedHash)){throw 'Original-EDHM fehlt oder ist unbekannt.'}
    Copy-ProfileFile $hmSource (Join-Path $cache 'edhm.dll') $hmHash
  }
  $iniHash=''
  if($installed.Atmospheres){
    $iniSrc=if(Test-Path -LiteralPath $ini){$ini}else{Join-Path $profilePath "$($old.Cache)\atmos.ini"}
    $iniHash=Hash $iniSrc
    if(!$iniHash -or (!$a.Atmospheres -and $old -and $iniHash -ne $old.IniHash)){throw 'Gesicherte Atmospheres-Einstellungen fehlen oder wurden veraendert.'}
    Copy-ProfileFile $iniSrc (Join-Path $cache 'atmos.ini') $iniHash
  }
  $vrCurrent=Hash $vrFile
  $vrMod=$false;$vrOrigHash=''
  if($installed.EDUP){
    $vrMod=($vrCurrent -eq $vrHash) -or ($old -and $old.HasVR)
    if($vrMod){
      $src=if($vrCurrent -eq $vrHash){$vrFile}else{Join-Path $profilePath "$($old.Cache)\vr-edup.dll"}
      Copy-ProfileFile $src (Join-Path $cache 'vr-edup.dll') $vrHash
      $record=Join-Path $root 'edup_install\state.ini'
      if(!(Test-Path -LiteralPath $record)){throw 'ED-UP VR-Installationsnachweis fehlt.'}
      $recordText=[IO.File]::ReadAllText($record)
      $m=[regex]::Match($recordText,'(?im)^\s*orig_sha256\s*=\s*([0-9a-f]{64})\s*$')
      $vrOrigHash=$m.Groups[1].Value.ToUpperInvariant()
      if(!$vrOrigHash -or (Hash $vrOriginal) -ne $vrOrigHash){throw 'Originale OpenVR-DLL nicht eindeutig verifiziert.'}
      Copy-ProfileFile $vrOriginal (Join-Path $cache 'vr-original.dll') $vrOrigHash
      if($vrCurrent -notin @($vrHash,$vrOrigHash)){throw 'Unbekannte VR-DLL.'}
    }
  }
  $tx=Join-Path $profilePath ('Sicherung-'+(Get-Date -Format yyyyMMdd-HHmmss)+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
  New-Item -ItemType Directory -Path $tx -Force|Out-Null
  $targets=@($dll,$chain,$ini)
  if($installed.EDUP){if(!(Test-Path -LiteralPath $cfg)){throw 'ED-UP-Konfiguration fehlt.'};$targets+=@($cfg,(Join-Path (Split-Path $cfg) 'edup-flat.ini'))}
  if($vrMod){$targets+=$vrFile}
  $rows=@()
  for($i=0;$i -lt $targets.Count;$i++){
    $path=$targets[$i];$before=Hash $path;$saved=Join-Path $tx ("$i.bak")
    if($before){Copy-ProfileFile $path $saved $before}
    $rows+= [pscustomobject]@{Path=$path;Hash=$before;Backup=$saved}
  }
  if(Test-Path -LiteralPath $profileState){Copy-Item -LiteralPath $profileState -Destination (Join-Path $tx 'previous-state.json')}
  $rows|ConvertTo-Json -Depth 4|Set-Content -LiteralPath $pending -Encoding UTF8
  Write-Host "Sicherung: $tx"
  try{
    $selectedHM=if($desired.Atmospheres){Join-Path $cache 'atmos.dll'}elseif($desired.EDHM){Join-Path $cache 'edhm.dll'}else{''}
    $selectedHash=if($desired.Atmospheres){$atmosHash}elseif($desired.EDHM){$hmHash}else{''}
    if($desired.EDUP){
      Set-ProfileTarget $dll (Join-Path $cache 'edup.dll') $edupHash
      Set-ProfileTarget $chain $selectedHM $selectedHash
    }else{
      Set-ProfileTarget $dll $selectedHM $selectedHash
      Set-ProfileTarget $chain '' ''
    }
    if($installed.Atmospheres){
      $ih=if($desired.Atmospheres){$iniHash}else{''}
      Set-ProfileTarget $ini (Join-Path $cache 'atmos.ini') $ih
    }
    if($installed.EDUP){
      $value=if($desired.EDHM){'d3d11_edhm.dll'}else{'none'}
      if($desired.EDUP){Set-ProfileChain $cfg $value;Set-ProfileChain (Join-Path (Split-Path $cfg) 'edup-flat.ini') $value}
      if($vrMod){
        if($desired.EDUP){Set-ProfileTarget $vrFile (Join-Path $cache 'vr-edup.dll') $vrHash}
        else{Set-ProfileTarget $vrFile (Join-Path $cache 'vr-original.dll') $vrOrigHash}
      }
    }
    $new=[ordered]@{Version=1;Root=$root;Cache=(Split-Path $cache -Leaf);InstalledHM=$installed.EDHM;InstalledUP=$installed.EDUP;InstalledAtmos=$installed.Atmospheres;ActiveHM=$desired.EDHM;ActiveUP=$desired.EDUP;ActiveAtmos=$desired.Atmospheres;HMHash=$hmHash;IniHash=$iniHash;HasVR=[bool]$vrMod;PrimaryHash=(Hash $dll);ChainHash=(Hash $chain);VRHash=(Hash $vrFile)}
    $allActive=($desired.EDHM -eq $installed.EDHM -and $desired.EDUP -eq $installed.EDUP -and $desired.Atmospheres -eq $installed.Atmospheres)
    if($allActive){
      if(Test-Path -LiteralPath $profileState){Move-Item -LiteralPath $profileState -Destination (Join-Path $tx 'completed-state.json')}
    }else{
      $tempState=Join-Path $tx 'new-state.json'
      $new|ConvertTo-Json -Depth 4|Set-Content -LiteralPath $tempState -Encoding UTF8
      Copy-Item -LiteralPath $tempState -Destination $profileState -Force
    }
    Move-Item -LiteralPath $pending -Destination (Join-Path $tx 'completed.json')
    Write-Host 'Aktivierung gesichert und ueberprueft. Keine Mod wurde deinstalliert.' -ForegroundColor Green
  }catch{
    $failure=$_
    foreach($row in $rows){Set-ProfileTarget $row.Path $row.Backup $row.Hash}
    $prior=Join-Path $tx 'previous-state.json'
    if(Test-Path -LiteralPath $prior){Copy-Item -LiteralPath $prior -Destination $profileState -Force}
    elseif(Test-Path -LiteralPath $profileState){Remove-Item -LiteralPath $profileState -Force}
    Move-Item -LiteralPath $pending -Destination (Join-Path $tx 'rolled-back.json')
    throw $failure
  }
}

