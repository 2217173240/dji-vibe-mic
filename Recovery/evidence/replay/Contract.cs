// .NET 10 file-based app. Offline reference over synchronous test events.
// No timer, P/Invoke, Raw Input, global hook, keyboard synthesis or device access.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

if (args.Length != 3) throw new ArgumentException("cases.json synthetic.json selector.json");

foreach (string file in args.Take(2)) {
    var suite=JsonSerializer.Deserialize(File.ReadAllBytes(file), Context.Default.Suite)!;
    if (suite.Version!=1 || suite.Cases.Length==0) throw new InvalidDataException();
    int accepted=0;
    foreach (var test in suite.Cases) {
        int floor=0, host=0, eventTime=0;
        bool connected=false, level=false;
        int? start=null, press=null;
        int count=0;
        List<int> pos=[],neg=[],pulse=[];
        void Quiet(int from) {
            start=press=null; count=0;
            floor=Math.Max(floor,from+990);
        }
        foreach (var e in test.Events) {
            if (e.Ms<eventTime || e.DelayMs<0 || e.Ms+e.DelayMs<host) throw new InvalidDataException(test.Id);
            eventTime=e.Ms; host=eventTime+e.DelayMs;
            if (e.Kind is "connect" or "disconnect") {
                if (connected==(e.Kind=="connect") || e.Usages!=null) throw new InvalidDataException(test.Id);
                connected=!connected;
                level=false;
                Quiet(host);
                continue;
            }
            if (!connected || e.Kind!="report" || e.Usages==null) throw new InvalidDataException(test.Id);
            bool down=e.Usages.Any(x=>x==0xe9 || x==0xea);
            if (down==level) continue;
            level=down;
            (down?pos:neg).Add(eventTime);
            if (eventTime<=floor) {
                if (down) Quiet(eventTime);
            } else if (e.DelayMs>=170) {
                Quiet(host);
            } else if (down) {
                if (start.HasValue) {
                    int physical=Slot(eventTime-start.Value), shown=Slot(host-start.Value);
                    if (count>=2 || physical==0 || physical!=shown) {
                        Quiet(physical==shown?eventTime:host);
                        continue;
                    }
                }
                start??=eventTime; press=eventTime; count++;
            } else if (press.HasValue) {
                if (eventTime-press.Value>=700) Quiet(eventTime);
                else pulse.Add(host);
                press=null;
            }
        }
        if (!pos.SequenceEqual(test.DownMs) || !neg.SequenceEqual(test.UpMs) || !pulse.SequenceEqual(test.PracticeMs))
            throw new InvalidDataException($"Failed {test.Id}, pulses [{string.Join(",",pulse)}]");
        accepted+=pulse.Count;
    }
    Console.WriteLine($"C# / {Path.GetFileName(file)} / {suite.Cases.Length} traces / {accepted} pulses");
}

var actions=JsonSerializer.Deserialize(File.ReadAllBytes(args[2]),Context.Default.SelectorArray)!;
foreach (var v in actions) {
    int slot=v.SecondDownMs.HasValue?Slot(v.SecondDownMs.Value):0;
    int code=slot==0?0:(v.Order??[1,2,3])[slot-1];
    if (v.Direct) code=1;
    if (v.InterruptBeforeRelease || v.HoldMs>=700) code=0;
    string result=new[]{"none","dictate","send","undo"}[code];
    if (v.Expected!=result) throw new InvalidDataException(v.Id);
}
Console.WriteLine($"C# / {actions.Length} selector cases");
static int Slot(int delta) {
    var x=delta-550;
    return (x>=0 && x<1800 && x%650<500)?x/650+1:0;
}

record Suite(int Version, Scenario[] Cases);
record Scenario(string Id, Input[] Events, int[] DownMs, int[] UpMs, int[] PracticeMs);
record Input(int Ms, string Kind, int[]? Usages=null, int DelayMs=0);
record Selector(string Id, int? SecondDownMs, string Expected, bool Direct=false,
    bool InterruptBeforeRelease=false, int HoldMs=1, int[]? Order=null);

[JsonSourceGenerationOptions(PropertyNamingPolicy=JsonKnownNamingPolicy.CamelCase,
    RespectRequiredConstructorParameters=true, RespectNullableAnnotations=true)]
[JsonSerializable(typeof(Suite))]
[JsonSerializable(typeof(Selector[]))]
partial class Context : JsonSerializerContext;

