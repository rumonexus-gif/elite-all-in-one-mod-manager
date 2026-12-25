$ErrorActionPreference='Stop'
[void][Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\dist\Elite-All-in-One-Portable\START.exe'))
$flags=@{}
$rows=@(
 'Profile_Conflict True',
 'EDCoPilot         Vorhanden / OK',
 'EDCoPilot Version: 1.11.797',
 'Active_EDCoPilot   Aus',
 'SrvSurvey          Vorhanden / OK',
 'SrvSurvey Version: 2.0.95.77',
 'Active_SrvSurvey   Vorhanden / OK',
 'EDDiscovery        Vorhanden / OK',
 'EDDiscovery Version: 20.1.1',
 'Active_EDDiscovery Aus',
 'EDHM_UI            3.0.76',
 'EDUP               Fehlt / pruefen',
 'EDDiscovery unwanted log information'
)
foreach($row in $rows){
 $key='';$value=''
 if([EliteAllInOne.Manager]::TryParseStatus($row,[ref]$key,[ref]$value)){$flags[$key]=$value}
}
if($flags.Profile_Conflict -ne 'True'){throw 'Conflict status not parsed.'}
foreach($name in 'EDCoPilot','SrvSurvey','EDDiscovery'){
 if($flags[$name] -ne 'Vorhanden / OK'){throw "False missing status: $name"}
}
if($flags.Active_EDCoPilot -ne 'Aus' -or $flags.Active_SrvSurvey -ne 'Vorhanden / OK' -or $flags.Active_EDDiscovery -ne 'Aus' -or $flags.EDHM_UI -ne '3.0.76' -or $flags.EDUP -ne 'Fehlt / pruefen'){throw 'Incorrect active/version/missing status.'}
Write-Host 'PASS: all companion version lines leave installed status intact.'
