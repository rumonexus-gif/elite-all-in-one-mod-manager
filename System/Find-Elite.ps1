# Find Elite Dangerous Odyssey using installed launchers and known game paths.
function Get-ValidEliteFolder([string]$Path) {
  if([string]::IsNullOrWhiteSpace($Path)){return $null}
  $Path=[Environment]::ExpandEnvironmentVariables($Path.Trim('"'))
  try{
    if(Test-Path -LiteralPath $Path -PathType Leaf){if((Split-Path $Path -Leaf) -ieq 'EliteDangerous64.exe'){$Path=Split-Path $Path}else{return $null}}
    foreach($p in @($Path,(Join-Path $Path 'Products\elite-dangerous-odyssey-64'),(Join-Path $Path 'elite-dangerous-odyssey-64'))){
      if((Split-Path $p -Leaf) -ieq 'elite-dangerous-odyssey-64' -and (Test-Path -LiteralPath (Join-Path $p 'EliteDangerous64.exe') -PathType Leaf)){return (Resolve-Path -LiteralPath $p).Path.TrimEnd('\')}
    }
  }catch{}
  return $null
}
function Resolve-EliteInstall([string]$GamePath='', [string]$Store=''){
  $found=[ordered]@{}
  function AddCandidate([string]$p,[string]$source,[string]$vendor){
    $valid=Get-ValidEliteFolder $p
    if(!$valid){return}
    if($valid -match '(?i)[\\/]steamapps[\\/]'){$vendor='Steam'}
    if(!$vendor){$vendor='Frontier'}
    if(!$found.Contains($valid)){$found[$valid]=[pscustomobject]@{Path=$valid;Store=$vendor;Source=$source}}
    elseif($vendor -eq 'Steam' -or ($vendor -eq 'Epic Games' -and $found[$valid].Store -eq 'Frontier')){$found[$valid].Store=$vendor}
  }
  if($GamePath){
    AddCandidate $GamePath 'Explizite Auswahl' $Store
    if($found.Count -ne 1){throw 'Der angegebene Pfad enthaelt keine gueltige Odyssey-Installation.'}
    return @($found.Values)[0]
  }
  foreach($p in Get-Process -Name 'EliteDangerous64' -ErrorAction SilentlyContinue){if($p.Path){AddCandidate $p.Path 'Laufendes Spiel' ''}}
  # Steam library folders, including nonstandard drives.
  $steamRoots=@()
  $pf86=[Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
  foreach($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')){
    try{$r=Get-ItemProperty -LiteralPath $key -ErrorAction Stop; $steamRoots+=@($r.SteamPath,$r.InstallPath)|Where-Object {$_}}catch{}
  }
  if($pf86){$steamRoots+=Join-Path $pf86 'Steam'}
  if($env:ProgramFiles){$steamRoots+=Join-Path $env:ProgramFiles 'Steam'}
  foreach($d in Get-PSDrive -PSProvider FileSystem){foreach($n in @('Steam','SteamLibrary','Games\Steam','Games\SteamLibrary','Programme\Steam','Program Files (x86)\Steam','Program Files\Steam')){$steamRoots+=Join-Path $d.Root $n};$steamRoots+=$d.Root}
  foreach($sr in $steamRoots|Where-Object {$_}|Sort-Object -Unique){
    $libraries=@($sr)
    $vdf=Join-Path $sr 'steamapps\libraryfolders.vdf'
    if(Test-Path -LiteralPath $vdf -PathType Leaf){
      $vdfText=Get-Content -LiteralPath $vdf -Raw
      foreach($m in [regex]::Matches($vdfText,'(?im)^\s*"path"\s+"([^"]+)"')){$libraries+=$m.Groups[1].Value.Replace('\\','\')}
      foreach($m in [regex]::Matches($vdfText,'(?im)^\s*"\d+"\s+"([^"]+)"')){$libraries+=$m.Groups[1].Value.Replace('\\','\')}
    }
    foreach($lib in $libraries|Sort-Object -Unique){
      $apps=Join-Path $lib 'steamapps'
      $manifest=Join-Path $apps 'appmanifest_359320.acf'
      $names=@('Elite Dangerous')
      if(Test-Path -LiteralPath $manifest -PathType Leaf){$m=[regex]::Match((Get-Content -LiteralPath $manifest -Raw),'(?im)^\s*"installdir"\s+"([^"]+)"');if($m.Success){$names+=$m.Groups[1].Value}}
      foreach($n in $names|Sort-Object -Unique){AddCandidate (Join-Path $apps "common\$n") 'Steam-Bibliothek' 'Steam'}
    }
  }
  # Epic app manifests; only Elite-specific entries.
  $epicDir=Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
  foreach($f in Get-ChildItem -LiteralPath $epicDir -Filter '*.item' -File -ErrorAction SilentlyContinue){
    try{$m=Get-Content -LiteralPath $f.FullName -Raw|ConvertFrom-Json;if($m.DisplayName -match 'Elite Dangerous' -or $m.InstallLocation -match 'Elite.?Dangerous'){AddCandidate $m.InstallLocation 'Epic-Manifest' 'Epic Games'}}catch{}
  }
  # Known Frontier install directories and existing EDHM UI settings.
  foreach($base in @($env:LOCALAPPDATA,$env:ProgramFiles,$pf86,$env:ProgramData)){
    if(!$base){continue};foreach($n in @('Frontier_Developments\Products','Frontier Developments\Elite Dangerous','Frontier\EDLaunch','Frontier\Elite Dangerous','Elite Dangerous','Epic Games\EliteDangerous')){AddCandidate (Join-Path $base $n) 'Standard-Spielordner' ''}
  }
  $settings=Join-Path $env:USERPROFILE 'EDHM_UI\Settings.json'
  if(Test-Path -LiteralPath $settings){
    try{$s=Get-Content -LiteralPath $settings -Raw|ConvertFrom-Json;foreach($instance in $s.GameInstances){foreach($g in $instance.games){if($g.path){AddCandidate $g.path 'EDHM-UI-Konfiguration' $instance.instance}}}}catch{}
  }
  # The Atmospheres installer remembers the selected Odyssey directory.
  $atmosRoot=Join-Path $env:LOCALAPPDATA 'ED Atmospheres EDHM'
  foreach($d in Get-ChildItem -LiteralPath $atmosRoot -Directory -ErrorAction SilentlyContinue){$g=Join-Path $d.FullName 'Program\helper\game.txt';if(Test-Path -LiteralPath $g){AddCandidate ((Get-Content -LiteralPath $g -Raw).Trim()) 'Atmospheres-Konfiguration' ''}}
  foreach($d in Get-PSDrive -PSProvider FileSystem){
    foreach($n in @('Elite Dangerous','EliteDangerous','EDLaunch','Frontier\EDLaunch','Games\Elite Dangerous','Games\EliteDangerous','Games\EDLaunch','Games\Frontier\EDLaunch','Epic Games\EliteDangerous','Epic Games\Elite Dangerous','Products')){AddCandidate (Join-Path $d.Root $n) 'Zusaetzlicher Spielordner' ''}
  }
  if($found.Count -eq 1){return @($found.Values)[0]}
  if($found.Count -gt 1){
    $list=@($found.Values)
    Write-Host 'Mehrere Odyssey-Installationen gefunden:'
    for($i=0;$i -lt $list.Count;$i++){Write-Host "$($i+1): $($list[$i].Store) / $($list[$i].Path)"}
    $choice=Read-Host 'Nummer der gewuenschten Installation';$j=0
    if(![int]::TryParse($choice,[ref]$j) -or $j -lt 1 -or $j -gt $list.Count){throw 'Keine gueltige Auswahl.'}
    return $list[$j-1]
  }
  Write-Host 'Keine registrierte Odyssey-Installation gefunden. Waehle den Ordner mit EliteDangerous64.exe.'
  $manual=Read-Host 'Spielordner oder Pfad zur EXE'
  AddCandidate $manual 'Manuelle Auswahl' ''
  if($found.Count -ne 1){throw 'Odyssey-Installation nicht gefunden. Bitte den Products\elite-dangerous-odyssey-64 Ordner angeben.'}
  return @($found.Values)[0]
}
function Get-EDUPConfig([string]$Store){
  $tag=switch($Store){'Steam'{'steam'} 'Epic Games'{'epic'}default{'frontier'}}
  $base=Join-Path $env:LOCALAPPDATA 'EDUP'
  $expected=Join-Path $base "elite-dangerous-odyssey-64-$tag\edup.ini"
  if(Test-Path -LiteralPath $expected){return $expected}
  $generic=Join-Path $base 'elite-dangerous-odyssey-64\edup.ini'
  if(Test-Path -LiteralPath $generic){return $generic}
  return $expected
}

