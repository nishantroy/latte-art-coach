import math
def layers(cy, R, steps, thick, d, gap):
    """Nested milk layers. Each is the crescent between a circle and the same
    circle shifted up by d (radius R - thick + d); the next layer starts in
    its hollow, `gap` in. Returns the crescent paths and the final hollow."""
    paths = []
    for i in range(steps):
        t = thick[i] if isinstance(thick, list) else thick
        dd = d[i] if isinstance(d, list) else d
        r = R - t + dd
        ci = cy - dd
        y = cy - (R*R - r*r + dd*dd) / (2*dd)
        x = math.sqrt(max(R*R - (y-cy)**2, 0))
        lo = 1 if y < cy else 0
        li = 1 if y < ci else 0
        paths.append(f"M{50-x:.2f} {y:.2f} A{R:.2f} {R:.2f} 0 {lo} 0 {50+x:.2f} {y:.2f} A{r:.2f} {r:.2f} 0 {li} 1 {50-x:.2f} {y:.2f}Z")
        cy, R = ci, r - gap
    return paths, cy, R
def heart(cx, top, w, h):
    x0, x1 = cx - w/2, cx + w/2; b = top + h
    return (f"M{cx:.2f} {b:.2f} C{cx-w*0.30:.2f} {b-h*0.30:.2f} {x0:.2f} {top+h*0.55:.2f} {x0:.2f} {top+h*0.30:.2f} "
            f"C{x0:.2f} {top+h*0.06:.2f} {cx-w*0.32:.2f} {top-h*0.06:.2f} {cx-w*0.13:.2f} {top+h*0.05:.2f} "
            f"C{cx-w*0.05:.2f} {top+h*0.10:.2f} {cx:.2f} {top+h*0.17:.2f} {cx:.2f} {top+h*0.21:.2f} "
            f"C{cx:.2f} {top+h*0.17:.2f} {cx+w*0.05:.2f} {top+h*0.10:.2f} {cx+w*0.13:.2f} {top+h*0.05:.2f} "
            f"C{cx+w*0.32:.2f} {top-h*0.06:.2f} {x1:.2f} {top+h*0.06:.2f} {x1:.2f} {top+h*0.30:.2f} "
            f"C{x1:.2f} {top+h*0.55:.2f} {cx+w*0.30:.2f} {b-h*0.30:.2f} {cx:.2f} {b:.2f}Z")
def stem(cx, y0, y1, w0, w1):
    return f"M{cx-w0/2:.2f} {y0:.2f} L{cx-w1/2:.2f} {y1:.2f} Q{cx:.2f} {y1-w1:.2f} {cx+w1/2:.2f} {y1:.2f} L{cx+w0/2:.2f} {y0:.2f}Z"

def tulip():
    p, cy, R = layers(52, 37, 3, [10.5, 9.5, 8.5], [8.5, 7.5, 6.5], 3.0)
    top = cy - R
    p.append(heart(50, top + R*0.15, R*1.8, R*1.7))
    p.append(stem(50, 91, top + R*0.9, 2.4, 0.9))
    return p
def rosetta():
    n = 10
    ts = [3.5 - 0.08*i for i in range(n)]
    ds = [3.3 - 0.24*i for i in range(n)]
    p, cy, R = layers(56, 38, n, ts, ds, 1.7)
    p.append(heart(50, cy - R + 0.3, R*1.9, R*1.8))
    p.append(stem(50, 94, cy - R + 2, 2.2, 0.8))
    return p
def heartart():
    return [heart(50, 17, 70, 62), stem(50, 91, 62, 2.4, 0.9)]

def svg(paths):
    body = ''.join(f'<path d="{d}" fill="#FBF5EC"/>' for d in paths)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4 -4 108 108" width="432" height="432"><circle cx="50" cy="50" r="50" fill="#B86B33"/>{body}</svg>'
import json
out = {}
for name, f in [("heart", heartart), ("tulip", tulip), ("rosetta", rosetta)]:
    ps = f(); out[name] = ps
    open(f"{name}.svg","w").write(svg(ps))
json.dump(out, open("paths.json","w"))

def rosetta_small():
    n = 5
    ts = [6.0 - 0.3*i for i in range(n)]
    ds = [5.4 - 0.6*i for i in range(n)]
    p, cy, R = layers(56, 38, n, ts, ds, 3.2)
    p.append(heart(50, cy - R + 0.5, R*1.9, R*1.8))
    p.append(stem(50, 93, cy - R + 2, 3.4, 1.4))
    return p
out["rosetta_small"] = rosetta_small()
open("rosetta_small.svg","w").write(svg(out["rosetta_small"]))
json.dump(out, open("paths.json","w"))
