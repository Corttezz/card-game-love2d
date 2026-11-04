import os
import sys
import xml.etree.ElementTree as ET

path = sys.argv[1]
r = ET.parse(path).getroot()
prods = {}
for el in list(r.iter("producer")) + list(r.iter("chain")):
    props = {x.get("name"): x.text for x in el.findall("property")}
    prods[el.get("id")] = props
main = [t for t in r.iter("tractor") if t.get("id") == "tractor0"][0]
total = int(main.get("out")) + 1
pls = {pl.get("id"): pl for pl in r.iter("playlist")}
print("total_frames", total)
bad = 0
for tr in main.findall("track"):
    pl = pls[tr.get("producer")]
    props = {x.get("name"): x.text for x in pl.findall("property")}
    ents = [e for e in pl if e.tag == "entry"]
    blanks = [e for e in pl if e.tag == "blank"]
    resources = set()
    longest = 0
    missing = 0
    for e in ents:
        pid = e.get("producer")
        dur = int(e.get("out")) - int(e.get("in")) + 1
        longest = max(longest, dur)
        res = prods.get(pid, {}).get("resource")
        if res:
            resources.add(res)
            if not res.startswith("#") and res != "0" and not os.path.exists(res):
                missing += 1
    name = props.get("shotcut:name", tr.get("producer"))
    kind = "audio" if props.get("shotcut:audio") else ("video" if props.get("shotcut:video") else "-")
    flag = ""
    if kind == "video" and longest >= total * 0.9:
        flag = "  <-- ONE CLIP COVERS THE TIMELINE"
        bad += 1
    print("%-24s %-5s entries=%3d blanks=%3d distinct_files=%3d longest_clip=%5d frames missing_files=%d%s"
          % (name, kind, len(ents), len(blanks), len(resources), longest, missing, flag))
print("video tracks with a whole-timeline clip:", bad)
