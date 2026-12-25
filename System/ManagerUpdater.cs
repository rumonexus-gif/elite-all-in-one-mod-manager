using System;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using System.Security.Cryptography;
using System.Collections.Generic;
using System.Diagnostics;
using System.Reflection;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using System.Linq;

namespace EliteAllInOne {
    public sealed class UpdateManifest {
        public Version Version;
        public string FileName, Hash, Tag;
        public long Size;
        public string Raw;
    }
    public static class ManagerUpdater {
        public const string Site="https://elite-all-in-one-mod-manager.iwuffwuffi.chatgpt.site/";
        const string RepoApi="https://api.github.com/repos/rumonexus-gif/elite-all-in-one-mod-manager/releases/tags/";
        const string Prefix="Elite-All-in-One-Portable/";
        const int PackageLimit=32*1024*1024;
        static readonly string[] Required={"START.exe","LIES-MICH.txt","LICENSE","System/Launcher.cs","System/ManagerUpdater.cs","System/Manager.ico","System/ManagerLogo.svg","System/Atmospheres-Helfer.ps1","System/Companion-Tools.ps1","System/EDHM-UI-Startprofil.json","System/Elite-All-in-One.ps1","System/Find-Elite.ps1","System/Mod-Activation.ps1","System/Mod-Apply.ps1","System/Mod-Uninstall.ps1","System/Support-Discord.txt"};
        public static UpdateManifest Parse(string raw){
            if(String.IsNullOrEmpty(raw)||raw.Length>2048)throw new InvalidDataException("Invalid update manifest.");
            var d=new Dictionary<string,string>(StringComparer.Ordinal);
            foreach(string l in raw.Split(new[]{'\r','\n'},StringSplitOptions.RemoveEmptyEntries)){
                int i=l.IndexOf('=');if(i<=0)throw new InvalidDataException("Invalid update manifest field.");
                d.Add(l.Substring(0,i),l.Substring(i+1));
            }
            if(d.Count!=5||!d.ContainsKey("version")||!d.ContainsKey("file")||!d.ContainsKey("tag")||!d.ContainsKey("sha256")||!d.ContainsKey("size"))throw new InvalidDataException("Incomplete update manifest.");
            Version v;long n;
            if(!Regex.IsMatch(d["version"],@"^\d{1,4}\.\d{1,4}\.\d{1,4}\.0$")||!Version.TryParse(d["version"],out v)||!Int64.TryParse(d["size"],out n)||n<1||n>PackageLimit||!Regex.IsMatch(d["sha256"],@"^[A-Fa-f0-9]{64}$"))throw new InvalidDataException("Invalid version, size or digest.");
            string label=v.Build==0?v.ToString(2):v.ToString(3);
            if(d["tag"]!="v"+v.ToString(3)||d["file"]!="Elite-All-in-One-ModManager-v"+label+".zip")throw new InvalidDataException("Update file or tag does not match version.");
            return new UpdateManifest{Version=v,FileName=d["file"],Hash=d["sha256"].ToLowerInvariant(),Tag=d["tag"],Size=n,Raw=raw};
        }
        static byte[] Fetch(string uri,int limit){
            try{return FetchOnce(uri,limit);}
            catch(WebException e){
                if(e.Status!=WebExceptionStatus.SecureChannelFailure&&e.Status!=WebExceptionStatus.ConnectionClosed&&e.Status!=WebExceptionStatus.ReceiveFailure&&e.Status!=WebExceptionStatus.Timeout)throw;
                System.Threading.Thread.Sleep(400);
                return FetchOnce(uri,limit);
            }
        }
        static byte[] FetchOnce(string uri,int limit){
            var request=(HttpWebRequest)WebRequest.Create(uri);
            request.AllowAutoRedirect=false;request.KeepAlive=false;request.Timeout=15000;request.ReadWriteTimeout=15000;
            request.UserAgent="Elite-All-in-One-Mod-Manager";request.Accept="*/*";
            request.CachePolicy=new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            using(var response=(HttpWebResponse)request.GetResponse()){
                if(response.StatusCode!=HttpStatusCode.OK||response.ContentLength>limit)throw new IOException("Unexpected update response.");
                using(var stream=response.GetResponseStream())using(var output=new MemoryStream()){
                    byte[] b=new byte[8192];int r;
                    while((r=stream.Read(b,0,b.Length))>0){if(output.Length+r>limit)throw new IOException("Update is too large.");output.Write(b,0,r);}
                    return output.ToArray();
                }
            }
        }
        public static UpdateManifest Check(){
            return Parse(new UTF8Encoding(false,true).GetString(Fetch(Site+"manager-update.txt",2048)));
        }
        static string Hash(byte[] bytes){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(bytes)).Replace("-","").ToLowerInvariant();}
        static string FileHash(string file){using(var h=SHA256.Create())using(var f=File.OpenRead(file))return BitConverter.ToString(h.ComputeHash(f)).Replace("-","").ToLowerInvariant();}
        static void VerifyGitHub(UpdateManifest m){
            var json=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>(Encoding.UTF8.GetString(Fetch(RepoApi+m.Tag,1024*1024)));
            if((string)json["tag_name"]!=m.Tag||Convert.ToBoolean(json["draft"]))throw new InvalidDataException("GitHub release is not published.");
            var assets=json["assets"] as System.Collections.IEnumerable;
            if(assets==null)throw new InvalidDataException("GitHub assets missing.");
            foreach(var item in assets){
                var a=item as Dictionary<string,object>;
                if(a!=null&&a.ContainsKey("name")&&(string)a["name"]==m.FileName&&a.ContainsKey("digest")&&String.Equals(a["digest"] as string,"sha256:"+m.Hash,StringComparison.OrdinalIgnoreCase)&&Convert.ToInt64(a["size"])==m.Size)return;
            }
            throw new InvalidDataException("Website and official GitHub release checksums do not match.");
        }
        public static string Download(UpdateManifest m){
            if(m.Version<=Assembly.GetExecutingAssembly().GetName().Version)throw new InvalidDataException("Not a newer version.");
            VerifyGitHub(m);
            byte[] data=Fetch(Site+m.FileName,PackageLimit);
            if(data.LongLength!=m.Size||Hash(data)!=m.Hash)throw new InvalidDataException("Update download checksum mismatch.");
            string stage=Path.Combine(Path.GetTempPath(),"EliteManagerUpdate-"+Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(stage);
            File.WriteAllBytes(Path.Combine(stage,"package.zip"),data);
            File.WriteAllText(Path.Combine(stage,"manifest.txt"),m.Raw,new UTF8Encoding(false));
            // Stage and verify before the user closes the current manager.
            ExtractVerified(Path.Combine(stage,"package.zip"),Path.Combine(stage,"files"),m);
            File.Copy(Application.ExecutablePath,Path.Combine(stage,"Updater.exe"),false);
            return stage;
        }
        static void RequireNormal(string path){
            if(File.Exists(path)||Directory.Exists(path)){
                if((File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0)throw new IOException("Unexpected link: "+path);
            }
        }
        static bool ValidName(string relative){
            if(relative=="START.exe"||relative=="LIES-MICH.txt"||relative=="LICENSE"||relative=="System/Manager.ico"||relative=="System/ManagerLogo.svg")return true;
            return Regex.IsMatch(relative,@"^System/[A-Za-z0-9][A-Za-z0-9_.-]{0,80}\.(ps1|cs|json|txt)$")&&!relative.Contains("..");
        }
        public static List<string> ExtractVerified(string zip,string dest,UpdateManifest m){
            if(new FileInfo(zip).Length!=m.Size||FileHash(zip)!=m.Hash)throw new InvalidDataException("Package checksum mismatch.");
            if(Directory.Exists(dest)||File.Exists(dest))throw new IOException("Staging directory already exists.");
            Directory.CreateDirectory(dest);
            var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            long total=0;
            using(var z=ZipFile.OpenRead(zip)){
                foreach(var e in z.Entries){
                    if(!e.FullName.StartsWith(Prefix,StringComparison.Ordinal)||e.FullName.IndexOf('\\')>=0)throw new InvalidDataException("Unexpected archive path.");
                    string relative=e.FullName.Substring(Prefix.Length);
                    if(relative==""||relative=="System/"){if(e.Length!=0)throw new InvalidDataException("Invalid archive directory.");continue;}
                    if(!ValidName(relative)||!names.Add(relative))throw new InvalidDataException("Unsafe or duplicate update file: "+relative);
                    total+=e.Length;if(total>PackageLimit)throw new IOException("Uncompressed update too large.");
                    string path=Path.Combine(dest,relative.Replace('/',Path.DirectorySeparatorChar));
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    using(var input=e.Open())using(var output=new FileStream(path,FileMode.CreateNew,FileAccess.Write)){
                        byte[] b=new byte[8192];int r;long count=0;
                        while((r=input.Read(b,0,b.Length))>0){count+=r;if(count>e.Length||count>PackageLimit)throw new InvalidDataException("Archive size mismatch.");output.Write(b,0,r);}
                        if(count!=e.Length)throw new InvalidDataException("Archive size mismatch.");
                    }
                }
            }
            if(Required.Any(x=>!names.Contains(x)))throw new InvalidDataException("Incomplete manager package.");
            var assembly=AssemblyName.GetAssemblyName(Path.Combine(dest,"START.exe"));
            if(assembly.Name!="START"||assembly.Version!=m.Version)throw new InvalidDataException("Executable version does not match manifest.");
            return names.OrderBy(x=>x=="START.exe"?1:0).ToList();
        }
        static string Arg(string s){return "\""+s.TrimEnd(Path.DirectorySeparatorChar).Replace("\"","\\\"")+"\"";}
        public static void Launch(string stage,string target,UpdateManifest approved){
            string updater=Path.Combine(stage,"Updater.exe");
            var staged=Parse(File.ReadAllText(Path.Combine(stage,"manifest.txt")));
            if(staged.Version!=approved.Version||staged.Hash!=approved.Hash||staged.Size!=approved.Size)throw new InvalidDataException("Approved update changed.");
            string manifestHash=Hash(new UTF8Encoding(false).GetBytes(approved.Raw));
            if(FileHash(Path.Combine(stage,"manifest.txt"))!=manifestHash)throw new InvalidDataException("Manifest changed after validation.");
            var p=Process.Start(new ProcessStartInfo(updater,"--apply-manager-update "+Arg(stage)+" "+Arg(target)+" "+Process.GetCurrentProcess().Id+" "+manifestHash){UseShellExecute=false,WorkingDirectory=stage});
            if(p==null)throw new IOException("Could not start updater.");
        }
        // Only replaces listed manager files, never backups, game files or installed companion apps.
        public static string ApplyFiles(string target,string source,List<string> files){
            target=Path.GetFullPath(target);RequireNormal(target);RequireNormal(Path.Combine(target,"System"));
            if(!File.Exists(Path.Combine(target,"START.exe"))||!Directory.Exists(Path.Combine(target,"System")))throw new IOException("Manager installation not found.");
            var valid=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach(string f in files){
                if(!ValidName(f)||!valid.Add(f))throw new InvalidDataException("Unsafe update path.");
                string p=Path.Combine(target,f.Replace('/',Path.DirectorySeparatorChar));RequireNormal(p);
                if(Directory.Exists(p))throw new IOException("Update target is a directory: "+f);
                if(File.Exists(p)&&!Required.Contains(f,StringComparer.OrdinalIgnoreCase))throw new IOException("Unknown existing file will not be overwritten: "+f);
            }
            if(Required.Any(x=>!valid.Contains(x)))throw new InvalidDataException("Incomplete manager update.");
            string baseBackup=Path.Combine(target,"System","ManagerUpdateBackups");
            RequireNormal(baseBackup);Directory.CreateDirectory(baseBackup);
            string backup=Path.Combine(baseBackup,DateTime.Now.ToString("yyyyMMdd-HHmmss")+"-"+Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(backup);
            var changed=new List<string>();
            try{
                foreach(string f in files){
                    string rel=f.Replace('/',Path.DirectorySeparatorChar);
                    string to=Path.Combine(target,rel),from=Path.Combine(source,rel),save=Path.Combine(backup,rel);
                    RequireNormal(from);RequireNormal(to);
                    if(!File.Exists(from))throw new IOException("Missing staged file.");
                    if(File.Exists(to)){Directory.CreateDirectory(Path.GetDirectoryName(save));File.Copy(to,save,false);}
                    string tmp=to+".update-"+Guid.NewGuid().ToString("N");
                    File.Copy(from,tmp,false);
                    try{
                        if(FileHash(tmp)!=FileHash(from))throw new IOException("Copy verification failed.");
                        if(File.Exists(to))File.Replace(tmp,to,null);else File.Move(tmp,to);
                        changed.Add(f);
                        if(FileHash(to)!=FileHash(from))throw new IOException("Target verification failed.");
                    }finally{if(File.Exists(tmp))File.Delete(tmp);}
                }
                return backup;
            }catch{
                foreach(string f in changed.AsEnumerable().Reverse()){
                    string rel=f.Replace('/',Path.DirectorySeparatorChar),to=Path.Combine(target,rel),save=Path.Combine(backup,rel);
                    if(File.Exists(save))File.Copy(save,to,true);else if(File.Exists(to))File.Delete(to);
                }
                throw;
            }
        }
        public static void ApplyProcess(string[] args){
            try{
                if(args.Length!=5)throw new InvalidDataException("Invalid updater arguments.");
                string stage=Path.GetFullPath(args[1]),target=Path.GetFullPath(args[2]),exe=Path.Combine(target,"START.exe");
                if(!String.Equals(Path.GetDirectoryName(Application.ExecutablePath).TrimEnd('\\'),stage.TrimEnd('\\'),StringComparison.OrdinalIgnoreCase)||!Path.GetFileName(stage).StartsWith("EliteManagerUpdate-",StringComparison.Ordinal))throw new InvalidDataException("Invalid update staging directory.");
                RequireNormal(stage);RequireNormal(target);RequireNormal(exe);
                if(FileHash(exe)!=FileHash(Application.ExecutablePath))throw new InvalidDataException("Original manager identity changed.");
                int pid;if(!Int32.TryParse(args[3],out pid)||pid<=0)throw new InvalidDataException("Invalid parent ID.");
                Process p=null;try{p=Process.GetProcessById(pid);}catch(ArgumentException){}
                if(p!=null){using(p){if(!String.Equals(Path.GetFullPath(p.MainModule.FileName),exe,StringComparison.OrdinalIgnoreCase))throw new IOException("Parent process is not the manager.");if(!p.WaitForExit(30000))throw new IOException("Close the old manager first.");}}
                string manifestPath=Path.Combine(stage,"manifest.txt");
                if(!Regex.IsMatch(args[4],@"^[a-f0-9]{64}$")||FileHash(manifestPath)!=args[4])throw new InvalidDataException("Approved manifest was changed.");
                var m=Parse(File.ReadAllText(manifestPath));
                if(m.Version<=Assembly.GetExecutingAssembly().GetName().Version)throw new InvalidDataException("Not a newer version.");
                // The original manager has already required the independent GitHub digest
                // and verified the downloaded ZIP. The approved manifest hash is passed by
                // that manager, and ExtractVerified rechecks every package byte locally.
                // No network access is needed after the running manager is closed.
                string source=Path.Combine(stage,"verified-"+Guid.NewGuid().ToString("N"));
                var names=ExtractVerified(Path.Combine(stage,"package.zip"),source,m);
                string backup=ApplyFiles(target,source,names);
                Process.Start(new ProcessStartInfo(exe){UseShellExecute=true,WorkingDirectory=target});
                MessageBox.Show("Update "+m.Version.ToString(3)+" installed. / installiert.\nBackup / Sicherung: "+backup,"Elite All-in-One",MessageBoxButtons.OK,MessageBoxIcon.Information);
            }catch(Exception e){MessageBox.Show("Update stopped / gestoppt:\n"+e.Message,"Elite All-in-One",MessageBoxButtons.OK,MessageBoxIcon.Error);}
        }
    }
}
