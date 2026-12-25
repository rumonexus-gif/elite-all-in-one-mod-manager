# Optional live integration: download from the original developer, validate/extract
# the pinned archive, apply and restore in a disposable fake game directory.
$ErrorActionPreference='Stop'
$test=Join-Path $env:TEMP ('EliteStandalonePackage-'+[guid]::NewGuid().ToString('N'))
$root=Join-Path $test 'game';$profilePath=Join-Path $test 'profile'
New-Item -ItemType Directory -Path $root,$profilePath -Force|Out-Null
$dll=Join-Path $root 'd3d11.dll';$chain=Join-Path $root 'd3d11_edhm.dll';$cfg=Join-Path $test 'edup.ini'
$atmosHash='EFF3132EBD70C2B860EFA7F07FE5131F3E6746C7D355EF6C42A3CDF38E943488';$edupHash='unused'
function Hash([string]$p){if(Test-Path -LiteralPath $p -PathType Leaf){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash}else{''}}
function Assert($condition,$name){if(!$condition){throw "FAILED: $name"}}
function Copy-ProfileFile($from,$to,$expected){Assert ((Hash $from) -eq $expected) 'source digest';Copy-Item -LiteralPath $from -Destination $to -Force;Assert ((Hash $to) -eq $expected) 'target digest'}
function Test-ProfileLeaf($p){if(Test-Path -LiteralPath $p){Assert (Test-Path -LiteralPath $p -PathType Leaf) 'file path'}}
function Set-ProfileTarget($path,$src,$desired){if((Hash $path) -eq $desired){return};if($desired){Copy-ProfileFile $src $path $desired}elseif(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path -Force}}
function Require-Closed{}
function Get-Status{return [pscustomobject]@{EDHM=$true;EDUP=$false;Atmospheres=$false;Active_EDHM=$false;Active_EDUP=$false;Active_Atmospheres=$false}}
function Get-Package($name,$url,$expected){
  $file=Join-Path $test $name
  curl.exe --silent --show-error -L --fail --max-time 120 $url -o $file
  Assert ($LASTEXITCODE -eq 0 -and (Hash $file) -eq $expected) 'official download SHA256'
  return $file
}
. (Join-Path $PSScriptRoot '..\System\Mod-Standalone.ps1')
try {
  Ensure-StandalonePackage
  Assert ((Get-StandaloneEntries).Count -eq 1166) 'official manifest'
  Set-Content -LiteralPath (Join-Path $root 'd3dx.ini') -Value 'preserve this EDHM configuration' -Encoding ASCII
  $before=Hash (Join-Path $root 'd3dx.ini')
  Enable-Standalone $false
  Assert ((Hash $dll) -eq $atmosHash -and (Get-StandaloneState)) 'official DLL and profile'
  Assert ((Hash (Join-Path $root 'd3dx.ini')) -eq '32B69C2159D628E8A38ECB04330E5E3AD8565E59C264BC901DB80940FACFB074') 'official standalone configuration'
  Disable-Standalone
  Assert (!(Hash $dll) -and (Hash (Join-Path $root 'd3dx.ini')) -eq $before) 'original configuration restored'
  Write-Host 'PASS: original vendor package, installer and payload SHA256, 1166 file manifest, exact isolated overlay and restoration.'
}finally{Remove-Item -LiteralPath $test -Recurse -Force}
