using System;
using System.IO;
using System.Text;
using System.Diagnostics;
using System.Reflection;
using System.Security.Cryptography;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using System.Text.RegularExpressions;
using Microsoft.Win32;

[assembly: AssemblyTitle("НЕОСЬ VPN")]
[assembly: AssemblyProduct("НЕОСЬ")]
[assembly: AssemblyVersion("1.0.18.34")]
[assembly: AssemblyFileVersion("1.0.18.34")]

public class Profile {
 public string Id {get;set;}
 public bool Cloud {get{return Id!=null&&Id.Length==36;}}
 public string Label {get;set;}
 public string Address {get;set;}
}
partial class Neos {
 static readonly Assembly app=Assembly.GetExecutingAssembly();
 static string home=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"NEOS","Profiles");
 static string engine;
 static string NewId(){return Guid.NewGuid().ToString("N");}
 static Stream Resource(string name){return app.GetManifestResourceStream(name);}
 static string ReadWorker(Process p,int timeout){
  // Drain stdout while waiting, including replies larger than the pipe buffer.
  var read=p.StandardOutput.ReadToEndAsync();
  var clock=Stopwatch.StartNew();
  if(!p.WaitForExit(timeout)){
   try{p.Kill();}catch(InvalidOperationException){}
   throw new TimeoutException();
  }
  if(p.ExitCode!=0||!read.Wait(Math.Max(0,timeout-(int)clock.ElapsedMilliseconds)))throw new IOException();
  return read.Result;
 }
 static string Inspect(byte[] raw){
  if(raw.Length==0||raw.Length>65536)throw new InvalidDataException();
  var start=new ProcessStartInfo(engine,"check"){CreateNoWindow=true,UseShellExecute=false,RedirectStandardInput=true,RedirectStandardOutput=true,WorkingDirectory=Path.GetDirectoryName(engine)};
  using(var p=Process.Start(start)){
   using(var input=p.StandardInput.BaseStream){input.Write(raw,0,raw.Length);}
   string text=ReadWorker(p,5000).Trim();
   if(!Regex.IsMatch(text,@"\A(AWG|WG) [a-zA-Z0-9.:\[\]_-]{1,263}\z"))throw new InvalidDataException();
   return text;
  }
 }
 static string PathFor(string id){return Path.Combine(home,id+".bin");}
 static Profile Parse(string id,byte[] raw){
  var parts=Inspect(raw).Split(' ');
  return new Profile{Id=id,Label=parts[0]=="AWG"?"AmneziaWG 3.1":"WireGuard" ,Address=parts[1]};
 }
 static Profile Save(byte[] raw){
  var item=Parse(NewId(),raw);
  var enc=ProtectedData.Protect(raw,null,DataProtectionScope.CurrentUser);
  using(var f=new FileStream(PathFor(item.Id),FileMode.CreateNew,FileAccess.Write)){f.Write(enc,0,enc.Length);}
  return item;
 }
 Window window;
 ListBox list;
 DispatcherTimer timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(450)};
 Process child;
 EventWaitHandle stop,ready;
 static string directFile=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"NEOS","direct-ru.enabled");
 bool direct=File.Exists(directFile);
 bool english,stopping,online;
 string error="";
 T Find<T>(string id) where T:class{return (T)window.FindName(id);}
 Button Btn(string id){return Find<Button>(id);}
 void Text(string id,string text){Find<TextBlock>(id).Text=text;}
 string Tr(string ru,string en){return english?en:ru;}
 Profile Current{get{return list.SelectedItem as Profile;}}
 void View(){
  bool busy=child!=null;
  var item=Current;
  Btn("Direct").IsEnabled=!busy;
  Btn("Direct").Content=direct?Tr("✓ Сети РФ напрямую","✓ Direct RU networks"):Tr("Всё через VPN","Full VPN");
  Btn("Direct").ToolTip=Tr("Переключить маршрутизацию российских сетей","Toggle routing for Russian IP networks");
  Btn("About").Content=Tr("О программе","About");
  Btn("Lang").Content=english?"RU":"EN";
  Btn("Add").Content=Tr("＋  Добавить .conf","＋  Import .conf");
  Btn("Delete").Content=Tr("Удалить с ПК","Remove from PC");
  Btn("Delete").Visibility=item==null?Visibility.Collapsed:Visibility.Visible;
  Btn("Delete").IsEnabled=Btn("Add").IsEnabled=list.IsEnabled=!busy;
  Btn("Connect").IsEnabled=Btn("Portal").IsEnabled=!stopping;
  Btn("Connect").Content=busy?Tr("Отключить","Disconnect"):item==null?Tr("Добавить профиль","Add profile"):Tr("Подключить","Connect");
  Btn("Portal").ToolTip=Btn("Connect").Content;
  System.Windows.Automation.AutomationProperties.SetName(Btn("Portal"),Btn("Connect").Content.ToString());
  Text("TitleList",Tr("Серверы","Servers")+"   ·   "+list.Items.Count);
  Text("Empty",Tr("Привяжите ПК по почте для получения профилей или добавьте файл .conf.","Link this PC by email to receive profiles or import a .conf file."));
  Find<TextBlock>("Empty").Visibility=list.Items.Count==0?Visibility.Visible:Visibility.Collapsed;
  Text("Remote",item==null?"WireGuard    /    AmneziaWG 3.1":(item.Label=="WireGuard"||item.Label.StartsWith("WG ")?"WG":"AWG")+"   ·   "+item.Address);
  Text("State",stopping?Tr("Отключение…","Disconnecting…"):online?Tr("Подключено","Connected"):busy?Tr("Подключение…","Connecting…"):Tr("VPN отключён","VPN is off"));
  Find<TextBlock>("State").Foreground=online?Brushes.Aquamarine:Brushes.White;
  Text("Hint",error!=""?error:stopping?Tr("Завершаем сеанс","Closing the session"):online?Tr("VPN-сервер подтвердил соединение","VPN handshake confirmed"):busy?Tr("Ожидаем ответ VPN-сервера","Waiting for the VPN server"):item==null?Tr("Добавьте сервер для подключения","Add a server to connect"):Tr("Нажмите на портал для подключения","Click the portal to connect"));
  Find<TextBlock>("Hint").Foreground=error==""?Brushes.LightSteelBlue:Brushes.LightSalmon;
  AirView();
  Text("Note",device==""?Tr("Профили зашифрованы для вашей учётной записи Windows","Profiles encrypted for your Windows account"):Tr("Проверяем новые профили каждую минуту","Checking for profiles every minute"));
 }
 void Import(){
  var picker=new OpenFileDialog{Filter="WireGuard / AmneziaWG (*.conf)|*.conf",CheckFileExists=true};
  if(picker.ShowDialog(window)!=true)return;
  try{
   if(new FileInfo(picker.FileName).Length>65536)throw new InvalidDataException();
   byte[] raw=Encoding.UTF8.GetBytes(File.ReadAllText(picker.FileName, new UTF8Encoding(false,true)));
   var item=Save(raw);error="";list.Items.Add(item);list.SelectedItem=item;list.ScrollIntoView(item);
  }catch(Exception){error=Tr("Нужен файл .conf с одним сервером, маршрутами IPv4 и IPv6 и без скриптов.","Use a .conf with one peer, both IPv4 and IPv6 default routes and no scripts.");}
  View();
 }
 void Delete(){
  var item=Current;if(item==null||child!=null)return;
  if(item.Cloud){
   if(!syncing&&MessageBox.Show(window,Tr("Отозвать доступ этого ПК через панель? Если узел отключён, панель повторит запрос позже.","Revoke this PC profile through the panel? Offline servers will be retried.")+"\n"+item.Address,"НЕОСЬ",MessageBoxButton.YesNo,MessageBoxImage.Question,MessageBoxResult.No)==MessageBoxResult.Yes)Air("revoke","",item.Id);
   return;
  }
  if(MessageBox.Show(window,Tr("Удалить профиль только с этого ПК? Доступ на сервере сохранится.","Remove only this local profile? Server access will remain active.")+"\n\n"+item.Address,"НЕОСЬ",MessageBoxButton.YesNo,MessageBoxImage.Question,MessageBoxResult.No)!=MessageBoxResult.Yes)return;
  try{File.Delete(PathFor(item.Id));list.Items.Remove(item);if(list.Items.Count>0)list.SelectedIndex=0;error="";}
  catch(Exception){error=Tr("Не удалось удалить профиль","Couldn't remove the profile");}
  View();
 }
 void Toggle(){
  if(fetching)return;
  if(child!=null){stopping=true;stop.Set();View();return;}
  if(syncing&&Current!=null&&Current.Cloud)return;
  if(Current==null){Import();return;}
  error="";
  string id=NewId(),prefix=@"Local\Neos"+id;
  try{
   stop=new EventWaitHandle(false,EventResetMode.ManualReset,prefix+"Stop");
   ready=new EventWaitHandle(false,EventResetMode.ManualReset,prefix+"Ready");
   child=Process.Start(new ProcessStartInfo(engine,"connect "+Current.Id+" "+id+" "+Process.GetCurrentProcess().Id+(direct?" direct-ru":"")){UseShellExecute=false,CreateNoWindow=true,WorkingDirectory=Environment.SystemDirectory});
   timer.Start();
  }catch(Exception){Finish();error=Tr("Не удалось запустить модуль подключения.","Could not start the connection module.");}
  View();
 }
 void Finish(){
  timer.Stop();if(stop!=null)stop.Dispose();if(ready!=null)ready.Dispose();if(child!=null)child.Dispose();
  stop=ready=null;child=null;online=stopping=false;
 }
 void Tick(){
  if(child.HasExited){
   int code=child.ExitCode;
   if(!stopping)error=code==8?Tr("Сервер не ответил. Проверьте профиль и сеть.","No handshake. Check your profile and network."):
    code==3?Tr("Используйте ту же учётную запись Windows.","Use the same Windows account."):
    code==12?Tr("Служба НЕОСЬ недоступна. Проверьте установку.","NEOS service unavailable. Check installation."):
    code==13?Tr("Нет доступа к службе НЕОСЬ.","Access to NEOS service denied."):
    code==4?Tr("Проверьте настройки профиля VPN.","Check the VPN profile settings."):
    code==9?Tr("Туннель занят. Проверьте другие окна НЕОСЬ.","Tunnel busy. Check other NEOS windows."):
    code==10?Tr("Windows не разрешила управление службой VPN.","Windows denied VPN service access."):
    code==11?Tr("Windows завершает работу службы. Повторите через несколько секунд.","Service is closing. Try again in a few seconds."):
    code==6?Tr("Windows не создала службу VPN. Код 6.","Windows could not create the VPN service. Code 6."):
    Tr("Не удалось открыть туннель. Код ","Tunnel unavailable. Code ")+code;
   Finish();View();return;
  }
  bool ok=ready.WaitOne(0);if(online!=ok){online=ok;View();}
 }
 string device="",syncNote="";
 bool syncing;
 DispatcherTimer refresh=new DispatcherTimer{Interval=TimeSpan.FromSeconds(60)};
 class Reply {public string Device {get;set;} public string Code {get;set;} public Profile[] Profiles {get;set;}}
 static Reply Ask(string action,string email,string id){
  var json=new System.Web.Script.Serialization.JavaScriptSerializer();
  var start=new ProcessStartInfo(engine,"air"){CreateNoWindow=true,UseShellExecute=false,RedirectStandardInput=true,RedirectStandardOutput=true,StandardOutputEncoding=Encoding.UTF8,WorkingDirectory=Path.GetDirectoryName(engine)};
  using(var p=Process.Start(start)){
   var b=Encoding.UTF8.GetBytes(json.Serialize(new {Action=action,Email=email,ID=id}));
   using(var input=p.StandardInput.BaseStream){input.Write(b,0,b.Length);}
   return Decode(ReadWorker(p,60000));
  }
 }
 static Reply Decode(string text){
  var data=new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<Reply>(text);
  if(data==null||data.Profiles==null)throw new InvalidDataException();
  foreach(Profile p in data.Profiles)if(!p.Cloud||String.IsNullOrEmpty(p.Address)||String.IsNullOrEmpty(p.Label))throw new InvalidDataException();
  return data;
 }
 bool SameProfiles(Profile[] profiles){
  int i=0;
  foreach(Profile p in list.Items){
   if(!p.Cloud)continue;
   if(i>=profiles.Length)return false;
   var q=profiles[i++];
   if(p.Id!=q.Id||p.Address!=q.Address||p.Label!=q.Label)return false;
  }
  return i==profiles.Length;
 }
 async void Air(string action,string email="",string id=""){
  if(syncing)return;
  syncing=true;
  try{
   AirView();
   var reply=await System.Threading.Tasks.Task.Run(()=>Ask(action,email,id));
   device=reply.Device;
   string selected=Current==null?"":Current.Id;
   int count=0;
   if(!SameProfiles(reply.Profiles)){
   int index=list.SelectedIndex;
   var before=new System.Collections.Generic.HashSet<string>();
   for(int i=list.Items.Count-1;i>=0;i--){
    var it=(Profile)list.Items[i];if(it.Cloud){before.Add(it.Id);list.Items.RemoveAt(i);}
   }
   foreach(var p in reply.Profiles){list.Items.Add(p);if(!before.Contains(p.Id))count++;}
   foreach(Profile item in list.Items)if(item.Id==selected){list.SelectedItem=item;break;}
   if(Current==null&&list.Items.Count>0)list.SelectedIndex=Math.Min(Math.Max(index,0),list.Items.Count-1);
   if(child!=null&&selected!=""&&(Current==null||Current.Id!=selected)){stop.Set();stopping=true;}
   }
   int missing;
   if(reply.Code!=null&&reply.Code.StartsWith("partial:",StringComparison.Ordinal)&&int.TryParse(reply.Code.Substring(8),out missing)&&missing>0){
    syncNote=Tr("Получено: ","Received: ")+reply.Profiles.Length+Tr(". Нужна повторная выдача: ",". Reissue needed: ")+missing;
   }else switch(reply.Code){
    case "400":syncNote=Tr("Проверьте почту","Check your email address");break;
    case "401":syncNote=Tr("Привязка отключена","Device unlinked");break;
    case "409":syncNote=Tr("Панель отклонила привязку","Registration declined");break;
    case "429":syncNote=Tr("Повторите позже","Try again later");break;
    case "pending":syncNote=Tr("Сохранено. Повторим подтверждение","Saved. Retrying receipt");break;
    case "queued":syncNote=Tr("Отзыв в очереди панели","Revocation pending");break;
    case "revoked":syncNote=Tr("Доступ отозван","Access revoked");break;
    case "":syncNote=action=="list"?"":count>0?Tr("Новых профилей: ","New profiles: ")+count:Tr("Обновлено в ","Synced at ")+DateTime.Now.ToString("HH:mm");break;
    default:syncNote=Tr("Нет синхронизации. Повторите позже","Sync failed. Try again later");break;
   }
  }catch(Exception){syncNote=Tr("Ошибка синхронизации","Sync error");}
  finally{syncing=false;View();}
  if(action=="list"&&device!="")Air("sync");
  if(device!="")CheckUpdate(false);else available=null;
 }
 void AirView(){
  UpdateButton();
  Btn("Sync").Content=syncing?Tr("Ожидание…","Syncing…"):device==""?Tr("Привязать ПК","Link PC"):Tr("Обновить","Refresh");
  Btn("Sync").IsEnabled=!syncing;
  Btn("Connect").IsEnabled=Btn("Portal").IsEnabled=!stopping&&(child!=null||!syncing||Current==null||!Current.Cloud);
  Text("Device",device==""?Tr("Веб-панель","Web panel"):"Windows · "+device);
  Text("SyncNote",syncNote);
  Find<TextBlock>("SyncNote").Visibility=syncNote==""?Visibility.Collapsed:Visibility.Visible;
  if(Current!=null&&Current.Cloud){Btn("Delete").Content=Tr("Отозвать профиль","Revoke profile");Btn("Delete").IsEnabled=!syncing&&child==null;}
 }
 void Link(){
  if(device!=""){Air("sync");return;}
  var dialog=new Window{Owner=window,WindowStartupLocation=WindowStartupLocation.CenterOwner,Width=420,SizeToContent=SizeToContent.Height,ResizeMode=ResizeMode.NoResize,Background=window.Background,Foreground=Brushes.White,Title=Tr("Привязать ПК","Link PC")};
  var body=new StackPanel{Margin=new Thickness(24)};
  var email=new TextBox{MaxLength=254,Padding=new Thickness(10),Margin=new Thickness(0,14,0,14),FontSize=16};
  var submit=new Button{Content=Tr("Привязать ПК","Link PC"),IsDefault=true,Style=Btn("Add").Style};
  body.Children.Add(new TextBlock{Text=Tr("Введите почту из веб-панели НЕОСЬ. После привязки сверьте номер ПК с получателем в панели.","Enter your NEOS account email. Match the PC number with the recipient in the panel."),FontSize=15,TextWrapping=TextWrapping.Wrap});
  body.Children.Add(email);body.Children.Add(submit);dialog.Content=body;
  submit.Click+=delegate{if(email.Text.Contains("@"))dialog.DialogResult=true;else email.Focus();};
  dialog.Loaded+=delegate{email.Focus();};
  if(dialog.ShowDialog()==true)Air("enroll",email.Text.Trim());
 }
 Neos(){
  using(var xml=Resource("ui"))window=(Window)XamlReader.Load(xml);
  var version=Assembly.GetExecutingAssembly().GetName().Version;
  Text("AppVersion","Windows  x64    ·    "+version.ToString(3)+"  ("+version.Revision+")");
  var image=new BitmapImage();image.BeginInit();image.DecodePixelWidth=384;image.CacheOption=BitmapCacheOption.OnLoad;
  using(var png=Resource("logo")){image.StreamSource=png;image.EndInit();}
  image.Freeze();Find<Image>("Logo").Source=image;
  list=Find<ListBox>("Servers");
  Directory.CreateDirectory(home);
  foreach(var file in Directory.GetFiles(home,"*.bin")){
   string id=Path.GetFileNameWithoutExtension(file);
   if(!Regex.IsMatch(id,@"\A[a-f0-9]{32}\z"))continue;
   try{if(new FileInfo(file).Length>131072)throw new InvalidDataException();
    list.Items.Add(Parse(id,ProtectedData.Unprotect(File.ReadAllBytes(file),null,DataProtectionScope.CurrentUser)));
   }catch(Exception){error="Не удалось прочитать один из профилей.";}
  }
  if(list.Items.Count>0)list.SelectedIndex=0;
  list.SelectionChanged+=delegate{error="";View();};
  Btn("About").Click+=delegate{
   using(var reader=new StreamReader(Resource("notices"))){
    var about=new Window{Owner=window,WindowStartupLocation=WindowStartupLocation.CenterOwner,Width=580,Height=440,Title="НЕОСЬ 1.0.18 (34)",Content=new TextBox{IsReadOnly=true,TextWrapping=TextWrapping.Wrap,VerticalScrollBarVisibility=ScrollBarVisibility.Auto,Padding=new Thickness(16),Text=reader.ReadToEnd()}};
    about.ShowDialog();
   }
  };
  Btn("Add").Click+=delegate{Import();};
  Btn("Delete").Click+=delegate{Delete();};
  Btn("Connect").Click+=delegate{Toggle();};
  Btn("Portal").Click+=delegate{Toggle();};
  Btn("Direct").Click+=delegate{
   if(child!=null)return;
   if(!direct&&MessageBox.Show(window,Tr("Направлять трафик на российские IP в обход VPN? Сайты и приложения на этих IP увидят ваш обычный адрес. При сбое туннеля блокировка внешнего трафика может не работать.","Route Russian IP networks directly? These destinations see your real IP. Traffic blocking on VPN failure may not work."),"НЕОСЬ",MessageBoxButton.YesNo,MessageBoxImage.Question)!=MessageBoxResult.Yes)return;
   try{
    if(direct)File.Delete(directFile);
    else {Directory.CreateDirectory(Path.GetDirectoryName(directFile));File.WriteAllText(directFile,"1");}
    direct=!direct;View();
   }catch(Exception){MessageBox.Show(window,Tr("Не удалось сохранить настройку","Could not save setting"),"НЕОСЬ");}
  };
  Btn("Lang").Click+=delegate{english=!english;error="";View();};
  Btn("UpdatePC").Click+=delegate{CheckUpdate(true);};
  Btn("Sync").Click+=delegate{Link();};
  refresh.Tick+=delegate{if(device!="")Air("sync");};
  window.ContentRendered+=delegate{if(!refresh.IsEnabled){refresh.Start();Air("list");}};
  timer.Tick+=delegate{Tick();};
  window.Closing+=delegate{refresh.Stop();if(updateIcon!=null)updateIcon.Dispose();if(stop!=null)stop.Set();};
  View();
 }
 static int Test(){
  string path=Path.Combine(Path.GetTempPath(),"neos-check-"+NewId());home=path;
  var raw=Encoding.UTF8.GetBytes("[Interface]\nPrivateKey = "+Convert.ToBase64String(Generate())+"\nAddress = 10.77.0.3/32\nDNS = 1.1.1.1\n[Peer]\nPublicKey = "+Convert.ToBase64String(Generate())+"\nEndpoint = 192.0.2.1:51820\nAllowedIPs = 0.0.0.0/0, ::/0\nPersistentKeepalive = 25\n");
  Directory.CreateDirectory(path);
  try{
   var item=Save(raw);
   var ui=new Neos();
   var awg=Encoding.UTF8.GetString(raw).Replace("[Peer]","Jc = 4\nJmin = 15\nJmax = 60\nS1 = 14\nS2 = 22\nH1 = 100-120\nH2 = 201-230\nH3 = 302-322\nH4 = 400-520\nHeaderProtectionKey = "+Convert.ToBase64String(Generate())+"\n[Peer]");
   var second=Save(Encoding.UTF8.GetBytes(awg.Replace("192.0.2.1:51820","198.51.100.2:5858")));
   if(second.Label!="AmneziaWG 3.1")return 13;
   ui.list.Items.Add(second);ui.list.SelectedItem=second;ui.list.SelectedIndex=0;
   if(ui.list.Items.Count!=2)return 14;
   if(ui.Current==null||ui.Current.Id!=item.Id||ui.Current.Address!="192.0.2.1:51820")return 11;
   ui.window.Measure(new Size(870,590));ui.window.Arrange(new Rect(0,0,870,590));ui.window.UpdateLayout();
   var reply=Decode(@"{""Device"":""1234ABCD"",""Code"":"""",""Profiles"":[{""ID"":""a2535574-e55b-49e1-9d6d-0366f3183307"",""Label"":""AWG · Тест"",""Address"":""192.0.2.3:5858""}]}");
   ui.device=reply.Device;
   ui.list.Items.Add(reply.Profiles[0]);ui.list.SelectedItem=reply.Profiles[0];ui.View();
   if(!ui.SameProfiles(reply.Profiles)||ui.SameProfiles(new Profile[0]))return 16;
   if(ui.SameProfiles(new[]{new Profile{Id=reply.Profiles[0].Id,Address="changed",Label=reply.Profiles[0].Label}}))return 17;
   if(ui.Current.Id!=reply.Profiles[0].Id||ui.Btn("Delete").Content.ToString()!="Отозвать профиль"||ui.Btn("Sync").Content.ToString()!="Обновить")return 15;
   if(Environment.GetEnvironmentVariable("NEOS_PREVIEW")=="1"){
    var layout=(FrameworkElement)ui.window.Content;
    layout.Measure(new Size(870,555));layout.Arrange(new Rect(0,0,870,555));layout.UpdateLayout();
    var bmp=new RenderTargetBitmap(870,555,96,96,PixelFormats.Pbgra32);
    var visual=new DrawingVisual();
    using(var dc=visual.RenderOpen()){dc.DrawRectangle(ui.window.Background,null,new Rect(0,0,870,555));dc.DrawRectangle(new VisualBrush(layout),null,new Rect(24,18,822,521));}
    bmp.Render(visual);
    var png=new PngBitmapEncoder();png.Frames.Add(BitmapFrame.Create(bmp));
    using(var dest=File.Create("preview.png"))png.Save(dest);
   }
   ui.Btn("Lang").RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
   if(ui.Btn("Connect").Content.ToString()!="Connect")return 12;
   ui.window.Close();
   return 0;
  }finally{foreach(var f in Directory.GetFiles(path,"*.bin"))File.Delete(f);Directory.Delete(path);}
 }
 static byte[] Generate(){byte[] b=new byte[32];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(b);return b;}
 [STAThread] static int Main(string[] args){
  bool test=args.Length==1&&args[0]=="/test";

  try{

   engine=Path.Combine(Path.GetDirectoryName(app.Location),"engine.exe");
   if(!File.Exists(engine))throw new FileNotFoundException();
   if(test)return Test();
   bool owner;
   using(var single=new Mutex(true,@"Local\NeosWindowsAir",out owner)){
    if(!owner){MessageBox.Show("НЕОСЬ уже открыта.","НЕОСЬ");return 0;}
    var gui=new Application();return gui.Run(new Neos().window);
   }
  }catch(Exception ex){
   if(test)Console.Error.WriteLine(ex.ToString());else MessageBox.Show("Не удалось запустить НЕОСЬ. Проверьте доступ к папке приложения.","НЕОСЬ");
   return 10;
  }
 }
}
