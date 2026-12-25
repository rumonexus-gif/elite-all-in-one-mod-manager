$ErrorActionPreference='Stop'
$root=Join-Path $env:TEMP ('EliteStandalone-'+[guid]::NewGuid().ToString('N'))
$profilePath=Join-Path $root 'profiles';New-Item -ItemType Directory -Path $profilePath -Force|Out-Null
$dll=Join-Path $root 'd3d11.dll';$chain=Join-Path $root 'd3d11_edhm.dll';$cfg=Join-Path $root 'edup.ini'
$atmosHash='atmos';$edupHash='edup'
$companionCatalog=[ordered]@{}
function Get-CompanionFlags{return @{}}
. (Join-Path $PSScriptRoot '..\System\Mod-Standalone.ps1')
function Assert($condition,$name){if(!$condition){throw "FAILED: $name"}}
function Reset-Test{
  $script:installed=@{EDHM=$true;EDUP=$true;Atmospheres=$true;Active_EDHM=$true;Active_EDUP=$true;Active_Atmospheres=$true}
  $script:state=$null;$script:cached=$false;$script:confirmed=$true;$script:removal=@();$script:applied=@();$script:restore=0
}
function Test-ExternalStandalone{return $false}
function Get-StandaloneState{return $script:state}
function Test-StandaloneInstalled{return $script:cached}
function Get-Status{return [pscustomobject]$script:installed.Clone()}
function Get-Activation{[pscustomobject]@{EDHM=$script:installed.Active_EDHM;EDUP=$script:installed.Active_EDUP;Atmospheres=$script:installed.Active_Atmospheres}}
function Confirm-Manager($question){return $script:confirmed}
function Ensure-StandalonePackage{$script:cached=$true}
function Require-Closed{}
function Show-Status{return Get-ManagerStatus}
function Set-ModActivation([bool]$enable,[string[]]$names,[switch]$exact,[switch]$alreadyConfirmed){
  foreach($n in 'EDHM','EDUP','Atmospheres'){$script:installed["Active_$n"]=$n -in $names}
}
function Invoke-DesiredProfile([string[]]$graphics,[string[]]$extras,[switch]$alreadyConfirmed){
  $script:applied=@($graphics)
  Set-ModActivation $true $graphics -exact -alreadyConfirmed
}
function Enable-Standalone([bool]$withUP){
  Assert (!$script:installed.Active_EDHM -and !$script:installed.Active_Atmospheres) 'base Atmospheres / EDHM disabled'
  $script:state=[pscustomobject]@{BaseStatus=(Get-Status);WithUP=$withUP}
}
function Disable-Standalone{$script:state=$null;$script:restore++}
function Invoke-SelectedUninstall([string[]]$graphics,[string[]]$extras,[switch]$alreadyConfirmed){
  $script:removal=@($graphics)
  foreach($n in $graphics){$script:installed[$n]=$false;$script:installed["Active_$n"]=$false}
}
try{
  Reset-Test
  Invoke-ManagerProfile @('Atmospheres') @()
  Assert ($script:cached -and $script:state -and !$script:state.WithUP -and !(Get-ManagerStatus).Active_EDHM -and (Get-ManagerStatus).Active_Atmospheres) 'standalone selected alone'
  Assert ($script:installed.EDHM -and $script:installed.Atmospheres -and $script:installed.EDUP) 'no unselected mods removed'
  Invoke-ManagerProfile @('Atmospheres') @()
  Assert ($script:restore -eq 0) 'unchanged standalone profile is untouched'
  Invoke-ManagerProfile @('EDUP','Atmospheres') @()
  Assert ($script:state.WithUP -and $script:installed.Active_EDUP -and !$script:installed.Active_EDHM) 'standalone with EDUP, no EDHM'
  Invoke-ManagerProfile @('EDHM','Atmospheres') @()
  Assert (!$script:state -and $script:installed.Active_EDHM -and $script:installed.Active_Atmospheres) 'return to EDHM-compatible variant'
  Reset-Test;$script:confirmed=$false
  Invoke-ManagerProfile @('Atmospheres') @()
  Assert (!$script:state -and !$script:cached -and $script:installed.Active_EDHM) 'cancel selection has no changes'
  Reset-Test
  Invoke-ManagerUninstall @('EDHM') @()
  Assert ('EDHM' -in $script:removal -and 'Atmospheres' -in $script:removal -and $script:cached -and $script:state -and (Get-ManagerStatus).Active_Atmospheres -and !(Get-ManagerStatus).EDHM) 'explicit migration on uninstall EDHM only'
  Reset-Test;$script:installed.Active_Atmospheres=$false
  Invoke-ManagerUninstall @('EDHM','EDUP') @()
  Assert ($script:cached -and !$script:state -and (Get-ManagerStatus).Atmospheres -and !(Get-ManagerStatus).Active_Atmospheres -and !(Get-ManagerStatus).EDHM) 'inactive Atmospheres preserved standalone when EDHM removed'
  Reset-Test;$script:confirmed=$false
  Invoke-ManagerUninstall @('EDHM') @()
  Assert (!$script:cached -and !$script:removal.Count -and $script:installed.EDHM) 'migration cancellation changes nothing'
  Write-Host 'PASS: standalone-only, standalone with EDUP, variant switch, uninstall migration and cancellation.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
