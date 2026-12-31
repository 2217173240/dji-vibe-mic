"""Pinned PR #9 decision replay. Extract only the checked, pure C# test fragments.
Requires a local git object, .NET 10 and no live OS integration.
"""
import hashlib,subprocess,tempfile,sys,os
from pathlib import Path
repo=Path(sys.argv[1]).resolve()
digests={'Core.cs':'f5d940828f45ab5381a741b6af23bc1947839557b7c5e7ffe2722020fd942316',
 'Tests.cs':'e57f6dc0082942d33447271c94c3bc4c510cb8b0055fe477b8f212c09c32d00e',
 'App.cs':'b4b655ee3ae921d3e9dae2dc12525669ea3d01955eb59c19f797e9b48ebf82cd'}
def checked(name):
 data=subprocess.check_output(['git','-C',str(repo),'show','4530602bc5ab2fd95d5ce81c6d7599c9c981176a:Windows/'+name])
 if hashlib.sha256(data).hexdigest()!=digests[name]:raise ValueError('unexpected test input')
 return data.decode()
with tempfile.TemporaryDirectory() as scratch:
 os.chdir(scratch)
 core=checked('Core.cs')
 tests=checked('Tests.cs')
 app=checked('App.cs')
 watch=app[app.index('        private void WatchWaiting('):app.index('        private void StopChecking(')]
 assert 'Native.Send' not in watch
 stub='\nnamespace System.Windows.Forms { enum Keys { NotMapped } }\n'
 Path('Baseline.cs').write_text('using DjiMicButton;\n'+core+stub+tests[tests.index('static class Tests'):])
 s=r'''
 using DjiMicButton;
'''+core+stub+r'''
 static class Native {
     public static int window = 1;
     public static bool ModifierHeld() => false;
     public static bool IsPassing(int _) => false;
     public static int GetForegroundWindow() => window;
 }
 class Stub { public bool Recording; public string Latest => ""; public void Begin() {} }
 class Check {
     readonly Flow flow = new Flow();
     readonly Settle settle = new Settle();
     readonly Stub textWatch = new Stub(), micWatch = new Stub();
     Step waiting;
     int retries, sentWindow;
     long checkAt;
     string sentText;
     void Read(long _) {}
     void Log(string _) {}
     int recorded = 0;
     void Send(Chord keys, string why) { recorded = Native.window; }
''' + watch + r'''
     static int Main() {
         var tap = new TapDetector();
         var intent = new Flow();
         foreach (var (down, up) in new (long, long)[]{(0,90),(700,790),(1400,2250)}) {
             tap.Report(true, down);
             if (tap.Report(false, up))
                 Console.WriteLine($"tap at {up} ms yields {intent.Press(tap.DownAt, up)}");
         }
         if (tap.IsDown || intent.Resolve(2250)!=Step.Send) return 2;
         Console.WriteLine("Reproduced the two-press intent surviving a held third press.");
         int bad=0;
         for(int hold=650;hold<=1000;hold++){
             var t=new TapDetector(); var f=new Flow();
             foreach(var (a,b) in new (int,int)[]{(0,90),(700,790),(1400,1400+hold)}){
                 t.Report(true,a);
                 if (t.Report(false,b)) f.Press(t.DownAt,b);
             }
             if (!t.IsDown && f.Resolve(1400+hold)==Step.Send) bad++;
         }
         if (bad!=301) return 3;
         Console.WriteLine($"Unintended Send decisions for 700-1000 ms holds: {bad}/301. No OS events.");
         int overlap=0;
         for(int delay=0;delay<=120;delay++){
             var g = new VolumeGate();
             g.Keystroke(0xAE, true, 1000);
             g.DjiReport(true, 1000+delay);
             bool discarded = g.Release(1200,true).Count==0;
             if (discarded != (delay<=60)) return 4;
             if (discarded) overlap++;
         }
         Console.WriteLine($"Unrelated keyboard Volume Down discarded at {overlap}/121 integer delays, 0 through 60 ms.");
         int post=0;
         foreach(var step in new [] {Step.Send,Step.Undo,Step.NextBox}){
             foreach(bool changed in new[]{true,false}){
                 var h = new Check();
                 Native.window=1;
                 h.settle.Stopped(0);
                 h.waiting=step;
                 h.micWatch.Recording=false;
                 h.WatchWaiting(100);
                 if(h.recorded!=0) return 5;
                 if(changed) Native.window=2;
                 h.WatchWaiting(1800);
                 if(h.recorded!=Native.window) return 6;
                 if(changed) post++;
             }
         }
         Console.WriteLine($"Changed-window decisions to fake target B: {post}/3 (unchanged controls 3/3).");
         Console.WriteLine("No platform API, input, shortcuts, permissions or UI accessed.");
         return 0;
     }
 }
'''
 assert all(t not in s for t in ['DllImport','Native.Send','System.Diagnostics','System.IO','unsafe '])
 Path('Decision.cs').write_text(s)

 for filename in ('Baseline.cs','Decision.cs'):
    answer=subprocess.check_output(['dotnet','run','--file',filename],text=True)
    print('\n'.join(line for line in answer.splitlines() if 'warning CS' not in line))
    assert ('70/70 passed' in answer if filename=='Baseline.cs' else '301/301' in answer and '61/121' in answer and '3/3' in answer)
