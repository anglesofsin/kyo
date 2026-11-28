"""Real codec/MSE integration audit; requires ffmpeg and the complete Kyo build.
Runs offscreen with a disposable profile. --twitch uses the public channel trailer.
"""
import argparse,os,json,runpy,subprocess,tempfile,time,http.server,threading
from pathlib import Path
parser=argparse.ArgumentParser(description="Check real H.264/AAC MSE playback and optionally Twitch on a disposable profile")
parser.add_argument('--output',type=Path,required=True)
parser.add_argument('--twitch',action='store_true')
args=parser.parse_args()
out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-f','lavfi','-i','testsrc2=size=320x180:rate=24','-f','lavfi','-i','sine=frequency=440:sample_rate=48000','-t','3','-c:v','libx264','-pix_fmt','yuv420p','-profile:v','baseline','-c:a','aac','-movflags','frag_keyframe+empty_moov+default_base_moof',str(out/'avc-aac.mp4')],check=True)
h=runpy.run_path('Tests/LibWebView/test-webdriver-delete-session.py')
class Handler(http.server.SimpleHTTPRequestHandler):
 def __init__(self,*a,**kw):super().__init__(*a,directory=str(out),**kw)
 def log_message(self,*args):pass
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler);threading.Thread(target=server.serve_forever,daemon=True).start()
env={**os.environ,'QT_QPA_PLATFORM':'offscreen','QT_QUICK_BACKEND':'software','FONTCONFIG_FILE':str(Path('Shell/fonts.conf').resolve()),'LD_LIBRARY_PATH':Path('Build/release/kyo-runtime-library-path').read_text().strip()}
codec_path=Path('Build/release/kyo-system-ffmpeg-libavcodec')
if codec_path.exists():env.setdefault('LADYBIRD_SYSTEM_FFMPEG_LIBAVCODEC',codec_path.read_text().strip())
results={}; session=None
with tempfile.TemporaryDirectory(prefix='kyo-media-audit-') as profile,(out/'browser.log').open('w+b') as log:
 p,port=h['launch_webdriver'](str(Path('Build/release/bin/ladybird-driver').resolve()),'--force-cpu-painting','--profile-path',profile,env=env,output=log,stderr=subprocess.STDOUT)
 def cmd(method,path,body=None):
  status,payload,raw=h['request'](port,method,f'/session/{session}/'+path,body);assert status==200,raw;return payload['value']
 def js(code):return cmd('POST','execute/sync',{'script':code,'args':[]})
 try:
  status,data,raw=h['request'](port,'POST','/session',{'capabilities':{'alwaysMatch':{'ladybird:headless':False}}});assert status==200,raw;session=data['value']['sessionId']
  cmd('POST','url',{'url':f'http://127.0.0.1:{server.server_port}/'})
  results['capabilities']=js('''return {ua:navigator.userAgent,mse:typeof MediaSource,h264:MediaSource.isTypeSupported('video/mp4; codecs="avc1.42C01E"'),aac:MediaSource.isTypeSupported('audio/mp4; codecs="mp4a.40.2"'),combined:MediaSource.isTypeSupported('video/mp4; codecs="avc1.42C01E, mp4a.40.2"'),eme:typeof navigator.requestMediaKeySystemAccess};''')
  js('''window.audit={events:[]};window.v=document.createElement('video');v.muted=true;document.body.append(v);for(const e of ['error','loadedmetadata','playing','ended','waiting'])v.addEventListener(e,()=>audit.events.push({event:e,time:v.currentTime,error:v.error?.message}));window.ms=new MediaSource();v.src=URL.createObjectURL(ms);ms.addEventListener('sourceopen',async()=>{try{let b=await (await fetch('avc-aac.mp4')).arrayBuffer();let s=ms.addSourceBuffer('video/mp4; codecs="avc1.42C01E, mp4a.40.2"');s.addEventListener('error',()=>audit.sourceError=true);s.addEventListener('updateend',()=>{if(ms.readyState==='open')ms.endOfStream();v.play().catch(e=>audit.playError=String(e));},{once:true});s.appendBuffer(b);}catch(e){audit.exception=String(e);}});''')
  time.sleep(7);results['fmp4_mse']=js('return {audit,time:v.currentTime,width:v.videoWidth,height:v.videoHeight,ready:v.readyState,error:v.error?.message,frames:v.getVideoPlaybackQuality().totalVideoFrames};')
  (out/'result.json').write_text(json.dumps(results,indent=2));print(json.dumps(results),flush=True)
  assert all(results['capabilities'][c] for c in ('h264','aac','combined')), results
  assert results['fmp4_mse']['frames'] > 0 and results['fmp4_mse']['time'] > 2 and not results['fmp4_mse']['error'], results
  if args.twitch:
   cmd('POST','url',{'url':'https://www.twitch.tv/twitch'})
   time.sleep(15)
   results['twitch']=js('''return {url:location.href,text:document.body.innerText.slice(-10000),videos:[...document.querySelectorAll('video')].map(v=>({src:v.currentSrc,time:v.currentTime,ready:v.readyState,network:v.networkState,error:v.error?{code:v.error.code,message:v.error.message}:null}))};''')
   (out/'result.json').write_text(json.dumps(results,indent=2));print(json.dumps(results['twitch']),flush=True)
   assert any(v['time'] > 0 and not v['error'] for v in results['twitch']['videos']), results['twitch']
   assert 'Error #4000' not in results['twitch']['text'], results['twitch']
 finally:
  if session:
   try:h['request'](port,'DELETE',f'/session/{session}')
   except Exception:pass
  p.terminate();server.shutdown()
