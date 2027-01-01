using System;
using System.IO;
using System.Diagnostics;
using System.Text;
using System.Windows;
using System.Threading.Tasks;
using System.Security.Cryptography;

partial class Neos {
 class Offer { public int Build{get;set;} public string Version{get;set;} public string Path{get;set;} public string Sha256{get;set;} public string Ru{get;set;} public string En{get;set;} }
 Offer available;
 bool updating,fetching;
 DateTime nextCheck;
 System.Windows.Forms.NotifyIcon updateIcon;
 static Offer ReadOffer(string hash){
  var info=new ProcessStartInfo(engine,hash==null?"updates":"download "+hash){UseShellExecute=false,CreateNoWindow=true,RedirectStandardOutput=true,StandardOutputEncoding=Encoding.UTF8,WorkingDirectory=Path.GetDirectoryName(engine)};
  using(var p=Process.Start(info)){
   var text=ReadWorker(p,hash==null?25000:215000);
   return new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<Offer>(text);
  }
 }
 void UpdateButton(){
  var btn=Btn("UpdatePC");
  btn.IsEnabled=!updating;
  btn.Content=fetching?Tr("Загрузка…","Downloading…"):updating?Tr("Проверка…","Checking…"):available!=null?Tr("Обновить до ","Update to ")+available.Version:Tr("Обновления","Updates");
 }
 string Changes(Offer o){return english?o.En:o.Ru;}
 void Notify(Offer o){
  try{
   var dir=Path.GetDirectoryName(home);
   var mark=Path.Combine(dir,"last-update-notice.txt");
   if(File.Exists(mark)&&File.ReadAllText(mark)==o.Sha256)return;
   if(updateIcon==null){
    updateIcon=new System.Windows.Forms.NotifyIcon{Icon=System.Drawing.Icon.ExtractAssociatedIcon(app.Location),Visible=true,Text="НЕОСЬ VPN"};
    updateIcon.BalloonTipClicked+=delegate{window.Dispatcher.BeginInvoke(new Action(delegate{window.WindowState=WindowState.Normal;window.Activate();CheckUpdate(true);}));};
   }
   updateIcon.ShowBalloonTip(10000,Tr("Доступна НЕОСЬ ","NEOS update ")+o.Version,Changes(o),System.Windows.Forms.ToolTipIcon.Info);
   Directory.CreateDirectory(dir);File.WriteAllText(mark,o.Sha256);
  }catch(Exception){}
 }
 async void CheckUpdate(bool manual){
  if(updating||!window.IsVisible||(!manual&&DateTime.UtcNow<nextCheck))return;
  if(String.IsNullOrEmpty(device)){
   if(manual)MessageBox.Show(window,Tr("Сначала привяжите ПК к панели по электронной почте.","Link this PC to the panel by email first."),"НЕОСЬ");
   return;
  }
  updating=true;UpdateButton();
  nextCheck=DateTime.UtcNow.AddMinutes(15);
  try{
   var o=await Task.Run(()=>ReadOffer(null));
   if(!window.IsVisible||String.IsNullOrEmpty(device))return;
   available=o.Build>app.GetName().Version.Revision?o:null;
   if(available==null){
    if(manual)MessageBox.Show(window,Tr("Установлена актуальная версия.","You’re up to date."),"НЕОСЬ");
    return;
   }
   if(!manual){Notify(o);return;}
   if(child!=null){MessageBox.Show(window,Changes(o)+"\n\n"+Tr("Перед установкой отключите VPN.","Disconnect VPN before installing."),"НЕОСЬ "+o.Version);return;}
   if(MessageBox.Show(window,Changes(o)+"\n\n"+Tr("Скачать и установить обновление? НЕОСЬ закроется. Windows попросит подтвердить установку.","Download and install? NEOS will close. Confirm installation in Windows."),"НЕОСЬ "+o.Version+" ("+o.Build+")",MessageBoxButton.YesNo,MessageBoxImage.Question,MessageBoxResult.No)!=MessageBoxResult.Yes)return;
   fetching=true;UpdateButton();
   var file=await Task.Run(()=>ReadOffer(o.Sha256));
   if(!window.IsVisible||child!=null||file.Sha256!=o.Sha256||file.Build!=o.Build||!String.Equals(Path.GetExtension(file.Path),".msi",StringComparison.OrdinalIgnoreCase))throw new InvalidDataException();
   using(var stream=File.OpenRead(file.Path))using(var sha=SHA256.Create()){
    if(BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","").ToLowerInvariant()!=o.Sha256)throw new InvalidDataException();
    Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,"msiexec.exe"),"/i \""+file.Path+"\" /norestart"){UseShellExecute=false,WorkingDirectory=Environment.SystemDirectory});
   }
   window.Close();
  }catch(Exception){
   if(manual&&window.IsVisible)MessageBox.Show(window,Tr("Не удалось получить или проверить обновление. Повторите позже.","Could not retrieve or verify the update. Try again later."),"НЕОСЬ");
  }finally{updating=fetching=false;UpdateButton();}
 }
}
