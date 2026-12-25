$ErrorActionPreference='Stop'
$package=Join-Path $PSScriptRoot '..\dist\Elite-All-in-One-Portable'
$exe=(Resolve-Path (Join-Path $package 'START.exe')).Path
$mt=Get-ChildItem -LiteralPath "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Filter mt.exe -File -Recurse | Where-Object FullName -like '*\x64\mt.exe' | Sort-Object FullName -Descending | Select-Object -First 1
if(!$mt){throw 'Windows SDK manifest tool missing'}
$temp=Join-Path $env:TEMP ('elite-manifest-'+[guid]::NewGuid().ToString('N')+'.xml')
try{
  & $mt.FullName "-inputresource:$exe;#1" "-out:$temp"
  if($LASTEXITCODE -ne 0){throw 'Could not extract embedded manifest'}
  [xml]$manifest=Get-Content -LiteralPath $temp -Raw
  $level=$manifest.SelectSingleNode("//*[local-name()='requestedExecutionLevel']")
  if($level.level -ne 'requireAdministrator' -or $level.uiAccess -ne 'false'){throw 'Expected normal elevation and no UI access escalation'}
  if(!(Test-Path (Join-Path $package 'System\READ-ME.txt'))){throw 'English guide missing'}
  if((Get-Content (Join-Path $package 'LIES-MICH.txt') -Raw) -match 'ENGLISH QUICK START / GUIDE'){throw 'German guide includes English section'}
  Write-Host 'PASS: embedded normal UAC elevation, separate language guides.'
}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
