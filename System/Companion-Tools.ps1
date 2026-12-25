# Companion apps run outside the Elite graphics chain.
$companionCatalog=[ordered]@{
  EDCoPilot=@{Repo='Razzafrag/EDCoPilot-Installer';Version='1.11.797';Tag='v1.11.797';Asset='EDCoPilot.v1.11.797.msi';Hash='5e04da1044e1997b303dec87754542a851ea77989d2fcee3829cfdac4968a91a';Exe='LaunchEDCoPilot.exe';Type='msi'}
  SrvSurvey=@{Repo='njthomson/SrvSurvey';Version='2.0.95.77';Tag='2.0.95.77';Asset='SrvSurvey-2.0.95.77.zip';Hash='bc3c3a346e4cdfc149e891e062f26a835fb7d7d2504b8417d63cf3b5722b2cbf';Exe='SrvSurvey.exe';Type='zip'}
  EDDiscovery=@{Repo='EDDiscovery/EDDiscovery';Version='20.1.1';Tag='Release_20.1.1';Asset='EDDiscovery.Portable.20.1.1.zip';Hash='7b25a1448878dcff251b6f8a71f0e8a2b94a82a68c4e7bfd57be2e01d490bb81';Exe='EDDiscovery.exe';Type='zip'}
}
$companionBase=Join-Path $env:LOCALAPPDATA 'EliteAllInOne\Companions'
$companionFlagPath=Join-Path $profilePath 'companion-autostart.json'
function Get-CompanionFlags {
  $result=@{}
  if(Test-Path -LiteralPath $companionFlagPath){
    $raw=Get-Content -LiteralPath $companionFlagPath -Raw|ConvertFrom-Json
    foreach($n in $companionCatalog.Keys){$result[$n]=[bool]$raw.$n}
  }
  return $result
}
function Save-CompanionFlags($flags){
  New-Item -ItemType Directory -Path $profilePath -Force|Out-Null
  $flags|ConvertTo-Json|Set-Content -LiteralPath $companionFlagPath -Encoding UTF8
}
function Get-CompanionRegistry([string]$name){
  @(Get-ItemProperty -Path @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue|Where-Object {$_.DisplayName -and $_.DisplayName -match ('^'+[regex]::Escape($name)+'(?:\s|$)')})|Select-Object -First 1
}
function Get-Companion([string]$name){
  $spec=$companionCatalog[$name];$toolHome=[IO.Path]::GetFullPath((Join-Path $companionBase $name))
  $marker=Join-Path $toolHome 'current.json'
  if(Test-Path -LiteralPath $marker){
    $o=Get-Content -LiteralPath $marker -Raw|ConvertFrom-Json
    $exe=[IO.Path]::GetFullPath([string]$o.Exe)
    if(!$exe.StartsWith($toolHome+'\',[StringComparison]::OrdinalIgnoreCase) -or (Split-Path $exe -Leaf) -ne $spec.Exe){throw 'Ungueltige Zusatztool-Installationsdaten.'}
    if((Hash $exe) -eq $o.ExeHash -and $o.ExeHash){return [pscustomobject]@{Version=$o.Version;Exe=$exe;Managed=$true;Registered=$false;Marker=$marker}}
    throw "$name wurde ausserhalb des Managers veraendert. Bitte pruefen."
  }
  $reg=Get-CompanionRegistry $name
  $candidates=@()
  if($reg -and $reg.InstallLocation){$candidates+=Join-Path ([Environment]::ExpandEnvironmentVariables($reg.InstallLocation.Trim('"'))) $spec.Exe}
  foreach($dir in @($env:ProgramFiles,[Environment]::GetEnvironmentVariable('ProgramFiles(x86)'),(Join-Path $env:LOCALAPPDATA 'Programs'),$env:LOCALAPPDATA)|Where-Object {$_}){$candidates+=Join-Path (Join-Path $dir $name) $spec.Exe}
  $exe=$candidates|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf}|Select-Object -First 1
  if(!$exe -and $reg -and $reg.DisplayIcon){
    $icon=($reg.DisplayIcon -replace ',\s*\d+$','').Trim('"')
    if((Split-Path $icon -Leaf) -eq $spec.Exe -and (Test-Path -LiteralPath $icon -PathType Leaf)){$exe=$icon}
    elseif(Test-Path -LiteralPath $icon -PathType Leaf){$x=Join-Path (Split-Path $icon) $spec.Exe;if(Test-Path -LiteralPath $x){$exe=$x}}
  }
  if($exe -or $reg){return [pscustomobject]@{Version=if($reg.DisplayVersion){$reg.DisplayVersion}else{'vorhanden'};Exe=$exe;Managed=$false;Registered=[bool]$reg;Marker=''}}
  return $null
}
function Show-Companions{
  $flags=Get-CompanionFlags
  foreach($n in $companionCatalog.Keys){
    $c=Get-Companion $n
    if($c){Write-Host ("{0,-18} Vorhanden / OK" -f $n);Write-Host "$n Version: $($c.Version)"}else{Write-Host ("{0,-18} Fehlt / pruefen" -f $n)}
    $active=if($c -and $flags[$n]){'Vorhanden / OK'}else{'Aus'}
    Write-Host ("{0,-18} {1}" -f ('Active_'+$n),$active)
  }
}
function Require-CompanionClosed([string]$name){
  $processNames=if($name -eq 'EDCoPilot'){@('EDCoPilot','LaunchEDCoPilot','EDCoPilotGUI2')}else{@($name)}
  if(@(Get-Process -Name $processNames -ErrorAction SilentlyContinue).Count){throw "Bitte $name zuerst schliessen."}
}
function Get-CompanionPackage([string]$name){
  $d=$companionCatalog[$name]
  Get-Package $d.Asset "https://github.com/$($d.Repo)/releases/download/$($d.Tag)/$($d.Asset)" $d.Hash
}
function Install-Companion([string]$name,[bool]$force){
  $d=$companionCatalog[$name];$c=Get-Companion $name
  if($c -and !$force){
    if($c.Version -eq 'vorhanden'){Write-Host "$name bereits vorhanden; keine ungezielte Neuinstallation.";return}
    try{if([version]$c.Version -ge [version]$d.Version){Write-Host "$name bereits aktuell; kein Download.";return}}catch{Write-Host "$name bereits vorhanden; Versionsvergleich nicht eindeutig. Keine Neuinstallation.";return}
  }
  if($c -and $c.Version -ne 'vorhanden'){try{if([version]$c.Version -gt [version]$d.Version){Write-Host "$name ist neuer als das freigegebene Paket; kein Downgrade.";return}}catch{}}
  Require-CompanionClosed $name
  if($name -eq 'EDCoPilot'){
    Write-Host 'EDCoPilot meldet laut Anbieter beim Start Commander-Name und Clientversion sowie beim Beenden Nutzungsstatistik. Siehe https://www.razzafrag.com/'
    if(!$script:CopilotConsent -and !(Confirm-Manager 'EDCoPilot Nutzungsdaten (Commander-Name, Clientversion und Nutzungsstatistik) akzeptieren?')){Write-Host 'EDCoPilot uebersprungen.';return}
  }
  if($c -and !$c.Managed -and $d.Type -eq 'zip'){
    Write-Host "$name wurde extern installiert. Bitte ueber den Originalinstaller aktualisieren.";return
  }
  $package=Get-CompanionPackage $name
  if($d.Type -eq 'msi'){
    $args=@('/i',('"'+$package+'"'),'/norestart')
    if($force -and $c){$args+=@('REINSTALL=ALL','REINSTALLMODE=vomus')}
    $pr=Start-Process -FilePath 'msiexec.exe' -ArgumentList $args -Wait -PassThru -Verb RunAs -WindowStyle Normal
    if($pr.ExitCode -notin @(0,3010)){throw "$name Installation nicht abgeschlossen: $($pr.ExitCode)"}
    if(!(Get-Companion $name)){throw "$name Installation nicht bestaetigt."}
  }else{
    $toolHome=[IO.Path]::GetFullPath((Join-Path $companionBase $name))
    New-Item -ItemType Directory -Path $toolHome -Force|Out-Null
    $dest=Join-Path $toolHome ($d.Version+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
    New-Item -ItemType Directory -Path $dest|Out-Null; $dest=(Get-Item -LiteralPath $dest).FullName
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($package)
    try{
      foreach($e in $archive.Entries){
        $path=[IO.Path]::GetFullPath((Join-Path $dest $e.FullName))
        if(!$path.StartsWith($dest+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ungueltiger Archivpfad.'}
        if(!$e.Name){New-Item -ItemType Directory -Path $path -Force|Out-Null;continue}
        New-Item -ItemType Directory -Path (Split-Path $path) -Force|Out-Null
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$path,$false)
      }
    }finally{$archive.Dispose()}
    $rootExe=Join-Path $dest $d.Exe; $exe=if(Test-Path -LiteralPath $rootExe -PathType Leaf){@(Get-Item -LiteralPath $rootExe)}else{@(Get-ChildItem -LiteralPath $dest -Recurse -File -Filter $d.Exe)}
    if($exe.Count -ne 1){throw "$name EXE nicht eindeutig im Archiv gefunden."}
    $marker=Join-Path $toolHome 'current.json'
    if(Test-Path -LiteralPath $marker){Copy-Item -LiteralPath $marker -Destination ($marker+'.vor-'+[guid]::NewGuid().ToString('N'))}
    [pscustomobject]@{Version=$d.Version;Exe=$exe[0].FullName;ExeHash=(Hash $exe[0].FullName);Root=$dest}|ConvertTo-Json|Set-Content -LiteralPath $marker -Encoding UTF8
    if(!(Get-Companion $name)){throw "$name Installation nicht bestaetigt."}
  }
  Write-Host "$name installiert; Autostart ist separat aktivierbar."
}
function Invoke-CompanionAction([string]$mode,[string[]]$names,[switch]$alreadyConfirmed){
  if(!$names.Count){return}
  $flags=Get-CompanionFlags
  if($mode -in @('Enable','Disable','Uninstall')){
    Write-Host "Zusatztools: $mode / $($names -join ', ')."
    if($mode -eq 'Uninstall'){Write-Host 'Portable Zusatztools werden in eine Sicherung verschoben. Externe Installationen nur ueber eindeutige Windows-MSI-Deinstallation; sonst Windows-Einstellungen.'}
    else{Write-Host 'AN/AUS steuert den gemeinsamen Start mit Elite, nicht den Aufruf ausserhalb des Managers. Laufende Programme werden nicht zwangsweise beendet.'}
    if($mode -eq 'Enable' -and $names -contains 'EDCoPilot'){Write-Host 'EDCoPilot meldet laut Anbieter beim Start Commander-Name und Clientversion sowie beim Beenden Nutzungsstatistik. Siehe https://www.razzafrag.com/'}
    if(!$alreadyConfirmed -and !(Confirm-Manager ('Zusatztool-Aktion bestaetigen: '+$mode+' / '+($names -join ', ')))){return}
  }
  foreach($name in $names){
    switch($mode){
      'Enable' {
        $c=Get-Companion $name
        if(!$c -or !$c.Exe){throw "$name fehlt oder sein Startpfad ist unbekannt. Bitte zuerst installieren."}
        if($name -eq 'EDCoPilot'){Write-Host 'EDCoPilot kann beim Start Nutzungsdaten an den Entwickler senden. Siehe Anbieter-Webseite.'}
        $flags[$name]=$true;Save-CompanionFlags $flags
      }
      'Disable' {$flags[$name]=$false;Save-CompanionFlags $flags}
      'Uninstall' {
        $c=Get-Companion $name;if(!$c){continue};Require-CompanionClosed $name
        if($c.Managed){
          $marker=Get-Content -LiteralPath $c.Marker -Raw|ConvertFrom-Json
          $toolHome=[IO.Path]::GetFullPath((Join-Path $companionBase $name))
          $dir=[IO.Path]::GetFullPath([string]$marker.Root)
          if(!$dir.StartsWith($toolHome+'\',[StringComparison]::OrdinalIgnoreCase) -or !$c.Exe.StartsWith($dir+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Nicht eindeutiger Installationsordner.'}
          $backup=Join-Path $toolHome ('Entfernt-'+[guid]::NewGuid().ToString('N'))
          Move-Item -LiteralPath $dir -Destination $backup
          Move-Item -LiteralPath $c.Marker -Destination (Join-Path $backup 'install-backup.json')
          Write-Host "Dateien gesichert: $backup"
        }else{
          $reg=Get-CompanionRegistry $name
          if(!$reg -or $reg.PSChildName -notmatch '^\{[a-fA-F0-9-]{36}\}$'){Write-Host "$name wurde extern installiert. Bitte in Windows - Installierte Apps deinstallieren.";continue}
          $pr=Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/x',$reg.PSChildName,'/passive','/norestart') -Verb RunAs -WindowStyle Normal -Wait -PassThru
          if($pr.ExitCode -notin @(0,3010,1605)){throw "Deinstallation nicht bestaetigt: $($pr.ExitCode)"}
        }
        $flags[$name]=$false;Save-CompanionFlags $flags
      }
      'Install' {Install-Companion $name $false}
      'Reinstall' {Install-Companion $name $true}
      'Prepare' {$null=Get-CompanionPackage $name}
      'Updates' {
        try{$d=$companionCatalog[$name];$r=Invoke-RestMethod -Uri "https://api.github.com/repos/$($d.Repo)/releases/latest" -Headers @{'User-Agent'='Elite All-in-One'} -TimeoutSec 20;Write-Host "$name : Offiziell $($r.tag_name), geprueftes Paket $($d.Tag)."}catch{Write-Host "$name : Update-Quelle nicht erreichbar."}
      }
    }
  }
}
function Start-Companions {
  $flags=Get-CompanionFlags
  foreach($name in $companionCatalog.Keys){
    if(!$flags[$name]){continue}
    try{$c=Get-Companion $name
      if(!$c -or !$c.Exe){Write-Host "$name Autostart uebersprungen: Installation fehlt.";continue}
      $pn=if($name -eq 'EDCoPilot'){@('EDCoPilot','LaunchEDCoPilot','EDCoPilotGUI2')}else{@($name)}
      if(!@(Get-Process -Name $pn -ErrorAction SilentlyContinue).Count){Start-Process -FilePath $c.Exe -WorkingDirectory (Split-Path $c.Exe) -WindowStyle Normal;Write-Host "$name gestartet."}
    }catch{Write-Host "$name Start uebersprungen: $_" -ForegroundColor Yellow}
  }
}

