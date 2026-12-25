$ErrorActionPreference='Stop'
$base=Join-Path $env:TEMP ('EliteDrift-'+[guid]::NewGuid().ToString('N'))
$oldLocal=$env:LOCALAPPDATA
$oldUser=$env:USERPROFILE
$env:LOCALAPPDATA=Join-Path $base 'local'
$env:USERPROFILE=Join-Path $base 'user'
$root=Join-Path $base 'elite-dangerous-odyssey-64'
New-Item -ItemType Directory -Path $root,$env:LOCALAPPDATA,$env:USERPROFILE | Out-Null
$src=Join-Path $PSScriptRoot '..\System'
$testSystem=Join-Path $base 'System'
Copy-Item -LiteralPath $src -Destination $testSystem -Recurse
function Write-File($p,$content){[IO.File]::WriteAllText($p,$content)}
function Digest($p){if(Test-Path -LiteralPath $p -PathType Leaf){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash}else{''}}
function Assert($cond,$msg){if(!$cond){throw "FAILED: $msg"}}
try{
  $dll=Join-Path $root 'd3d11.dll';$chain=Join-Path $root 'd3d11_edhm.dll'
  Write-File (Join-Path $root 'EliteDangerous64.exe') 'test fixture only'
  Write-File $dll 'test edup';Write-File $chain 'test edhm'
  $edupHash=Digest $dll;$edhmHash=Digest $chain
  $temp=Join-Path $base 'patch';Write-File $temp 'test patched edhm';$edhmPatchedHash=Digest $temp
  $key=[BitConverter]::ToString(([Security.Cryptography.SHA256]::Create()).ComputeHash([Text.Encoding]::UTF8.GetBytes($root.ToLowerInvariant()))).Replace('-','')
  $profile=Join-Path $env:LOCALAPPDATA "EliteAllInOne\Profiles\$key"
  $cacheName='Cache-0123456789abcdef0123456789abcdef';$cache=Join-Path $profile $cacheName
  New-Item -ItemType Directory -Path $cache -Force|Out-Null
  Copy-Item -LiteralPath $dll -Destination (Join-Path $cache 'edup.dll')
  Copy-Item -LiteralPath $chain -Destination (Join-Path $cache 'edhm.dll')
  $cfg=Join-Path $env:LOCALAPPDATA 'EDUP\elite-dangerous-odyssey-64-steam\edup.ini'
  New-Item -ItemType Directory -Path (Split-Path $cfg) -Force|Out-Null
  Write-File $cfg 'real_dll = d3d11_edhm.dll'
  $state=Join-Path $profile 'state.json';$pending=Join-Path $profile 'pending.json'
  @{Version=1;Root=$root;Cache=$cacheName;InstalledHM=$true;InstalledUP=$true;InstalledAtmos=$false;ActiveHM=$true;ActiveUP=$true;ActiveAtmos=$false;HMHash=$edhmHash;IniHash='';HasVR=$false;PrimaryHash=$edupHash;ChainHash=$edhmHash;VRHash=''}|ConvertTo-Json|Set-Content -LiteralPath $state -Encoding UTF8
  # The entry point is unchanged except for substituting fixture digests in a disposable copy.
  $entry=Join-Path $testSystem 'Elite-All-in-One.ps1'
  $content=Get-Content -LiteralPath $entry -Raw
  # Literal variable name matching with escaped regex is easier via direct known digests.
  $content=$content.Replace('C229E1D93A751C58381A2AB424FB4F12D81772410BC33661EC8501806955DE3C',$edhmHash).Replace('AAE476B251C8FFF051DC0BB83CCD4B20A398D875E44BA75EA2DBB1EB21007250',$edhmPatchedHash).Replace('DE023936B7681391DC765F275DA1417816FC1C5DA821561450C92D49FFF28596',$edupHash)
  Set-Content -LiteralPath $entry -Value $content -Encoding UTF8
  $exe=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
  function Run($mode,$answer=''){ $answer | & $exe -NoProfile -File $entry -GamePath $root -Store Steam -Mode $mode -Gui | Out-String }
  $out=Run Check;Assert ($LASTEXITCODE -eq 0 -and $out -notmatch 'Profile_Conflict') 'unchanged check'
  Copy-Item -LiteralPath $temp -Destination $chain -Force
  $before=Digest $chain
  $out=Run Check;Assert ($LASTEXITCODE -eq 0 -and $out -match 'Profile_Conflict True' -and $out -match 'Bekannte Originaldatei' -and (Digest $chain) -eq $before) 'known drift check read only'
  $out=Run Apply NEIN;Assert ($LASTEXITCODE -eq 0 -and $out -match 'abgebrochen' -and (Digest $chain) -eq $before) 'decline no writes'
  Write-File $chain 'unknown external DLL'
  $unknown=Digest $chain
  $out=Run Check;Assert ($LASTEXITCODE -eq 0 -and $out -match 'Unbekannte Datei' -and (Digest $chain) -eq $unknown) 'unknown check read only'
  $out=Run Apply JA;Assert ($LASTEXITCODE -eq 0 -and (Digest $chain) -eq $edhmHash -and $out -match 'repariert') "explicit repair: $out"
  $backups=@(Get-ChildItem -LiteralPath $profile -Filter '0.bak' -Recurse -File)
  Assert (@($backups|Where-Object {(Digest $_.FullName) -eq $unknown}).Count -eq 1) 'unknown DLL retained and verified'
  # Missing loader is repaired only after confirmation, without guessing a DLL.
  Remove-Item -LiteralPath $chain
  $out=Run Check;Assert ($LASTEXITCODE -eq 0 -and $out -match 'Datei fehlt' -and !(Test-Path -LiteralPath $chain)) 'missing DLL no-write check'
  $out=Run Apply JA;Assert ($LASTEXITCODE -eq 0 -and (Digest $chain) -eq $edhmHash) 'missing DLL repair'
  # Inject a failure after the first write and verify both external files are restored.
  $atmosHash='fake-atmos'
  $ini=Join-Path $root 'atmos.ini'
  function Hash([string]$p){Digest $p}
  function Read-ChainValue([string]$p){if(Test-Path -LiteralPath $p){(Get-Content -LiteralPath $p -Raw).Split('=')[1].Trim()}else{''}}
  function Require-Closed{}
  function Confirm-Manager($question){return $true}
  . (Join-Path $testSystem 'Mod-Activation.ps1')
  Write-File $dll 'external primary';Write-File $chain 'external chain'
  $primaryBefore=Digest $dll;$chainBefore=Digest $chain
  $originalSetter=${function:Set-ProfileTarget}
  $script:injected=$false
  function Set-ProfileTarget([string]$path,[string]$src,[string]$hashValue){
    if(!$script:injected -and $path -eq $chain -and $hashValue -eq $edhmHash){$script:injected=$true;throw 'injected failure'}
    & $originalSetter $path $src $hashValue
  }
  try{Repair-ProfileDllDrift;throw 'Expected injected failure'}catch{Assert ($_.Exception.Message -eq 'injected failure') 'expected injected failure'}
  Assert ((Digest $dll) -eq $primaryBefore -and (Digest $chain) -eq $chainBefore -and !(Test-Path -LiteralPath $pending)) 'rollback restored both external files'
  Assert (@(Get-ChildItem -LiteralPath $profile -Filter 'rolled-back.json' -Recurse -File).Count -gt 0) 'rollback journal preserved'
  Write-File $pending 'interrupted'
  $out=Run Check;Assert ($LASTEXITCODE -ne 0 -and $out -match 'abgebrochene Profil-Aenderung') 'pending safety guard'
  Write-Host 'PASS: actual Check/Apply; known/unknown/missing drift, decline, verified repair, rollback, pending journal.'
  # The final native child intentionally exited 1. GitHub's PowerShell wrapper
  # propagates LASTEXITCODE, so reset it only after asserting the expected failure.
  $global:LASTEXITCODE=0
}finally{
  $env:LOCALAPPDATA=$oldLocal;$env:USERPROFILE=$oldUser
  # Keep the isolated fixture for diagnostics; no live game was touched.
}
