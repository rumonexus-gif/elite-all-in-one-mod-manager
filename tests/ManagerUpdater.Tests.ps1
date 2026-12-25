$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$package=Join-Path $PSScriptRoot '..\dist\Elite-All-in-One-Portable'
[void][Reflection.Assembly]::LoadFrom((Join-Path $package 'START.exe'))
function Assert($condition,$name){if(!$condition){throw "FAILED: $name"}}
$test=Join-Path ([IO.Path]::GetTempPath()) ('EliteUpdaterTest-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $test|Out-Null
$portable=Join-Path $test 'Elite-All-in-One-Portable'
Copy-Item -LiteralPath $package -Destination $portable -Recurse
$zip=Join-Path $test 'package.zip'
$archive=[IO.Compression.ZipFile]::Open($zip,[IO.Compression.ZipArchiveMode]::Create)
try{
 Get-ChildItem -LiteralPath $portable -Recurse -File | ForEach-Object {
  $relative=$_.FullName.Substring($portable.Length+1).Replace('\','/')
  [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$_.FullName,('Elite-All-in-One-Portable/'+$relative))
 }
}finally{$archive.Dispose()}
$hash=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
$size=(Get-Item -LiteralPath $zip).Length
$manifest="version=2.6.1.0`nfile=Elite-All-in-One-ModManager-v2.6.1.zip`ntag=v2.6.1`nsha256=$hash`nsize=$size`n"
$m=[EliteAllInOne.ManagerUpdater]::Parse($manifest)
Assert ($m.Version.ToString() -eq '2.6.1.0') 'manifest'
try{[EliteAllInOne.ManagerUpdater]::Parse($manifest.Replace('v2.6.1.zip','../../evil.zip'));throw 'Expected rejected filename'}catch{Assert ($_.Exception.Message -like '*does not match version*') 'unsafe filename rejected'}
$source=Join-Path $test 'staged'
$names=[EliteAllInOne.ManagerUpdater]::ExtractVerified($zip,$source,$m)
Assert ($names.Contains('START.exe') -and $names.Contains('System/ManagerUpdater.cs')) 'extraction'
$target=Join-Path $test 'existing'
Copy-Item -LiteralPath $portable -Destination $target -Recurse
$settings=Join-Path $target 'System\Backups\UserSetting.txt'
New-Item -ItemType Directory -Path (Split-Path $settings)|Out-Null
Set-Content -LiteralPath $settings -Value 'user retained'
Set-Content -LiteralPath (Join-Path $target 'LIES-MICH.txt') -Value 'old readme'
$backup=[EliteAllInOne.ManagerUpdater]::ApplyFiles($target,$source,$names)
Assert ((Get-Content -LiteralPath $settings) -eq 'user retained') 'preserve backups'
Assert ((Get-Content -LiteralPath (Join-Path $backup 'LIES-MICH.txt')) -eq 'old readme') 'backup original'
Assert ((Get-FileHash -LiteralPath (Join-Path $target 'START.exe')).Hash -eq (Get-FileHash -LiteralPath (Join-Path $source 'START.exe')).Hash) 'new executable copied'
# Verify a failure after at least one replaced file restores the old files.
$rollback=Join-Path $test 'rollback'
Copy-Item -LiteralPath $portable -Destination $rollback -Recurse
$first=$names[0].Replace('/','\');$second=$names[1].Replace('/','\')
$p1=Join-Path $rollback $first;$p2=Join-Path $rollback $second
Set-Content -LiteralPath $p1 -Value 'original sentinel'
$lock=[IO.File]::Open($p2,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try {
  $failed=$false;try{[EliteAllInOne.ManagerUpdater]::ApplyFiles($rollback,$source,$names)|Out-Null}catch{$failed=$true}
  Assert $failed 'locked file rejected'
  Assert ((Get-Content -LiteralPath $p1) -eq 'original sentinel') 'rollback restored previous file'
}finally{$lock.Dispose()}
# Untrusted ZIP path with a matching digest still may not escape staging.
$bad=Join-Path $test 'bad.zip'
$z=[IO.Compression.ZipFile]::Open($bad,[IO.Compression.ZipArchiveMode]::Create)
try{$e=$z.CreateEntry('Elite-All-in-One-Portable/../escape.ps1');$w=New-Object IO.StreamWriter($e.Open());$w.Write('test');$w.Dispose()}finally{$z.Dispose()}
$badHash=(Get-FileHash -LiteralPath $bad -Algorithm SHA256).Hash;$badSize=(Get-Item -LiteralPath $bad).Length
$badM=[EliteAllInOne.ManagerUpdater]::Parse($manifest.Replace($hash,$badHash).Replace("size=$size","size=$badSize"))
$failed=$false;try{[EliteAllInOne.ManagerUpdater]::ExtractVerified($bad,(Join-Path $test 'bad-stage'),$badM)|Out-Null}catch{$failed=$true}
Assert ($failed -and !(Test-Path -LiteralPath (Join-Path $test 'escape.ps1'))) 'archive traversal rejected'
Write-Host 'PASS: manifest, package checksums, safe extraction, file preservation, backup, rollback and traversal rejection.'
