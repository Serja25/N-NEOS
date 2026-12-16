'use strict';
const $=s=>document.querySelector(s);
const steps=[
 ['На другом экране откройте свой QR-код. На iPhone запустите НЕОСЬ и откройте сканер QR.','Отсканируйте код и при запросе укажите ту же почту. Если сайт открыт на iPhone, скачайте .conf и импортируйте его в WireGuard.','В НЕОСЬ нажмите на ядро портала. Разрешите iOS добавить VPN и проверьте статус подключения.'],
 ['Установите WireGuard и откройте свой профиль на сайте.','В приложении нажмите «+». Сканируйте QR-код с другого экрана или импортируйте скачанный файл .conf.','Назовите профиль, включите туннель и подтвердите запрос Android.'],
 ['Откройте личный профиль и скачайте файл NEOS.conf.','В WireGuard выберите импорт туннеля из файла и укажите NEOS.conf.','Выберите добавленный туннель и нажмите «Подключить».'],
 ['Скачайте файл NEOS.conf для отдельного профиля роутера.','В веб-панели Keenetic откройте «Другие подключения» и импортируйте файл в разделе WireGuard.','Для выхода через VPN включите соответствующую опцию в профиле. Убедитесь, что для нужных устройств выбран этот туннель.']
];
const tabs=[...document.querySelectorAll('.tabs button')];
function choose(n){
 tabs.forEach((b,i)=>b.setAttribute('aria-pressed',String(i===n)));
 $('#steps').replaceChildren(...steps[n].map(s=>{const li=document.createElement('li');li.textContent=s;return li}));
}
tabs.forEach((b,i)=>b.onclick=()=>choose(i));
choose(0);
const menu=$('#menu');
function toggle(open){$('#links').classList.toggle('open',open);menu.setAttribute('aria-expanded',String(open));menu.textContent=open?'×':'☰'}
menu.onclick=()=>toggle(!$('#links').classList.contains('open'));
$('#links').onclick=()=>toggle(false);
const modal=$('#access'),mail=$('#mail'),verify=$('#verify'),result=$('#result');
let challenge,url,controller,mode,timeout;
function show(section,title){
 $('#error').textContent='';$('#heading').textContent=title;
 for(const el of [mail,verify,result])el.hidden=el!==section;
 section.querySelector('input')?.focus();
}
function begin(){
 challenge=null;verify.reset();$('#prompt').textContent=mode==='login'?'Подтвердите почту, чтобы открыть ранее выданный профиль.':'Пришлём код подтверждения. После ввода кода вы получите один личный профиль WireGuard.';
 show(mail,mode==='login'?'Вход в НЕОСЬ':'Получить доступ');
}
document.querySelectorAll('[data-start]').forEach(b=>b.onclick=()=>{
 toggle(false);mode=b.dataset.start;modal.showModal();begin();
 if(location.protocol==='file:'){$('#error').textContent='Предпросмотр сайта. Отправка писем ещё не подключена.';mail.querySelector('button').disabled=true;}
});
function clearProfile(){
 clearTimeout(timeout);controller?.abort();controller=null;
 if(url)URL.revokeObjectURL(url);
 $('#download').removeAttribute('href');$('#image').removeAttribute('src');$('#server').textContent='';
 url=null;mail.reset();verify.reset();challenge=null;result.hidden=true;$('#destination').textContent='';
}
$('#close').onclick=()=>modal.close();
$('#back').onclick=begin;
modal.addEventListener('close',clearProfile);
window.addEventListener('pagehide',()=>{modal.close();clearProfile()});
$('#help').onclick=()=>{modal.close();location.hash='guide'};
async function send(form,route,body,done){
 if(controller)return;
 if(location.protocol==='file:')return;
 const task=controller=new AbortController();
 const limit=setTimeout(()=>task.abort(),45000);
 const btn=form.querySelector('.primary');
 btn.disabled=$('#back').disabled=true;
 $('#error').textContent='';
 try{
  const r=await fetch('/api/site/'+route,{method:'POST',headers:{'Content-Type':'application/json'},credentials:'omit',cache:'no-store',body:JSON.stringify(body),signal:task.signal});
  const data=await r.json().catch(()=>({}));
  if(controller!==task)return;
  if(!r.ok||!data.ok)throw Error(data.message||'Сервис временно недоступен. Попробуйте позже.');
  done(data);
 }catch(e){if(controller===task)$('#error').textContent=e.name==='AbortError'||e instanceof TypeError?'Нет ответа от сервера. Попробуйте ещё раз.':e.message}
 finally{clearTimeout(limit);if(controller===task)controller=null;btn.disabled=$('#back').disabled=false}
}
mail.onsubmit=e=>{
 e.preventDefault();const email=mail.elements.email.value.trim();
 send(mail,'start',{email,login:mode==='login'},data=>{
  challenge=data.challenge;$('#destination').textContent='Код отправлен на '+email+'. Он действует 10 минут.';show(verify,'Проверьте почту');
 });
};
verify.onsubmit=e=>{
 e.preventDefault();
 send(verify,'verify',{challenge,code:verify.elements.code.value},data=>{
  verify.reset();$('#server').textContent=data.server+' · WireGuard';
  $('#image').src=data.qr;
  url=URL.createObjectURL(new Blob([data.config],{type:'application/octet-stream'}));$('#download').href=url;
  show(result,'Ваш профиль');timeout=setTimeout(()=>modal.close(),300000);
 });
};
