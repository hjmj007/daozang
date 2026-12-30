using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Windows.Forms;
using System.Reflection;
using System.Threading.Tasks;
sealed class Setup : Form {
 readonly string home=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Programs","Daozang");
 Button install=new Button(){Text="安装",Width=110,Height=36,Left=310,Top=156};
 Label info=new Label(){AutoSize=false,Left=24,Top=73,Width=395,Height=75};
 Setup(){
 Text="安装道藏书阁";StartPosition=FormStartPosition.CenterScreen;
 ClientSize=new Size(450,220);FormBorderStyle=FormBorderStyle.FixedDialog;MaximizeBox=false;
 Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
 BackColor=Color.FromArgb(250,246,234); ForeColor=Color.FromArgb(24,63,56);
 Font=new Font("Microsoft YaHei UI",10);
 Controls.Add(new Label(){Text="道藏书阁   /   离线试用版  0.1.0",Left=22,Top=22,Width=420,Height=42,Font=new Font("Microsoft YaHei UI",17)});
 info.Text="为当前用户安装并创建桌面快捷方式。安装位置\r\n"+home;
 Controls.Add(info);Controls.Add(install);
 install.Click+=Run;
 }
 static void Shortcut(string exe){
 var shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
 string desktop=Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
 string link=Path.Combine(desktop,"道藏书阁.lnk");
 if(File.Exists(link))link=Path.Combine(desktop,"道藏书阁-"+DateTime.Now.ToString("yyyyMMddHHmmss")+".lnk");
 var shortcut=shell.GetType().InvokeMember("CreateShortcut",BindingFlags.InvokeMethod,null,shell,new object[]{link});
 var t=shortcut.GetType();
 t.InvokeMember("TargetPath",BindingFlags.SetProperty,null,shortcut,new object[]{exe});
 t.InvokeMember("WorkingDirectory",BindingFlags.SetProperty,null,shortcut,new object[]{Path.GetDirectoryName(exe)});
 t.InvokeMember("Save",BindingFlags.InvokeMethod,null,shortcut,null);
 }
 public static void Unpack(string place){
 Directory.CreateDirectory(place);
 using(var file=Assembly.GetExecutingAssembly().GetManifestResourceStream("bundle.zip"))
 using(var zip=new ZipArchive(file,ZipArchiveMode.Read)){
 foreach(var e in zip.Entries){
 var target=Path.GetFullPath(Path.Combine(place,e.FullName));
 if(!target.StartsWith(Path.GetFullPath(place)+Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase))throw new InvalidDataException();
 Directory.CreateDirectory(Path.GetDirectoryName(target));
 if(e.Name.Length>0)e.ExtractToFile(target,false);
 }}
 }
 async void Run(object sender,EventArgs e){
 install.Enabled=false;ControlBox=false;
 string place=Path.Combine(home,"0.1.0");
 try{
 info.Text="正在安装离线书库，请稍候…";
 if(Directory.Exists(place))place+="-"+DateTime.Now.ToString("yyyyMMddHHmmss");
 await Task.Run(()=>Unpack(place));
 string exe=Path.Combine(place,"Daozang.exe");
 Shortcut(exe);info.Text="安装完成。可通过桌面快捷方式打开。\r\n"+place;
 }catch(Exception ex){info.Text="安装未完成。"+ex.Message;}
 ControlBox=true;install.Text="关闭";install.Click-=Run;install.Click+=(a,b)=>Close();install.Enabled=true;
 }
 [STAThread] static void Main(string[] args){
 if(args.Length==2&&args[0]=="--verify-extract"){Unpack(Path.GetFullPath(args[1]));return;}
 Application.EnableVisualStyles();Application.Run(new Setup());
 }
}
