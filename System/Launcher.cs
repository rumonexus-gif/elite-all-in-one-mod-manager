using System;
using System.IO;
using System.Text;
using System.Linq;
using System.Drawing;
using System.Diagnostics;
using System.Windows.Forms;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Text.RegularExpressions;
using System.Reflection;
[assembly: AssemblyTitle("Elite All-in-One Mod Manager")]
[assembly: AssemblyDescription("Unabhaengiger Installations- und Kompatibilitaetshelfer fuer Elite Dangerous Odyssey")]
[assembly: AssemblyVersion("2.7.2.0")]
[assembly: AssemblyFileVersion("2.7.2.0")]
namespace EliteAllInOne {
  static class Program {
    [STAThread] static void Main(string[] args) {
      if(args.Length>0 && args[0]=="--apply-manager-update"){ManagerUpdater.ApplyProcess(args);return;}
      Application.EnableVisualStyles();
      Application.SetCompatibleTextRenderingDefault(false);
      Application.Run(new Manager());
    }
  }
  public class Manager : Form {
    readonly Color bg=Color.FromArgb(17,21,28), panel=Color.FromArgb(27,34,43), line=Color.FromArgb(48,58,70);
    readonly Color text=Color.FromArgb(232,237,243), dim=Color.FromArgb(156,169,184), orange=Color.FromArgb(236,135,44), green=Color.FromArgb(115,210,155);
    bool english=false; ComboBox language;
    readonly Dictionary<string,string> translations=new Dictionary<string,string>{{"Spielordner wählen","Choose game folder"},
{"Spielordner wird automatisch gesucht ...","Finding the game folder automatically ..."},
{"MODS AUSWÄHLEN","SELECT MODS / EXTERNAL TOOLS"},
{"Atmospheres: Standalone ohne EDHM, sonst EDHM-Ausgabe.","Atmospheres: standalone without EDHM, otherwise EDHM edition."},
{"MOD-STATUS / AKTIONS-PROTOKOLL","MOD STATUS / ACTION LOG"},
{"Antworten","Reply"},
{"Antwortfeld nur für Ordner- oder Nummernauswahl. Bestätigungen per Klick.","Reply field for folder or numbered selection only. Confirm by clicking."},
{"Manager ist aktuell.","Manager is up to date."},
{"Manager-Update","Manager update"},
{"Auswahl anwenden / aktualisieren","Apply selection / update"},
{"Bestätigung","Confirmation"},
{"Auswahl bestätigt","Selection confirmed"},
{"Neu installieren","Reinstall"},
{"Elite starten","Launch Elite"},
{"Aktivieren","Enable"},
{"Deaktivieren","Disable"},
{"Deinstallieren","Uninstall"},
{"Webseite","Website"},
{"Support-Link noch nicht eingerichtet.","Support invite not configured yet."},
{"Die ausgewählten Mods werden erneut eingerichtet. Vorhandene Einstellungen werden gesichert. Bei Atmospheres muss dessen offizieller Setup-Dialog die vorige Installation wiederherstellen, bevor neu installiert wird. Nicht ausgewählte Mods bleiben erhalten.\n\nFortfahren?","Reinstall the selected components. Existing settings are backed up. For Atmospheres, the official setup must restore its previous files before reinstalling. Unselected mods remain installed.\n\nContinue?"},
{"Neuinstallation bestätigen","Confirm reinstallation"},
{"Bereit","Ready"},
{"Experimentell • Nutzung auf eigenes Risiko","Experimental • Use at your own risk"},
{"Eine Aktion läuft noch. Bitte zuerst abschließen oder den dazugehörigen Original-Setup-Dialog beenden.","An operation is still running. Finish it or close its original setup dialog first."},
{"Vorgang läuft","Operation running"},
{"Vorgang läuft …","Working …"},
{"Atmospheres: EDHM-Ausgabe für gemeinsames HUD und Wetter.","Atmospheres: EDHM edition for HUD and weather."},
{"Atmospheres: Standalone, EDHM bleibt AUS. ED-UP-Kombination experimentell.","Atmospheres: standalone, EDHM stays OFF. ED-UP combination experimental."},
{"Wird geprüft …","Checking …"},
{"Haken = AN / ausgewählt. Ohne Haken = AUS. Atmospheres wählt die passende Ausgabe.","Checked = ON / selected. Unchecked = OFF. Atmospheres selects the appropriate edition."},
{"Odyssey-Ordner mit EliteDangerous64.exe auswählen","Choose the Odyssey folder containing EliteDangerous64.exe"},
{"Bitte mindestens einen Mod auswählen.","Select at least one mod or tool."},
{"Systemdateien fehlen. Bitte die gesamte ZIP entpacken.","System files are missing. Extract the entire ZIP."},
{"Vorgang abgeschlossen.","Operation completed."},
{"Vorgang gestoppt. Vorhandene Einstellungen prüfen und die Meldung beachten.","Operation stopped. Check the existing setup and diagnostic message."},
{"Bitte Meldung beachten","Check message"},
{"Fehler","Error"},
{"Installiert / Autostart AN","Installed / Auto-launch ON"},
{"Installiert / Autostart AUS","Installed / Auto-launch OFF"},
{"Installiert / AN","Installed / ON"},
{"Installiert / AUS","Installed / OFF"},
{"Installiert","Installed"},
{"Fehlt / prüfen","Missing / check"},
{"Passt die Farben des Cockpits, HUDs und einzelner Anzeigen an. Die UI verwaltet Themes und Einstellungen.","Customize cockpit and HUD colors and individual displays. The UI manages themes and settings."},
{"Grafik- und VR-Korrekturen, Upscaling (DLSS, FSR, XeSS) und eigener optionaler Launcher.","Graphics and VR fixes, upscaling (DLSS, FSR, XeSS), and an optional launcher."},
{"Wolken, Dunst und Wetter. Ohne EDHM: Standalone; mit EDHM: Kompatibilitätsausgabe.","Clouds, haze and weather. Without EDHM: standalone; with EDHM: compatible edition."},
{"Optionaler sprechender Bordassistent. Kann Nutzungsdaten an den Entwickler senden.","Optional talking ship assistant. May send usage data to its developer."},
{"Kontextbezogene Overlays für Erkundung, Exobiologie und Kolonisation.","Contextual overlays for exploration, exobiology and colonization."},
{"Logbuch, Reiseverlauf und 3D-Galaxiekarte. Läuft separat vom Spiel.","Captain's log, travel history and 3D galaxy map. Runs separately from the game."},
{"Externes Tool / 1.11.797","External tool / 1.11.797"},
{"Externes Tool / 2.0.95.77","External tool / 2.0.95.77"},
{"Externes Tool / 20.1.1","External tool / 20.1.1"}};
    readonly string[,] logTranslations=new string[,] {{"Zum Bestaetigen JA im Antwortfeld eingeben; zum Abbruch NEIN.","Enter YES in the reply field to confirm; NO cancels."},
{"JA im Antwortfeld bestaetigt, NEIN bricht ab.","Enter YES in the reply field to confirm; NO cancels."},
{"Geplante Aktivierung:","Planned activation:"},
{" : AN"," : ON"},
{" : AUS"," : OFF"},
{"Aktivierung gesichert und ueberprueft. Keine Mod wurde deinstalliert.","Activation backed up and verified. No mods were uninstalled."},
{"Auswahl ist bereits so eingestellt.","Selection already matches the current state."},
{"Abgebrochen. Keine Aenderung.","Canceled. No changes made."},
{"Auswahl bereits korrekt eingerichtet. Keine Aenderungen erforderlich.","Selected components already installed correctly. No changes required."},
{"Gewaehlte Komponenten sind korrekt eingerichtet.","Selected components are installed correctly."},
{"Auswahl installiert und geprueft. Abgewaehlte Mods wurden nicht deinstalliert.","Selection installed and verified. Unselected mods were not uninstalled."},
{"Vorhanden / OK","Present / OK"},
{"Fehlt / pruefen","Missing / check"},
{"Fehlt","Missing"},
{"Gefunden:","Found:"},
{"Explizite Auswahl","Manual selection"},
{"Steam-Bibliothek","Steam library"},
{"Auswahl:","Selection:"},
{"Sicherung:","Backup:"},
{"Zusatztools:","External tools:"},
{"AN/AUS steuert den gemeinsamen Start mit Elite, nicht den Aufruf ausserhalb des Managers. Laufende Programme werden nicht zwangsweise beendet.","ON/OFF controls launch alongside Elite, not independent launches. Running programs are not forcibly closed."},
{"Portable Zusatztools werden in eine Sicherung verschoben. Externe Installationen nur ueber eindeutige Windows-MSI-Deinstallation; sonst Windows-Einstellungen.","Portable tools are moved into a backup. External installations are removed only via a verified Windows MSI uninstaller; otherwise use Windows Settings."},
{"installiert; Autostart ist separat aktivierbar.","installed; auto-launch can be enabled separately."},
{"bereits aktuell; kein Download.","already current; no download needed."},
{"Dateien gesichert:","Files backed up:"},
{"Ausgewaehlte Deinstallation abgeschlossen.","Selected uninstallation completed."},
{"Deinstallation:","Uninstall:"},
{"Wirklich deinstallieren? JA eingeben","Really uninstall? Enter YES"},
{"Aenderung jetzt ausfuehren? JA eingeben","Apply changes? Enter YES"},
{"Deaktivierte Mods sind weiterhin installiert. Bitte fuer Installation/Neuinstallation zuerst alle vorhandenen Mods aktivieren.","Disabled mods are still installed. Enable all installed graphics mods before installing or reinstalling."},
{"Bitte beteiligte Programme schliessen:","Close related programs:"},
{"ist nicht installiert. Bitte zuerst installieren.","is not installed. Install it first."},
{"ED-UP-Grafik-Hook und VR-Hook werden deaktiviert. Installierte Upscaling-Bibliotheken bleiben erhalten.","ED-UP graphics and VR hooks will be disabled. Installed upscaling libraries remain."},
{"EDCoPilot meldet laut Anbieter beim Start Commander-Name und Clientversion sowie beim Beenden Nutzungsstatistik.","EDCoPilot reports the commander name and client version at startup and usage statistics at shutdown, according to its developer."},
{"Wenn du diese Meldungen akzeptierst: JA im Antwortfeld. Sonst NEIN.","If you accept this reporting, enter YES; otherwise NO."},
{"EDCoPilot uebersprungen.","EDCoPilot skipped."},
{"ED-UP Launcher geoeffnet.","ED-UP launcher opened."},
{"Elite ueber Steam gestartet.","Elite launched via Steam."},
{"Klima-Helfer und offizieller Elite-Spielstart gestartet.","Climate helper and official Elite startup launched."},
{"Keine Aenderung","No change"},
{"Bitte mindestens einen Mod auswaehlen.","Select at least one mod."},
{"Offiziell","Official"},
{"geprueftes Paket","validated package"},
{"Update-Quelle nicht erreichbar.","Update source unavailable."}};
    string T(string s){string v;return english&&translations.TryGetValue(s,out v)?v:s;}
    string TranslateLog(string s){if(!english)return s;for(int i=0;i<logTranslations.GetLength(0);i++)s=s.Replace(logTranslations[i,0],logTranslations[i,1]);return s;}
    void TranslateControls(Control parent){foreach(Control c in parent.Controls){if(c is Button||c is CheckBox||c is Label){string src=c.Text;string key=translations.FirstOrDefault(x=>x.Value==src).Key;if(!String.IsNullOrEmpty(key))src=key;if(translations.ContainsKey(src))c.Text=T(src);}TranslateControls(c);}}
    void ApplyLanguage(){TranslateControls(this);SyncSelection();RefreshBadges();if(!busy)progressLabel.Text=T("Bereit");}
    CheckBox edhm, edup, atmos, copilot, survey, discovery;
    Label hudState, upState, atmosState, copilotState, surveyState, discoveryState, pathLabel, progressLabel, selectedLabel, hintLabel;
    RichTextBox log;
    TextBox input;
    ProgressBar progress;
    Button response, find, install, repair, play, uninstall, discord, website, help;
    Process worker;
    UpdateManifest pendingStartupUpdate;
    bool busy=false, syncing=false;
    string manualPath="";
    string root=AppDomain.CurrentDomain.BaseDirectory;
    Dictionary<string,string> flags=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
    public Manager() {
      Text="Elite All-in-One | Mod Manager 2.7.2";
      Icon=System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath);
      ClientSize=new Size(1240,805); MinimumSize=new Size(1000,720); DoubleBuffered=true; ResizeRedraw=true;
      StartPosition=FormStartPosition.CenterScreen;
      BackColor=bg; ForeColor=text; Font=new Font("Segoe UI",10f);
      var main=new TableLayoutPanel{Dock=DockStyle.Fill,Padding=new Padding(24,18,24,18),ColumnCount=1,RowCount=4,BackColor=bg};
      main.RowStyles.Add(new RowStyle(SizeType.Absolute,98)); main.RowStyles.Add(new RowStyle(SizeType.Percent,100)); main.RowStyles.Add(new RowStyle(SizeType.Absolute,120)); main.RowStyles.Add(new RowStyle(SizeType.Absolute,44));
      Controls.Add(main);
      var head=new Panel{Dock=DockStyle.Fill,BackColor=bg};
      var kicker=new Label{Text="ELITE DANGEROUS  /  ODYSSEY",Font=new Font("Segoe UI",10,FontStyle.Bold),ForeColor=orange,Location=new Point(61,0),AutoSize=true};
      var title=new Label{Text="All-in-One Mod Manager",Font=new Font("Segoe UI",25,FontStyle.Bold),ForeColor=text,Location=new Point(58,19),AutoSize=true};
      pathLabel=new Label{Text="Spielordner wird automatisch gesucht ...",Font=new Font("Segoe UI",10),ForeColor=dim,Location=new Point(0,70),AutoEllipsis=true,Width=800,Height=23,Anchor=AnchorStyles.Top|AnchorStyles.Left|AnchorStyles.Right};
      find=Button("Spielordner wählen",false,162);find.Size=new Size(165,36);find.Location=new Point(head.Width-262,30);find.Anchor=AnchorStyles.Top|AnchorStyles.Right;find.Click+=delegate{ChooseFolder();};
      language=new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList,Width=80,Height=32,Location=new Point(head.Width-80,34),Anchor=AnchorStyles.Top|AnchorStyles.Right,BackColor=panel,ForeColor=text};language.Items.AddRange(new object[]{"DE","EN"});language.SelectedIndex=System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName=="de"?0:1;english=language.SelectedIndex==1;var brand=new PictureBox{Location=new Point(0,9),Size=new Size(51,51),SizeMode=PictureBoxSizeMode.Zoom,Image=Icon.ToBitmap()};head.Controls.AddRange(new Control[]{brand,kicker,title,pathLabel,find,language}); main.Controls.Add(head,0,0);
      var middle=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=2,RowCount=1,BackColor=bg,Margin=new Padding(0,0,0,8)};
      middle.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,505));middle.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));main.Controls.Add(middle,0,1);
      var left=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,RowCount=3,BackColor=bg,Margin=new Padding(0,0,16,0)};
      left.RowStyles.Add(new RowStyle(SizeType.Absolute,33));left.RowStyles.Add(new RowStyle(SizeType.Percent,100));left.RowStyles.Add(new RowStyle(SizeType.Absolute,47));
      selectedLabel=new Label{Text="MODS AUSWÄHLEN",ForeColor=dim,Font=new Font("Segoe UI",10,FontStyle.Bold),Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft};
      left.Controls.Add(selectedLabel,0,0);
      var cards=new FlowLayoutPanel{Dock=DockStyle.Fill,AutoScroll=true,FlowDirection=FlowDirection.TopDown,WrapContents=false,BackColor=bg,Margin=new Padding(0)};left.Controls.Add(cards,0,1);
      cards.Controls.Add(Card("EDHM + EDHM UI V3","Passt die Farben des Cockpits, HUDs und einzelner Anzeigen an. Die UI verwaltet Themes und Einstellungen.","v23.00 / UI 3.0.76",out edhm,out hudState));
      cards.Controls.Add(Card("ED Unofficial Patch","Grafik- und VR-Korrekturen, Upscaling (DLSS, FSR, XeSS) und eigener optionaler Launcher.","v0.25.2",out edup,out upState));
      cards.Controls.Add(Card("ED Atmospheres","Wolken, Dunst und Wetter. Ohne EDHM: Standalone; mit EDHM: Kompatibilitätsausgabe.","2026.12.23.1 / .2 (Beta)",out atmos,out atmosState));
      cards.Controls.Add(Card("EDCoPilot","Optionaler sprechender Bordassistent. Kann Nutzungsdaten an den Entwickler senden.","Externes Tool / 1.11.797",out copilot,out copilotState));
      cards.Controls.Add(Card("SrvSurvey","Kontextbezogene Overlays für Erkundung, Exobiologie und Kolonisation.","Externes Tool / 2.0.95.77",out survey,out surveyState));
      cards.Controls.Add(Card("EDDiscovery","Logbuch, Reiseverlauf und 3D-Galaxiekarte. Läuft separat vom Spiel.","Externes Tool / 20.1.1",out discovery,out discoveryState));
      hintLabel=new Label{Text="Atmospheres: Standalone ohne EDHM, sonst EDHM-Ausgabe.",ForeColor=dim,Font=new Font("Segoe UI",9),Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft};
      left.Controls.Add(hintLabel,0,2);middle.Controls.Add(left,0,0);
      edhm.Checked=edup.Checked=atmos.Checked=false;
      edhm.CheckedChanged+=delegate{SyncSelection();};edup.CheckedChanged+=delegate{SyncSelection();};atmos.CheckedChanged+=delegate{SyncSelection();};copilot.CheckedChanged+=delegate{SyncSelection();};survey.CheckedChanged+=delegate{SyncSelection();};discovery.CheckedChanged+=delegate{SyncSelection();};
      var right=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,RowCount=4,BackColor=panel,Padding=new Padding(14),Margin=new Padding(0)};
      right.RowStyles.Add(new RowStyle(SizeType.Absolute,34));right.RowStyles.Add(new RowStyle(SizeType.Percent,100));right.RowStyles.Add(new RowStyle(SizeType.Absolute,40));right.RowStyles.Add(new RowStyle(SizeType.Absolute,36));
      var logTitle=new Label{Text="MOD-STATUS / AKTIONS-PROTOKOLL",Font=new Font("Segoe UI",10,FontStyle.Bold),ForeColor=dim,Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft};right.Controls.Add(logTitle,0,0);
      log=new RichTextBox{Dock=DockStyle.Fill,BackColor=Color.FromArgb(12,17,23),ForeColor=text,BorderStyle=BorderStyle.None,ReadOnly=true,Font=new Font("Consolas",10),WordWrap=true,DetectUrls=false};right.Controls.Add(log,0,1);
      var reply=new TableLayoutPanel{ColumnCount=2,Dock=DockStyle.Fill,Margin=new Padding(0,8,0,0),BackColor=panel};reply.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));reply.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,98));
      input=new TextBox{Dock=DockStyle.Fill,Font=new Font("Segoe UI",10),BackColor=bg,ForeColor=text,BorderStyle=BorderStyle.FixedSingle,Enabled=false};response=Button("Antworten",false,96);response.Dock=DockStyle.Fill;response.Enabled=false;response.Click+=delegate{SendInput();};input.KeyDown+=delegate(object o,KeyEventArgs e){if(e.KeyCode==Keys.Enter){SendInput();e.SuppressKeyPress=true;}};
      reply.Controls.Add(input,0,0);reply.Controls.Add(response,1,0);right.Controls.Add(reply,0,2);
      var helperLabel=new Label{Text="Antwortfeld nur für Ordner- oder Nummernauswahl. Bestätigungen per Klick.",ForeColor=dim,Font=new Font("Segoe UI",8.5f),Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft};right.Controls.Add(helperLabel,0,3);middle.Controls.Add(right,1,0);
      var actionGrid=new TableLayoutPanel{Dock=DockStyle.Fill,RowCount=2,ColumnCount=1,BackColor=bg,Margin=new Padding(0)};actionGrid.RowStyles.Add(new RowStyle(SizeType.Percent,50));actionGrid.RowStyles.Add(new RowStyle(SizeType.Percent,50)); var actions=new FlowLayoutPanel{Dock=DockStyle.Fill,AutoScroll=true,FlowDirection=FlowDirection.LeftToRight,WrapContents=false,Padding=new Padding(0,3,0,0),BackColor=bg,Margin=new Padding(0)};
      install=Button("Auswahl anwenden / aktualisieren",true,275);repair=Button("Neu installieren",false,160);play=Button("Elite starten",false,134);
      actions.Controls.AddRange(new Control[]{install,repair,play});actionGrid.Controls.Add(actions,0,0);
      var controls=new FlowLayoutPanel{Dock=DockStyle.Fill,AutoScroll=true,FlowDirection=FlowDirection.LeftToRight,WrapContents=false,BackColor=bg,Margin=new Padding(0)}; uninstall=Button("Deinstallieren",false,146);discord=Button("Discord / Support",false,165);website=Button("Webseite",false,126);website.Click+=delegate{Process.Start(new ProcessStartInfo("https://elite-all-in-one-mod-manager.iwuffwuffi.chatgpt.site"){UseShellExecute=true});};help=Button("?",false,42);help.Font=new Font("Segoe UI",13,FontStyle.Bold);help.ForeColor=orange;help.AccessibleName="Anleitung / Help";help.Click+=delegate{ShowGuide();};var helpTip=new ToolTip();helpTip.SetToolTip(help,"Anleitung / Quick guide");help.Disposed+=delegate{helpTip.Dispose();};controls.Controls.AddRange(new Control[]{uninstall,discord,website,help});actionGrid.Controls.Add(controls,0,1);main.Controls.Add(actionGrid,0,2);
      uninstall.Click+=delegate{Run("Uninstall");};discord.Click+=delegate{try{string f=Path.Combine(root,"System","Support-Discord.txt");string url=File.Exists(f)?File.ReadAllText(f).Trim():"";Uri u;if(!Uri.TryCreate(url,UriKind.Absolute,out u)||u.Scheme!="https"||(u.Host!="discord.gg"&&u.Host!="discord.com")){MessageBox.Show(this,T("Support-Link noch nicht eingerichtet."),"Discord / Support");return;}Process.Start(new ProcessStartInfo(url){UseShellExecute=true});}catch(Exception e){Append("Discord: "+e.Message+"\n",orange);}};
      install.Click+=delegate{Run("Apply");};repair.Click+=delegate{if(HasSelection() && MessageBox.Show(this,T("Die ausgewählten Mods werden erneut eingerichtet. Vorhandene Einstellungen werden gesichert. Bei Atmospheres muss dessen offizieller Setup-Dialog die vorige Installation wiederherstellen, bevor neu installiert wird. Nicht ausgewählte Mods bleiben erhalten.\n\nFortfahren?"),T("Neuinstallation bestätigen"),MessageBoxButtons.YesNo,MessageBoxIcon.Question)==DialogResult.Yes)Run("Reinstall");};
      play.Click+=delegate{Run("Play");};
      var footer=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=2,RowCount=2,Margin=new Padding(0),BackColor=bg};
      footer.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));footer.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,353));footer.RowStyles.Add(new RowStyle(SizeType.Absolute,22));footer.RowStyles.Add(new RowStyle(SizeType.Absolute,11));
      progressLabel=new Label{Text="Bereit",ForeColor=dim,Font=new Font("Segoe UI",9.5f),Dock=DockStyle.Fill};footer.Controls.Add(progressLabel,0,0);
      var footnote=new Label{Text="Experimentell • Nutzung auf eigenes Risiko",ForeColor=dim,Font=new Font("Segoe UI",8.5f),TextAlign=ContentAlignment.MiddleRight,Dock=DockStyle.Fill};footer.Controls.Add(footnote,1,0);progress=new ProgressBar{Dock=DockStyle.Fill,Style=ProgressBarStyle.Continuous,Minimum=0,Maximum=100,Value=0};footer.Controls.Add(progress,0,1);footer.SetColumnSpan(progress,2);main.Controls.Add(footer,0,3);
      FormClosing+=delegate(object sender,FormClosingEventArgs e){if(busy){e.Cancel=true;MessageBox.Show(this,T("Eine Aktion läuft noch. Bitte zuerst abschließen oder den dazugehörigen Original-Setup-Dialog beenden."),T("Vorgang läuft"),MessageBoxButtons.OK,MessageBoxIcon.Information);}};
      language.SelectedIndexChanged+=delegate{if(busy)return;english=language.SelectedIndex==1;ApplyLanguage();Run("Check");};Shown+=delegate{ApplyLanguage();Run("Check");CheckOnStartup();};
    }
    void ShowGuide(){
      using(var guide=new Form{Text=english?"Quick guide":"Kurzanleitung",StartPosition=FormStartPosition.CenterParent,FormBorderStyle=FormBorderStyle.FixedDialog,ClientSize=new Size(650,485),BackColor=bg,ForeColor=text,Font=new Font("Segoe UI",10),MaximizeBox=false,MinimizeBox=false,ShowInTaskbar=false,Icon=Icon}){
        var layout=new TableLayoutPanel{Dock=DockStyle.Fill,Padding=new Padding(20),ColumnCount=1,RowCount=7,BackColor=bg};
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute,49));
        for(int i=0;i<5;i++)layout.RowStyles.Add(new RowStyle(SizeType.Percent,20));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute,49));
        layout.Controls.Add(new Label{Text=english?"YOUR MODS IN 5 STEPS":"DEINE MODS IN 5 SCHRITTEN",Font=new Font("Segoe UI",16,FontStyle.Bold),ForeColor=orange,Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft},0,0);
        string[,] de={{"Auswählen","Haken setzen = AN. Haken entfernen = AUS. Atmospheres wählt die passende Ausgabe."},{"Anwenden / aktualisieren","Prüft, installiert und aktualisiert die Auswahl. Abgewählte Mods bleiben installiert."},{"Neu installieren","Nur ausgewählte Mods neu einrichten. Einstellungen werden gesichert."},{"Elite starten","Startet die aktive Kombination. Im Frontier-Launcher anmelden."},{"Deinstallieren","Entfernt nur angehakte Mods nach Bestätigung. Externe Tools: AN/AUS steuert den Autostart."}};
        string[,] en={{"Select","Checked = ON. Unchecked = OFF. Atmospheres chooses the appropriate edition."},{"Apply / update","Checks, installs and updates your selection. Unchecked mods remain installed."},{"Reinstall","Reinstalls selected mods only. Existing settings are backed up."},{"Launch Elite","Starts the active combination. Sign in through the Frontier launcher."},{"Uninstall","Removes only checked mods after confirmation. External tool ON/OFF controls auto-launch."}};
        var steps=english?en:de;
        for(int i=0;i<5;i++){
          var row=new TableLayoutPanel{Dock=DockStyle.Fill,BackColor=panel,ColumnCount=2,RowCount=2,Margin=new Padding(0,0,0,7),Padding=new Padding(9,3,9,3)};
          row.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,40));row.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));
          row.RowStyles.Add(new RowStyle(SizeType.Absolute,25));row.RowStyles.Add(new RowStyle(SizeType.Percent,100));
          var number=new Label{Text=(i+1).ToString("00"),Font=new Font("Segoe UI",13,FontStyle.Bold),ForeColor=orange,Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft};
          row.Controls.Add(number,0,0);row.SetRowSpan(number,2);
          row.Controls.Add(new Label{Text=steps[i,0],ForeColor=text,Font=new Font("Segoe UI",11,FontStyle.Bold),Dock=DockStyle.Fill,TextAlign=ContentAlignment.MiddleLeft},1,0);
          row.Controls.Add(new Label{Text=steps[i,1],ForeColor=dim,Font=new Font("Segoe UI",9),Dock=DockStyle.Fill,TextAlign=ContentAlignment.TopLeft},1,1);
          layout.Controls.Add(row,0,i+1);
        }
        var buttons=new FlowLayoutPanel{Dock=DockStyle.Fill,BackColor=bg,Padding=new Padding(0,5,0,0)};
        var full=Button(english?"Full guide":"Ausführliche Anleitung",false,200);
        full.Click+=delegate{try{Process.Start(new ProcessStartInfo(english?Path.Combine(root,"System","READ-ME.txt"):Path.Combine(root,"LIES-MICH.txt")){UseShellExecute=true});}catch(Exception e){MessageBox.Show(guide,e.Message,T("Fehler"));}};
        var close=Button(english?"Close":"Schließen",true,110);close.DialogResult=DialogResult.OK;
        buttons.Controls.AddRange(new Control[]{full,close});layout.Controls.Add(buttons,0,6);guide.Controls.Add(layout);
        guide.AcceptButton=close;guide.CancelButton=close;guide.ShowDialog(this);
      }
    }
    Panel Card(string title,string description,string ver,out CheckBox box,out Label status){
      var p=new Panel{Size=new Size(465,126),BorderStyle=BorderStyle.FixedSingle,BackColor=panel,Padding=new Padding(13),Margin=new Padding(0,0,0,9)};
      box=new CheckBox{Text=title,ForeColor=text,BackColor=panel,Font=new Font("Segoe UI",12,FontStyle.Bold),AutoSize=false,Height=30,Width=435,Location=new Point(12,7),TabStop=true};
      var detail=new Label{Text=description,ForeColor=dim,Font=new Font("Segoe UI",9),Location=new Point(244,43),Size=new Size(202,77),AutoEllipsis=false};
      var version=new Label{Text=ver,ForeColor=orange,Font=new Font("Segoe UI",9,FontStyle.Bold),Location=new Point(30,47),AutoSize=true};
      status=new Label{Text="Wird geprüft …",ForeColor=dim,Font=new Font("Segoe UI",9,FontStyle.Bold),Location=new Point(30,78),AutoSize=true};
      p.Controls.AddRange(new Control[]{box,detail,version,status});return p;
    }
    Button Button(string caption,bool primary,int width){
      var b=new Button{Text=caption,Width=width,Height=38,FlatStyle=FlatStyle.Flat,BackColor=primary?orange:panel,ForeColor=primary?Color.Black:text,Font=new Font("Segoe UI",9.5f,primary?FontStyle.Bold:FontStyle.Regular),Cursor=Cursors.Hand,Margin=new Padding(0,0,8,0)};
      b.FlatAppearance.BorderColor=primary?orange:line;b.FlatAppearance.BorderSize=1;return b;
    }
    void SyncSelection(){
      if(syncing)return;syncing=true;
      edhm.Enabled=!busy;
      hintLabel.Text=atmos.Checked?(edhm.Checked?T("Atmospheres: EDHM-Ausgabe für gemeinsames HUD und Wetter."):T("Atmospheres: Standalone, EDHM bleibt AUS. ED-UP-Kombination experimentell.")):T("Haken = AN / ausgewählt. Ohne Haken = AUS. Atmospheres wählt die passende Ausgabe.");
      if(!busy){install.Enabled=true;repair.Enabled=uninstall.Enabled=HasSelection();}syncing=false;MaybeStartupUpdate();
    }
    bool HasSelection(){return edhm.Checked||edup.Checked||atmos.Checked||copilot.Checked||survey.Checked||discovery.Checked;}
    string Selection(){var s=new List<string>();if(edhm.Checked)s.Add("EDHM");if(edup.Checked)s.Add("EDUP");if(atmos.Checked)s.Add("Atmospheres");if(copilot.Checked)s.Add("EDCoPilot");if(survey.Checked)s.Add("SrvSurvey");if(discovery.Checked)s.Add("EDDiscovery");return String.Join(",",s);}
    void ChooseFolder(){
      using(var f=new FolderBrowserDialog{Description=T("Odyssey-Ordner mit EliteDangerous64.exe auswählen"),ShowNewFolderButton=false}){if(f.ShowDialog(this)==DialogResult.OK){manualPath=f.SelectedPath;pathLabel.Text=manualPath;Run("Check");}}
    }
    void SetBusy(bool value,string stage){
      busy=value;play.Enabled=find.Enabled=discord.Enabled=website.Enabled=!value;install.Enabled=!value;repair.Enabled=uninstall.Enabled=!value&&HasSelection();
      edup.Enabled=atmos.Enabled=copilot.Enabled=survey.Enabled=discovery.Enabled=!value;edhm.Enabled=!value;input.Enabled=response.Enabled=value;
      progress.Style=value?ProgressBarStyle.Marquee:ProgressBarStyle.Continuous;progress.MarqueeAnimationSpeed=value?30:0;progress.Value=0;progressLabel.Text=T(stage);language.Enabled=!value;
    }
    static string Quote(string value){return "\""+value.Replace("\"","\\\"")+"\"";}
    void Run(string mode) {
      if(busy)return;
      if((mode=="Install"||mode=="Reinstall"||mode=="Enable"||mode=="Disable"||mode=="Uninstall")&&!HasSelection()){MessageBox.Show(this,T("Bitte mindestens einen Mod auswählen."));return;}
      string script=Path.Combine(root,"System","Elite-All-in-One.ps1");
      if(!File.Exists(script)){Append(T("Systemdateien fehlen. Bitte die gesamte ZIP entpacken.")+"\n",orange);return;}
      string exe=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"System32","WindowsPowerShell","v1.0","powershell.exe");
      string args="-NoProfile -ExecutionPolicy RemoteSigned -File "+Quote(script)+" -Gui -Mode "+mode+" -Components "+Quote(HasSelection()?Selection():"NONE");
      if(!String.IsNullOrEmpty(manualPath))args+=" -GamePath "+Quote(manualPath);
      log.Clear();flags.Clear();Append(">> "+mode+" | Auswahl: "+Selection()+"\n\n",orange);
      SetBusy(true,"Vorgang läuft …");
      try{
        worker=new Process();worker.StartInfo=new ProcessStartInfo(exe,args){UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,RedirectStandardOutput=true,RedirectStandardError=true,WorkingDirectory=root,StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8};
        worker.StartInfo.EnvironmentVariables["PSModulePath"]=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"System32","WindowsPowerShell","v1.0","Modules")+";"+(Environment.GetEnvironmentVariable("PSModulePath")??"");
        worker.EnableRaisingEvents=true;
        worker.OutputDataReceived+=delegate(object s,DataReceivedEventArgs e){if(e.Data!=null)PostLine(e.Data,false);};
        worker.ErrorDataReceived+=delegate(object s,DataReceivedEventArgs e){if(e.Data!=null)PostLine(e.Data,true);};
        if(!worker.Start())throw new Exception("PowerShell konnte nicht gestartet werden.");
        worker.BeginOutputReadLine();worker.BeginErrorReadLine();
        var current=worker;
        Task.Run(delegate{current.WaitForExit();int code=current.ExitCode;if(!IsDisposed)BeginInvoke(new Action(delegate{if(worker!=current)return;Append("\n"+T(code==0?"Vorgang abgeschlossen.":"Vorgang gestoppt. Vorhandene Einstellungen prüfen und die Meldung beachten.")+"\n",code==0?green:orange);worker=null;current.Dispose();SetBusy(false,code==0?"Bereit":"Bitte Meldung beachten");if(code==0&&(mode=="Check"||mode=="Apply"||mode=="Uninstall"||mode=="Reinstall"))SyncFromStatus();SyncSelection();}));});
      }catch(Exception e){Append("STOP: "+e.Message+"\n",orange);SetBusy(false,"Fehler");}
    }
    async void CheckOnStartup(){
      try{
        var m=await Task.Run(()=>ManagerUpdater.Check());
        if(IsDisposed||m.Version<=Assembly.GetExecutingAssembly().GetName().Version)return;
        pendingStartupUpdate=m;MaybeStartupUpdate();
      }catch{ /* Offline or unavailable: leave the manager fully usable. */ }
    }
    void MaybeStartupUpdate(){
      if(busy||IsDisposed||pendingStartupUpdate==null)return;
      var m=pendingStartupUpdate;pendingStartupUpdate=null;
      BeginInvoke(new Action(delegate{if(IsDisposed)return;if(busy){pendingStartupUpdate=m;return;}UpdateManager(m);}));
    }
    async void UpdateManager(UpdateManifest known=null){
      if(busy)return;
      SetBusy(true,"Vorgang läuft …");input.Enabled=response.Enabled=false;
      try{
        var manifest=known??await Task.Run(()=>ManagerUpdater.Check());
        if(manifest.Version<=Assembly.GetExecutingAssembly().GetName().Version){MessageBox.Show(this,T("Manager ist aktuell."),T("Manager-Update"));return;}
        string q=english?"Update the manager to "+manifest.Version.ToString(3)+"? Game mods, settings and backups are unchanged. The package is verified against the website and GitHub; releases are currently unsigned. Close and restart the manager?":"Manager auf "+manifest.Version.ToString(3)+" aktualisieren? Mods, Einstellungen und Sicherungen bleiben erhalten. Das Paket wird mit Webseite und GitHub abgeglichen; Releases sind derzeit unsigniert. Manager schließen und neu starten?";
        if(MessageBox.Show(this,q,T("Manager-Update"),MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
        string stage=await Task.Run(()=>ManagerUpdater.Download(manifest));
        ManagerUpdater.Launch(stage,root,manifest);busy=false;Close();
      }catch(Exception e){MessageBox.Show(this,e.Message,T("Manager-Update"),MessageBoxButtons.OK,MessageBoxIcon.Error);}
      finally{if(!IsDisposed){SetBusy(false,"Bereit");SyncSelection();}}
    }
    void SyncFromStatus(){
      if(!flags.ContainsKey("Active_EDHM")||!flags.ContainsKey("Active_EDUP")||!flags.ContainsKey("Active_Atmospheres"))return;
      syncing=true;edhm.Checked=Ok("Active_EDHM");edup.Checked=Ok("Active_EDUP");atmos.Checked=Ok("Active_Atmospheres");copilot.Checked=Ok("Active_EDCoPilot");survey.Checked=Ok("Active_SrvSurvey");discovery.Checked=Ok("Active_EDDiscovery");syncing=false;
    }
    string ConfirmText(string s){
      if(!english)return s;
      return s.Replace("Auswahl anwenden?","Apply selection?").Replace("AN / Install / Update","ON / Install / Update").Replace(" : AUS"," : OFF").Replace("nicht ausgewaehlte Mods bleiben installiert.","unselected mods remain installed.").Replace("Geplante Aktivierung:","Planned activation:").Replace(" : AN"," : ON").Replace("Wirklich deinstallieren?","Really uninstall?").Replace("Andere Mods bleiben installiert.","Other mods remain installed.").Replace("Zusatztool-Aktion bestaetigen:","Confirm external tool action:").Replace("EDCoPilot Nutzungsdaten (Commander-Name, Clientversion und Nutzungsstatistik) akzeptieren?","Accept EDCoPilot usage reporting (commander name, client version and usage statistics)?").Replace("Gespeichertes Grafikprofil reparieren? Abweichende Dateien werden vor dem Austausch verifiziert gesichert. Danach Auswahl erneut pruefen.","Repair saved graphics profile? Changed files will be verified and backed up before replacement. Then check selection again.").Replace("Gesichert auf EDHM/Atmospheres umstellen?","Switch to EDHM/Atmospheres with backup?").Replace("Originale EDHM-DLL einsetzen und vorherige Datei sichern?","Install the original EDHM DLL and back up the previous file?");
    }
    void HandleConfirmation(string question){
      var current=worker;if(current==null||current.HasExited)return;
      input.Enabled=response.Enabled=false;
      var result=MessageBox.Show(this,ConfirmText(question).Replace(" | ","\n"),T("Bestätigung"),MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2);
      if(worker!=current||current.HasExited)return;
      try{current.StandardInput.WriteLine(result==DialogResult.Yes?"JA":"NEIN");current.StandardInput.Flush();}catch(Exception e){Append("Antwort: "+e.Message+"\n",orange);}
      input.Enabled=response.Enabled=busy;
    }
    void SendInput(){
      if(worker==null||worker.HasExited)return;
      string v=input.Text.Trim();if(v.Length==0)return;
      try{if(v.Equals("YES",StringComparison.OrdinalIgnoreCase))v="JA";else if(v.Equals("NO",StringComparison.OrdinalIgnoreCase))v="NEIN";worker.StandardInput.WriteLine(v);worker.StandardInput.Flush();input.Clear();}catch(Exception e){Append("Antwort: "+e.Message+"\n",orange);}
    }
    void PostLine(string s,bool error){
      if(IsDisposed)return;try{BeginInvoke(new Action(delegate{
        if(s.StartsWith("##CONFIRM##")){HandleConfirmation(s.Substring(11));return;}
        Append(s+"\n",error||s.StartsWith("STOP:")?orange:s.Contains("Vorhanden / OK")?green:text);
        if(s.StartsWith("Gefunden:"))pathLabel.Text=TranslateLog(s);
        string key,value;
        if(TryParseStatus(s,out key,out value)){flags[key]=value;RefreshBadges();}
      }));}catch{}
    }
    public static bool TryParseStatus(string row,out string key,out string value){
      key=null;value=null;
      // Only status lines may overwrite a status, never informational version lines.
      var m=Regex.Match(row,@"^(Profile_Conflict|EDHM_UI|UI_Path|EDUP|Launcher|EDHM|Atmospheres|Chain|Active_EDHM|Active_EDUP|Active_Atmospheres|EDCoPilot|SrvSurvey|EDDiscovery|Active_EDCoPilot|Active_SrvSurvey|Active_EDDiscovery)\s+(Vorhanden / OK|Fehlt / pruefen|Fehlt|Aus|True|False|[0-9]+(?:\.[0-9]+){1,3})\s*$");
      if(!m.Success)return false;
      if(Regex.IsMatch(m.Groups[2].Value,@"^[0-9]")&&m.Groups[1].Value!="EDHM_UI")return false;
      key=m.Groups[1].Value;value=m.Groups[2].Value;return true;
    }
    bool Ok(string n){return flags.ContainsKey(n)&&(flags[n].Contains("Vorhanden / OK")||flags[n]=="True");}
    void RefreshBadges(){
      if(flags.ContainsKey("EDHM_UI")&&flags.ContainsKey("EDHM"))ModBadge(hudState,flags["EDHM_UI"]=="3.0.76"&&Ok("EDHM"),"Active_EDHM");
      if(flags.ContainsKey("EDUP")&&flags.ContainsKey("Launcher"))ModBadge(upState,Ok("EDUP")&&Ok("Launcher"),"Active_EDUP");
      if(flags.ContainsKey("Atmospheres"))ModBadge(atmosState,Ok("Atmospheres"),"Active_Atmospheres");
      if(flags.ContainsKey("EDCoPilot"))ToolBadge(copilotState,Ok("EDCoPilot"),"Active_EDCoPilot");if(flags.ContainsKey("SrvSurvey"))ToolBadge(surveyState,Ok("SrvSurvey"),"Active_SrvSurvey");if(flags.ContainsKey("EDDiscovery"))ToolBadge(discoveryState,Ok("EDDiscovery"),"Active_EDDiscovery");
    }
    void ToolBadge(Label l,bool installed,string active){l.Text=T(installed?(flags.ContainsKey(active)?(Ok(active)?"Installiert / Autostart AN":"Installiert / Autostart AUS"):"Installiert"):"Fehlt / prüfen");l.ForeColor=installed?(Ok(active)?green:dim):orange;}
    void ModBadge(Label l,bool installed,string active){if(Ok("Profile_Conflict")){l.Text=english?"Profile conflict / check log":"Profilkonflikt / siehe Protokoll";l.ForeColor=orange;return;}l.Text=T(installed?(flags.ContainsKey(active)?(Ok(active)?"Installiert / AN":"Installiert / AUS"):"Installiert"):"Fehlt / prüfen");l.ForeColor=installed?(Ok(active)?green:dim):orange;}
    void Badge(Label l,bool ok,string yes,string no){l.Text=ok?yes:no;l.ForeColor=ok?green:orange;}
    void Append(string s,Color c){log.SelectionStart=log.TextLength;log.SelectionColor=c;log.AppendText(TranslateLog(T(s)));log.SelectionColor=text;log.ScrollToCaret();}
  }
}



