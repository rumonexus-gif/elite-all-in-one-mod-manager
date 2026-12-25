$ErrorActionPreference='Stop'
$test=Join-Path $env:TEMP ('EliteStandaloneFiles-'+[guid]::NewGuid().ToString('N'))
$root=Join-Path $test 'game';$profilePath=Join-Path $test 'profile'
New-Item -ItemType Directory -Path $root,$profilePath -Force|Out-Null
$dll=Join-Path $root 'd3d11.dll';$chain=Join-Path $root 'd3d11_edhm.dll';$cfg=Join-Path $test 'edup.ini'
function Hash([string]$p){if(Test-Path -LiteralPath $p -PathType Leaf){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash}else{''}}
function Assert($condition,$name){if(!$condition){throw "FAILED: $name"}}
function Copy-ProfileFile($from,$to,$expected){Assert ((Hash $from) -eq $expected) 'source digest';Copy-Item -LiteralPath $from -Destination $to -Force;Assert ((Hash $to) -eq $expected) 'target digest'}
function Test-ProfileLeaf($p){if(Test-Path -LiteralPath $p){Assert (Test-Path -LiteralPath $p -PathType Leaf) 'file path'}}
function Set-ProfileTarget($path,$src,$desired){if((Hash $path) -eq $desired){return};if($desired){Copy-ProfileFile $src $path $desired}elseif(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path -Force}}
function Set-ProfileChain($path,$value){Set-Content -LiteralPath $path -Value "real_dll = $value" -Encoding ASCII}
function Require-Closed{}
function Get-Status{return [pscustomobject]@{EDHM=$true;EDUP=$script:up;Atmospheres=$false;Active_EDHM=$false;Active_EDUP=$script:up;Active_Atmospheres=$false}}
. (Join-Path $PSScriptRoot '..\System\Mod-Standalone.ps1')
function Ensure-StandalonePackage{}
function Get-StandaloneEntries {
  foreach($f in Get-ChildItem -LiteralPath (Join-Path $standaloneDir 'game') -File -Recurse){
    [pscustomobject]@{Relative=$f.FullName.Substring($standaloneDir.Length+1).Replace('\','/');Hash=(Hash $f.FullName)}
  }
}
try {
  New-Item -ItemType Directory -Path (Join-Path $standaloneDir 'game\shaders') -Force|Out-Null
  Set-Content -LiteralPath (Join-Path $standaloneDir 'game\d3d11.dll') -Value 'standalone DLL' -Encoding ASCII
  $atmosHash=Hash (Join-Path $standaloneDir 'game\d3d11.dll')
  Set-Content -LiteralPath (Join-Path $standaloneDir 'game\d3dx.ini') -Value 'standalone config' -Encoding ASCII
  Set-Content -LiteralPath (Join-Path $standaloneDir 'game\d3dx_user.ini') -Value 'standalone settings' -Encoding ASCII
  Set-Content -LiteralPath (Join-Path $standaloneDir 'game\shaders\weather.bin') -Value 'weather' -Encoding ASCII
  Set-Content -LiteralPath (Join-Path $root 'd3dx.ini') -Value 'EDHM config' -Encoding ASCII
  Set-Content -LiteralPath (Join-Path $root 'd3dx_user.ini') -Value 'EDHM preferences' -Encoding ASCII
  $before=Hash (Join-Path $root 'd3dx.ini');$beforeUser=Hash (Join-Path $root 'd3dx_user.ini')
  $script:up=$false
  Enable-Standalone $false
  Write-Host ('Check: primary '+(Hash $dll)+' expected '+$atmosHash+' state '+(Test-Path -LiteralPath $standaloneState))
  Get-StandaloneEntries|Format-Table -AutoSize|Out-Host
  Get-Content -LiteralPath $standaloneState|Out-Host
  Assert ((Hash $dll) -eq $atmosHash -and (Get-StandaloneState)) 'Standalone placed in primary slot'
  Assert ((Hash (Join-Path $root 'd3dx.ini')) -ne $before) 'standalone config used'
  Set-Content -LiteralPath (Join-Path $root 'd3dx_user.ini') -Value 'user changed standalone' -Encoding ASCII
  Disable-Standalone
  Assert (!(Hash $dll) -and (Hash (Join-Path $root 'd3dx.ini')) -eq $before -and (Hash (Join-Path $root 'd3dx_user.ini')) -eq $beforeUser) 'original EDHM files restored'
  Assert (!(Hash (Join-Path $root 'shaders\weather.bin')) -and (Test-Path -LiteralPath (Join-Path $profilePath 'Standalone-user-settings.ini'))) 'standalone resources removed and preferences saved'
  Set-Content -LiteralPath $dll -Value 'EDUP original' -Encoding ASCII
  $edupHash=Hash $dll;$script:up=$true
  Set-Content -LiteralPath $cfg -Value 'real_dll = none' -Encoding ASCII
  $cfgBefore=Hash $cfg
  Enable-Standalone $true
  Assert ((Hash $dll) -eq $edupHash -and (Hash $chain) -eq $atmosHash) 'EDUP primary protected, standalone chained'
  Assert ((Get-Content -LiteralPath (Join-Path $root 'd3dx_user.ini')) -eq 'user changed standalone') 'standalone preferences reused'
  Disable-Standalone
  Assert ((Hash $dll) -eq $edupHash -and !(Hash $chain) -and (Hash $cfg) -eq $cfgBefore) 'EDUP original restored'
  New-Item -ItemType Directory -Path (Join-Path $root 'shaders') -Force|Out-Null
  Set-Content -LiteralPath (Join-Path $root 'shaders\weather.bin') -Value 'unknown mod file' -Encoding ASCII
  $unknown=Hash (Join-Path $root 'shaders\weather.bin')
  try{Enable-Standalone $true;throw 'Expected refusal'}catch{Assert ($_.Exception.Message -like 'Andere Grafikdatei vorhanden*') 'unknown file refused'}
  Assert ((Hash (Join-Path $root 'shaders\weather.bin')) -eq $unknown -and (Hash $cfg) -eq $cfgBefore -and !(Get-StandaloneState)) 'conflict preflight preserves data'
  Write-Host 'PASS: standalone primary, EDUP chain, exact rollback, retained settings, conflict refusal.'
}finally{Remove-Item -LiteralPath $test -Recurse -Force}
