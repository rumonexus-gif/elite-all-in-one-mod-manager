# Apply a desired profile in one action. Unchecked components are never uninstalled.
function Invoke-DesiredProfile([string[]]$graphics,[string[]]$extras,[switch]$alreadyConfirmed){
  if($graphics -contains 'Atmospheres' -and $graphics -notcontains 'EDHM'){$graphics=@($graphics)+@('EDHM')}
  $allGraphics=@('EDHM','EDUP','Atmospheres')
  $allExtras=@($companionCatalog.Keys)
  $status=Get-Status
  $prior=Get-Activation
  $before=@($allGraphics|Where-Object {$prior.$_})
  $flags=Get-CompanionFlags
  $plan=@($allGraphics+$allExtras|ForEach-Object {"$_ : "+$(if($_ -in $graphics -or $_ -in $extras){'AN / Install / Update'}else{'AUS'})})
  if(!$alreadyConfirmed -and !(Confirm-Manager ('Auswahl anwenden? '+($plan -join ' | ')+'; nicht ausgewaehlte Mods bleiben installiert.'))){Write-Host 'Abgebrochen. Keine Aenderung.';return}
  $script:CopilotConsent=$false
  if('EDCoPilot' -in $extras -and (!$flags['EDCoPilot'] -or !(Get-Companion 'EDCoPilot'))){
    if(!(Confirm-Manager 'EDCoPilot Nutzungsdaten (Commander-Name, Clientversion und Nutzungsstatistik) akzeptieren?')){Write-Host 'Abgebrochen. Keine Aenderung.';if($alreadyConfirmed){throw 'Auswahl abgebrochen.'};return}
    $script:CopilotConsent=$true
  }
  $wantEDHM=$graphics -contains 'EDHM'
  $wantEDUP=$graphics -contains 'EDUP'
  $wantAtmos=$graphics -contains 'Atmospheres'
  $needsInstall=$graphics.Count -gt 0 -and !(Is-SelectedComplete $status)
  $temporaryRestore=$false
  try{
    if($needsInstall){
      Require-Closed
      if(Read-Profile){
        $installed=@($allGraphics|Where-Object {$status.$_})
        Write-Host 'Stelle installierte Grafikmodule voruebergehend fuer den Originalinstaller wieder her.'
        $temporaryRestore=$true
        Set-ModActivation $true $installed -exact -alreadyConfirmed
      }
      Install-SelectedGraphics 'Install' $graphics
    }
    # Reconcile the complete desired set in one backed-up transaction, including all-off.
    Set-ModActivation $true $graphics -exact -alreadyConfirmed
    foreach($n in $extras){Install-Companion $n $false}
    $newFlags=@{}
    foreach($n in $allExtras){
      $newFlags[$n]=$false
      if($n -in $extras){
        $c=Get-Companion $n
        if(!$c -or !$c.Exe){throw "$n fehlt oder sein Startpfad ist unbekannt."}
        $newFlags[$n]=$true
      }
    }
    if(@($allExtras|Where-Object {[bool]$flags[$_] -ne [bool]$newFlags[$_]}).Count){Save-CompanionFlags $newFlags}
    $actual=Get-Activation
    foreach($n in $allGraphics){if([bool]$actual.$n -ne ($n -in $graphics)){throw "Aktivierung nicht bestaetigt: $n"}}
    $null=Show-Status
    Write-Host 'Auswahl angewendet: kein Mod wurde deinstalliert.' -ForegroundColor Green
  }catch{
    $originalError=$_
    if($temporaryRestore){
      try{Set-ModActivation $true $before -exact -alreadyConfirmed;Write-Host 'Vorherige Grafikaktivierung wiederhergestellt.'}
      catch{Write-Host "Vorheriges Profil konnte nicht sicher wiederhergestellt werden: $_" -ForegroundColor Yellow}
    }
    throw $originalError
  }finally{$script:CopilotConsent=$false}
}

# Uninstall is a separate, explicitly confirmed action on checked components only.
function Invoke-SelectedUninstall([string[]]$graphics,[string[]]$extras,[switch]$alreadyConfirmed){
  if(!$graphics.Count -and !$extras.Count){throw 'Bitte mindestens einen Mod auswaehlen.'}
  $st=Get-Status
  if('EDHM' -in $graphics -and $st.Atmospheres -and 'Atmospheres' -notin $graphics){
    throw 'Atmospheres braucht EDHM. Bitte Atmospheres zur Deinstallation ebenfalls ausdruecklich auswaehlen.'
  }
  if(!$alreadyConfirmed -and !(Confirm-Manager ('Wirklich deinstallieren? '+(@($graphics)+@($extras) -join ', ')+'. Andere Mods bleiben installiert.'))){Write-Host 'Abgebrochen. Keine Aenderung.';return}
  $allGraphics=@('EDHM','EDUP','Atmospheres')
  $prior=Get-Activation
  $before=@($allGraphics|Where-Object {$prior.$_})
  $temporarilyEnabled=$false
  if($graphics.Count){
    Require-Closed
    if(Read-Profile){
      $installed=@($allGraphics|Where-Object {$st.$_})
      Set-ModActivation $true $installed -exact -alreadyConfirmed
      $temporarilyEnabled=$true
    }
    try{Remove-SelectedMods $graphics -alreadyConfirmed}
    finally{
      if($temporarilyEnabled){
        # Preserve the prior activity of everything that remains installed.
        $remaining=Get-Status
        $restore=@($before|Where-Object {$remaining.$_})
        Set-ModActivation $true $restore -exact -alreadyConfirmed
      }
    }
  }
  if($extras.Count){Invoke-CompanionAction 'Uninstall' $extras -alreadyConfirmed}
  $null=Show-Status
}
