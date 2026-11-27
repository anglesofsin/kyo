"""Real Kyo keyboard/mouse flows on disposable Xvfb and profile.
Requires built Kyo, Xvfb, xdotool and ImageMagick. Never uses the user display.
Choose/remove the output directory explicitly before repeating a run.
"""
import argparse,os,signal,subprocess,tempfile,time,runpy,http.server,threading,json
from pathlib import Path
fixture=runpy.run_path('Shell/tests/browser_smoke.py')['Fixture']
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),fixture)
threading.Thread(target=server.serve_forever,daemon=True).start()
parser=argparse.ArgumentParser()
parser.add_argument('--output',type=Path,default=Path('output/kyo-browser-flows'))
out=parser.parse_args().output;out.mkdir(parents=True,exist_ok=False)
r,w=os.pipe()
with (out/'display.log').open('wb') as log:
 x=subprocess.Popen(['Xvfb','-displayfd',str(w),'-screen','0','1440x1000x24','-nolisten','tcp'],pass_fds=(w,),stdout=log,stderr=log)
os.close(w);display=os.read(r,32).decode().strip();os.close(r)
env={**os.environ,'DISPLAY':':'+display,'QT_QPA_PLATFORM':'xcb','KYO_UI_GPU':'0','KYO_ENABLE_GPU':'0','LIBGL_ALWAYS_SOFTWARE':'1','QSG_INFO':'1'}
with tempfile.TemporaryDirectory(prefix='kyo-window-') as profile:
 with (out/'browser.log').open('wb') as log:
  p=subprocess.Popen([str(Path(__file__).resolve().parents[2] / 'Shell' / 'run-kyo'),'--profile-path='+profile],env=env,stdout=log,stderr=log,start_new_session=True)
 try:
  time.sleep(8)
  assert p.poll() is None,f'Browser exited before capture: {p.returncode}'
  subprocess.run(['import','-display',':'+display,'-window','root',str(out/'window.png')],env=env,check=True,timeout=15)
  deadline=time.monotonic()+30
  while time.monotonic()<deadline:
   search=subprocess.run(['xdotool','search','--onlyvisible','--pid',str(p.pid)],env=env,text=True,capture_output=True)
   if search.returncode==0:break
   time.sleep(0.2)
  windows=search.stdout.splitlines()
  assert windows, 'No browser window on the isolated display'
  window=windows[0]
  subprocess.run(['xdotool','windowfocus','--sync',window],env=env,check=True)
  subprocess.run(['xdotool','mousemove','--window',window,'500','380','click','1'],env=env,check=True)
  time.sleep(0.4)
  address=f'http://127.0.0.1:{server.server_port}/first'
  subprocess.run(['xdotool','type','--clearmodifiers','--delay','20',address],env=env,check=True)
  subprocess.run(['xdotool','key','Return'],env=env,check=True)
  session=Path(profile)/'data'/'Shell'/'session.json'
  deadline=time.monotonic()+15
  while time.monotonic()<deadline:
   if session.exists():
    state=json.loads(session.read_text())
    if len(state['tabs'])==1 and state['tabs'][0]['url']==address and state['tabs'][0]['title']=='Kyo navigation fixture':break
   time.sleep(0.2)
  else:raise AssertionError('First navigation did not settle into a single Kyo tab')
  assert all(t['url']!='about:welcome' for t in state['tabs'])
  time.sleep(2)
  subprocess.run(['import','-display',':'+display,'-window','root',str(out/'first-search.png')],env=env,check=True,timeout=15)
  checks=['fresh profile','one initial tab','URL entry without welcome tab']
  def state_now():
   return json.loads(session.read_text())
  def wait_for(predicate, label):
   deadline=time.monotonic()+15
   while time.monotonic()<deadline:
    current=state_now()
    if predicate(current):
     checks.append(label)
     return current
    time.sleep(0.1)
   (out/"last-state.json").write_text(json.dumps(state_now(),indent=2))
   raise AssertionError(label)
  def key(value, repeat=None):
   args=['xdotool','key']
   if repeat:args+=['--repeat',str(repeat),'--delay','15']
   subprocess.run(args+[value],env=env,check=True)
  def click(x,y,button=1):
   subprocess.run(['xdotool','mousemove','--window',window,str(x),str(y),'click',str(button)],env=env,check=True)
  click(380,260)
  wait_for(lambda s:s['tabs'][0]['title']=='Button worked','real page button receives input')
  click(500,260)
  second=f'http://127.0.0.1:{server.server_port}/second'
  wait_for(lambda s:s['tabs'][0]['url']==second and s['tabs'][0]['title']=='Second fixture','real page link navigation')
  key('alt+Left')
  wait_for(lambda s:s['tabs'][0]['url']==address,'back navigation')
  key('alt+Right')
  wait_for(lambda s:s['tabs'][0]['url']==second,'forward navigation')
  key('ctrl+d')
  wait_for(lambda s:len(s['bookmarks'])==1 and s['bookmarks'][0]['url']==second,'bookmark shortcut saves current page')
  key('ctrl+shift+o')
  time.sleep(0.4)
  click(450,283,2)
  opened=wait_for(lambda s:len(s['tabs'])==2,'bookmark middle click creates a background tab')
  assert opened['active_tab']==2,'Middle click stole focus'
  time.sleep(0.4)
  subprocess.run(['import','-display',':'+display,'-window','root',str(out/'background-bookmark.png')],env=env,check=True,timeout=15)
  key('Escape')
  key('ctrl+Tab')
  wait_for(lambda s:s['active_tab']!=2,'native Ctrl+Tab commits on modifier release')
  key('ctrl+Tab')
  wait_for(lambda s:s['active_tab']==2,'recent tab switcher returns to previous page')
  key('ctrl+t',40)
  home=wait_for(lambda s:len(s['tabs'])==3 and sum(t['url']=='about:newtab' for t in s['tabs'])==1,'40 new-tab shortcuts retain a single home')
  key('ctrl+w',40)
  final=wait_for(lambda s:len(s['tabs'])==1 and s['tabs'][0]['url']=='about:newtab','40 close shortcuts settle into one home')
  stable=final['active_tab']
  key('ctrl+w',20)
  time.sleep(0.4)
  final=state_now()
  assert final['active_tab']==stable and len(final['tabs'])==1
  checks.append('20 further closes preserve home identity')
  assert not any('Tab no longer exists' in line for line in (out/'browser.log').read_text().splitlines())
  (out/'result.json').write_text(json.dumps({'checks':checks,'scope':'isolated Xvfb, software chrome and CPU page painting; not GPU performance coverage','tabs':final['tabs']},indent=2))
  print('Browser flow checks passed: '+str(len(checks)))
 finally:
  if p.poll() is None:os.killpg(p.pid,signal.SIGTERM)
  p.wait(timeout=10)
  x.terminate();x.wait(timeout=5)
  server.shutdown();server.server_close()
