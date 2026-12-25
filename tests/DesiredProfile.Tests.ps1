$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\System\Mod-Apply.ps1')
$companionCatalog=[ordered]@{EDCoPilot=@{};SrvSurvey=@{};EDDiscovery=@{}}
$all=@('EDHM','EDUP','Atmospheres')
function Reset-Test{
  $script:installed=@{EDHM=$true;EDUP=$true;Atmospheres=$true}
  $script:active=@{EDHM=$true;EDUP=$true;Atmospheres=$true}
  $script:toolFlags=@{EDCoPilot=$false;SrvSurvey=$true;EDDiscovery=$false}
  $script:tools=@('SrvSurvey')
  $script:installs=0;$script:switches=0;$script:approved=$true;$script:profile=$false;$script:failInstall=$false
}
function Confirm-Manager($question){return $script:approved}
function Get-Status{return [pscustomobject]$script:installed}
function Get-Activation{return [pscustomobject]$script:active}
function Get-CompanionFlags{return $script:toolFlags.Clone()}
function Get-Companion($name){if($name -in $script:tools){return [pscustomobject]@{Exe='mock.exe'}}}
function Save-CompanionFlags($flags){$script:toolFlags=$flags}
function Is-SelectedComplete($s){return (!$wantEDHM -or $s.EDHM) -and (!$wantEDUP -or $s.EDUP) -and (!$wantAtmos -or $s.Atmospheres)}
function Read-Profile{return $script:profile}
function Require-Closed{}
function Show-Status{return (Get-Status)}
function Install-SelectedGraphics($mode,$names){
  $script:installs++
  if($script:failInstall){throw 'Mock install failure'}
  foreach($n in $names){$script:installed[$n]=$true}
}
function Install-Companion($name,$force){if($name -notin $script:tools){$script:tools+=@($name)}}
function Set-ModActivation([bool]$enable,[string[]]$names,[switch]$exact,[switch]$alreadyConfirmed){
  if(!$exact -or !$alreadyConfirmed){throw 'Expected exact profile and prior confirmation'}
  $script:switches++
  foreach($n in $all){$script:active[$n]=$n -in $names}
  if($script:active.Atmospheres -and !$script:active.EDHM){throw 'Invalid dependency'}
}
function Assert($condition,$name){if(!$condition){throw "FAILED: $name"}}
$cases=@(
  @{Select=@();Expected=@()},
  @{Select=@('EDHM');Expected=@('EDHM')},
  @{Select=@('EDUP');Expected=@('EDUP')},
  @{Select=@('EDHM','EDUP');Expected=@('EDHM','EDUP')},
  @{Select=@('Atmospheres');Expected=@('EDHM','Atmospheres')},
  @{Select=@('EDUP','Atmospheres');Expected=@('EDHM','EDUP','Atmospheres')}
)
foreach($case in $cases){
  Reset-Test
  Invoke-DesiredProfile $case.Select @()
  foreach($n in $all){Assert ($script:active[$n] -eq ($n -in $case.Expected)) "activation $n"}
  Assert ($script:installs -eq 0) 'never reinstall intact modules'
  Assert ($script:installed.Values -notcontains $false) 'unchecked stays installed'
  Assert (!$script:toolFlags.SrvSurvey) 'unchecked companion autostart off'
}
Reset-Test;Invoke-DesiredProfile @('EDUP') @('EDDiscovery')
Assert ($script:toolFlags.EDDiscovery -and !$script:toolFlags.SrvSurvey) 'companion desired state'
Reset-Test;$script:approved=$false;Invoke-DesiredProfile @() @()
Assert ($script:switches -eq 0 -and $script:installs -eq 0 -and $script:toolFlags.SrvSurvey) 'cancel has no side effects'
Reset-Test;$script:installed.Atmospheres=$false;$script:active.Atmospheres=$false;$script:active.EDUP=$false;$script:profile=$true
Invoke-DesiredProfile @('Atmospheres') @()
Assert ($script:installs -eq 1 -and $script:switches -eq 2 -and $script:active.EDHM -and $script:active.Atmospheres -and !$script:active.EDUP) 'install then exact mixed state'
Reset-Test;$script:installed.Atmospheres=$false;$script:active.Atmospheres=$false;$script:active.EDUP=$false;$script:profile=$true;$script:failInstall=$true
try{Invoke-DesiredProfile @('Atmospheres') @();throw 'Expected failure'}catch{Assert ($_.Exception.Message -eq 'Mock install failure') 'expected install failure'}
Assert ($script:active.EDHM -and !$script:active.Atmospheres -and !$script:active.EDUP) 'restore prior profile on failed install'
Write-Host 'PASS: 6 desired graphics combinations, companion flags, cancellation, install and rollback orchestration.'
function Remove-SelectedMods([string[]]$names,[switch]$alreadyConfirmed){
  Assert $alreadyConfirmed 'uninstall confirmed'
  foreach($n in $names){$script:installed[$n]=$false;$script:active[$n]=$false}
}
function Invoke-CompanionAction($mode,$names,[switch]$alreadyConfirmed){Assert $alreadyConfirmed 'companion uninstall confirmed';foreach($n in $names){$script:tools=@($script:tools|Where-Object {$_ -ne $n})}}
Reset-Test
Invoke-SelectedUninstall @('EDUP') @()
Assert (!$script:installed.EDUP -and $script:installed.EDHM -and $script:installed.Atmospheres) 'uninstall selected only'
Reset-Test
try{Invoke-SelectedUninstall @('EDHM') @();throw 'Expected dependency rejection'}catch{Assert ($_.Exception.Message -like 'Atmospheres braucht EDHM*') 'dependency rejection'}
Assert ($script:installed.Values -notcontains $false) 'dependency rejection changes nothing'
Reset-Test;$script:approved=$false
Invoke-SelectedUninstall @('EDUP') @('SrvSurvey')
Assert ($script:installed.Values -notcontains $false -and 'SrvSurvey' -in $script:tools) 'uninstall cancelled'
Write-Host 'PASS: selected-only uninstall, dependency guard and cancellation.'
