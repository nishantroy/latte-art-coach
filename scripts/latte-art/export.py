#!/usr/bin/env python3
"""Regenerates LatteArtCoach/LatteArtData.swift from the drawing scripts.

The patterns are drawn the way milk moves: each layer is one push, pinched
at the stem and pulled into a V, nested a hairline of crema above the last.
- tulip: tulip7.py with tulip.json (bowl, two leaf stacks, a cut heart bud)
- rosetta / rosettaSmall: nest.py (a wrap and tapering leaves)
- heart: art.py

Run: python3 scripts/latte-art/export.py
"""
import json, os, re, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(os.path.dirname(here))
sources = {name: open(os.path.join(here, name)).read() for name in ("art.py", "nest.py", "tulip7.py")}
spec = json.load(open(os.path.join(here, "tulip.json")))
os.chdir(tempfile.mkdtemp())   # the scripts write preview files as they run

ns = {"__name__": "art"}
exec(sources["art.py"].split("def tulip")[0], ns)
heart = [ns["heart"](50, 17, 70, 62), ns["stem"](50, 91, 62, 2.4, 0.9)]

ns = {"__name__": "nest"}
exec(sources["nest.py"].split("def tulip():")[0], ns)
exec(sources["nest.py"][sources["nest.py"].index("def rosetta():"):sources["nest.py"].index("def svg(")], ns)
exec(sources["nest.py"][sources["nest.py"].index("def rosetta_small():"):].split("out[\"rosetta_small\"]")[0], ns)
rosetta, rosetta_small = ns["rosetta"](), ns["rosetta_small"]()

ns = {"__name__": "tulip7", "__file__": os.path.join(here, "tulip7.py")}
exec(sources["tulip7.py"].split('if __name__ == "__main__":')[0].replace(
    "exec(open('nest.py').read()", "exec(" + repr(sources["nest.py"]) + ""), ns)
t, _ = ns["build"](spec)
tulip = t[:5] + t[6:8] + [t[5]]   # wrap, two stacks, bud halves, then the pull-through last

def short(d): return re.sub(r"(\d+\.\d)\d+", r"\1", d)
def pairs(v): return [v[i:i + 2] for i in range(0, len(v) - 1, 2)] + [v[-1:]]
groups = {
    "tulip": [[tulip[0]], tulip[1:3], tulip[3:5], tulip[5:7], [tulip[7]]],
    "rosetta": pairs(rosetta),
    "rosettaSmall": pairs(rosetta_small),
    "heart": [[heart[0]], [heart[1]]],
}
out = ["// Generated from the Lattelier design canvas (Patterns board). Do not edit by hand:",
       "// regenerate from the drawing scripts instead.", "", "extension LatteArt {"]
for name, gs in groups.items():
    out.append(f"  static let {name}Data: [[String]] = [")
    for g in gs:
        out.append("    [" + ", ".join('"' + short(d) + '"' for d in g) + "],")
    out.append("  ]")
out.append("}")
open(os.path.join(root, "LatteArtCoach", "LatteArtData.swift"), "w").write("\n".join(out) + "\n")
print("wrote LatteArtCoach/LatteArtData.swift")
