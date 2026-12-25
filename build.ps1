param([string]$OutputDirectory = (Join-Path $PSScriptRoot 'dist'))
$ErrorActionPreference = 'Stop'
$root = Join-Path $OutputDirectory 'Elite-All-in-One-Portable'
$system = Join-Path $root 'System'
New-Item -ItemType Directory -Path $system -Force | Out-Null
$allowed = @('Atmospheres-Helfer.ps1','Companion-Tools.ps1','EDHM-UI-Startprofil.json','Elite-All-in-One.ps1','Find-Elite.ps1','Launcher.cs','Launcher.manifest.txt','READ-ME.txt','ManagerUpdater.cs','Manager.ico','ManagerLogo.svg','Mod-Activation.ps1','Mod-Uninstall.ps1','Mod-Apply.ps1','Mod-Standalone.ps1','Support-Discord.txt')
foreach ($name in $allowed) {
    $source = Join-Path $PSScriptRoot "System\$name"
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing source: $name" }
    if ($name.EndsWith('.ps1')) {
        $tokens = $null; $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($source,[ref]$tokens,[ref]$errors)
        if ($errors) { throw ($errors | Out-String) }
    }
    Copy-Item -LiteralPath $source -Destination (Join-Path $system $name) -Force
}
foreach ($name in @('LIES-MICH.txt','LICENSE')) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $root $name) -Force }
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path -LiteralPath $csc)) { throw '.NET Framework 4.x C# compiler not found.' }
$exe = Join-Path $root 'START.exe'
& $csc /nologo /target:winexe /platform:anycpu /optimize+ /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Core.dll /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:System.Web.Extensions.dll "/win32icon:$(Join-Path $system 'Manager.ico')" "/win32manifest:$(Join-Path $system 'Launcher.manifest.txt')" "/out:$exe" (Join-Path $system 'Launcher.cs') (Join-Path $system 'ManagerUpdater.cs')
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $exe)) { throw 'Compilation failed.' }
Get-ChildItem -LiteralPath $root -Recurse -File | Get-FileHash -Algorithm SHA256
