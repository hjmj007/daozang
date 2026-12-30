using System;
using System.IO;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;
sealed class Cabinet : Form {
 const string Dll="flutter_windows.dll";
 [DllImport(Dll)] static extern IntPtr FlutterDesktopEngineCreate(IntPtr properties);
 [DllImport(Dll)] static extern IntPtr FlutterDesktopViewControllerCreate(int w,int h,IntPtr engine);
 [DllImport(Dll)] static extern IntPtr FlutterDesktopViewControllerGetView(IntPtr ctl);
 [DllImport(Dll)] static extern IntPtr FlutterDesktopViewGetHWND(IntPtr view);
 [DllImport(Dll)] static extern void FlutterDesktopViewControllerDestroy(IntPtr ctl);
 [DllImport(Dll)] static extern void FlutterDesktopViewControllerForceRedraw(IntPtr ctl);
 [DllImport(Dll)][return:MarshalAs(UnmanagedType.I1)] static extern bool FlutterDesktopViewControllerHandleTopLevelWindowProc(IntPtr ctl,IntPtr h,uint m,IntPtr wp,IntPtr lp,out IntPtr result);
 [DllImport("user32.dll")] static extern IntPtr SetParent(IntPtr c,IntPtr p);
 [DllImport("user32.dll")] static extern bool MoveWindow(IntPtr h,int x,int y,int w,int height,bool repaint);
 [DllImport("user32.dll")] static extern IntPtr SetFocus(IntPtr h);
 [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
 IntPtr ctl,child;
 Cabinet(){
 Text="道藏书阁";StartPosition=FormStartPosition.CenterScreen;MinimumSize=new Size(420,570);
 ClientSize=new Size(Math.Min(1160,Screen.PrimaryScreen.WorkingArea.Width-60),Math.Min(810,Screen.PrimaryScreen.WorkingArea.Height-80));
 BackColor=Color.FromArgb(248,245,235);
 Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
 }
 protected override void OnLoad(EventArgs args){
 base.OnLoad(args);
 IntPtr props=Marshal.AllocHGlobal(256);
 Marshal.Copy(new byte[256],0,props,256);
 string[] paths={@"data\flutter_assets",@"data\icudtl.dat",@"data\app.so"};
 for(int i=0;i<3;i++)Marshal.WriteIntPtr(props,i*IntPtr.Size,Marshal.StringToHGlobalUni(Path.GetFullPath(paths[i])));
 IntPtr engine=FlutterDesktopEngineCreate(props);
 if(engine==IntPtr.Zero)throw new Exception("Flutter engine initialization failed");
 ctl=FlutterDesktopViewControllerCreate(ClientSize.Width,ClientSize.Height,engine);
 if(ctl==IntPtr.Zero)throw new Exception("Flutter view initialization failed");
 child=FlutterDesktopViewGetHWND(FlutterDesktopViewControllerGetView(ctl));
 SetParent(child,Handle);Fit();FlutterDesktopViewControllerForceRedraw(ctl);SetFocus(child);
 }
 void Fit(){if(child!=IntPtr.Zero&&ClientSize.Width>0&&ClientSize.Height>0)MoveWindow(child,0,0,ClientSize.Width,ClientSize.Height,true);}
 protected override void OnResize(EventArgs e){base.OnResize(e);Fit();}
 protected override void OnActivated(EventArgs e){base.OnActivated(e);if(child!=IntPtr.Zero)SetFocus(child);}
 protected override void WndProc(ref Message m){
 IntPtr ret;
 if(ctl!=IntPtr.Zero && FlutterDesktopViewControllerHandleTopLevelWindowProc(ctl,m.HWnd,(uint)m.Msg,m.WParam,m.LParam,out ret)){m.Result=ret;return;}
 base.WndProc(ref m);
 }
 protected override void OnFormClosed(FormClosedEventArgs args){var c=ctl;ctl=IntPtr.Zero;child=IntPtr.Zero;if(c!=IntPtr.Zero)FlutterDesktopViewControllerDestroy(c);base.OnFormClosed(args);}
 [STAThread] static void Main(){SetProcessDPIAware();Directory.SetCurrentDirectory(AppDomain.CurrentDomain.BaseDirectory);Application.EnableVisualStyles();Application.Run(new Cabinet());}
}
