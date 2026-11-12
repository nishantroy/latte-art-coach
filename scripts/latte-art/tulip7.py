import math, json, sys
exec(open('nest.py').read().split('def tulip():')[0])   # Layer, nest

def heart_path(cx, top, w, h, notch=0.12):
    x0, x1 = cx - w/2, cx + w/2; b = top + h
    return (f"M{cx:.2f} {b:.2f} C{cx-w*0.28:.2f} {b-h*0.28:.2f} {x0:.2f} {top+h*0.62:.2f} {x0:.2f} {top+h*0.36:.2f} "
            f"C{x0:.2f} {top+h*0.08:.2f} {cx-w*0.30:.2f} {top-h*0.04:.2f} {cx-w*0.14:.2f} {top+h*0.03:.2f} "
            f"C{cx-w*0.05:.2f} {top+h*0.06:.2f} {cx:.2f} {top+h*notch*0.6:.2f} {cx:.2f} {top+h*notch:.2f} "
            f"C{cx:.2f} {top+h*notch*0.6:.2f} {cx+w*0.05:.2f} {top+h*0.06:.2f} {cx+w*0.14:.2f} {top+h*0.03:.2f} "
            f"C{cx+w*0.30:.2f} {top-h*0.04:.2f} {x1:.2f} {top+h*0.08:.2f} {x1:.2f} {top+h*0.36:.2f} "
            f"C{x1:.2f} {top+h*0.62:.2f} {cx+w*0.28:.2f} {b-h*0.28:.2f} {cx:.2f} {b:.2f}Z")

def crescent(cx, cy, R, t, d):
    """The wrap: a circle minus the same circle lifted by d (radius R - t + d):
    a U, t thick at the bottom, tapering to sharp tips that curl inward."""
    r = R - t + d; ci = cy - d
    y = cy - (R*R - r*r + d*d) / (2*d)
    x = math.sqrt(max(R*R - (y-cy)**2, 0))
    lo = 1 if y < cy else 0; li = 1 if y < ci else 0
    return (f"M{cx-x:.2f} {y:.2f} A{R:.2f} {R:.2f} 0 {lo} 0 {cx+x:.2f} {y:.2f} "
            f"A{r:.2f} {r:.2f} 0 {li} 1 {cx-x:.2f} {y:.2f}Z"), (cx, ci, r), y

def bowl(sc, Rs, wb, wt, a_end, n=80):
    """The wrap as a band along an arc: wb thick at the bottom, tapering up
    the sides to wt, and finished with round ends that curl inward."""
    def width(a):   # a in radians, screen coords: pi/2 is the bottom
        return wt + (wb - wt) * ((1 + math.sin(a)) / 2) ** 1.4
    a0, a1 = math.pi - a_end, a_end          # left end ... bottom ... right end
    angs = [a0 + (a1 - a0) * i / n for i in range(n + 1)]   # a0 > a1: sweeps through the bottom
    outer = [(50 + (Rs + width(a)/2) * math.cos(a), sc + (Rs + width(a)/2) * math.sin(a)) for a in angs]
    inner = [(50 + (Rs - width(a)/2) * math.cos(a), sc + (Rs - width(a)/2) * math.sin(a)) for a in angs]
    def cap(a, flip):
        cx, cy = 50 + Rs * math.cos(a), sc + Rs * math.sin(a)
        r = width(a) / 2
        base = a + (0 if not flip else math.pi)
        return [(cx + r * math.cos(base + s * math.pi / 12) , cy + r * math.sin(base + s * math.pi / 12)) for s in range(1, 12)]
    # outer edge left→right, round cap at the right end, inner edge right→left, cap at the left end
    tang = lambda a: a  # radial direction
    right_end = angs[-1]; left_end = angs[0]
    def cap_pts(a, start_outer):
        cx, cy = 50 + Rs * math.cos(a), sc + Rs * math.sin(a)
        r = width(a) / 2
        # half circle from the outer point to the inner point, bulging along the arc's direction
        sgn = 1 if a == right_end else -1
        pts = []
        for s in range(1, 12):
            th = a + (math.pi * s / 12) * (-sgn)
            pts.append((cx + r * math.cos(th), cy + r * math.sin(th)))
        return pts
    poly = outer + cap_pts(right_end, True) + inner[::-1] + cap_pts(left_end, False)[::-1]
    path = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in poly) + "Z"
    tip_y = sc + Rs * math.sin(a_end)
    hollow_bottom = sc + Rs - wb / 2
    return path, tip_y, hollow_bottom

def cubic(p0, p1, p2, p3, u):
    a=(1-u)**3; b=3*(1-u)**2*u; c=3*(1-u)*u*u; d=u**3
    return (a*p0[0]+b*p1[0]+c*p2[0]+d*p3[0], a*p0[1]+b*p1[1]+c*p2[1]+d*p3[1])

def bud(cx, top, Wd, H, notch=None):
    """The tulip's bud, drawn to measurements of a real pour: a tall heart,
    widest near 0.3H, round lobe tops whose inner shoulders turn quickly into
    a slit that thins to a hairline and fades out about 0.62H down, so the
    two lobes stay joined below; the bottom tapers to a narrow neck.
    x in fractions of the width, v in fractions of the height."""
    def cub(p0, p1, p2, p3, n=16):
        return [cubic(p0, p1, p2, p3, i/n) for i in range(1, n+1)]
    s = [(0.62, 0.0), (0.55, 0.006), (0.47, 0.012), (0.40, 0.018), (0.26, 0.021), (0.20, 0.03), (0.185, 0.04)]   # a near-parallel slit, fading out
    half = []
    half += [(0.0, 1.0), (0.0, 0.62)]
    half += [(x, v) for v, x in s[1:]]                              # up the slit
    # each lobe top is a true semicircle (0.46W across, apex at 0.27W)
    r, cxl = 0.23, 0.27
    rv = r * Wd / H                      # the same radius in height units
    for i in range(0, 37):
        th = math.pi + math.pi * i / 36  # inner side, over the apex, to the outer side
        half.append((cxl + r * math.cos(th), rv + rv * math.sin(th)))
    half.append((0.5, 0.40))             # flank held vertical to 0.40H
    for i in range(1, 29):               # then a slightly concave taper to the neck
        u = i / 28
        half.append((0.04 + 0.46 * (1 - u ** 1.5) ** 1.9, 0.40 + 0.60 * u))   # leaves the flank tangentially
    to = lambda sx: [(cx + sx * x * Wd, top + v * H) for x, v in half]
    path = lambda pts: "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "Z"
    return [path(to(1)), path(to(-1))]

def build(spec):
    # 1. the stacks, nested with hairline gaps, in their own units
    specs = spec["stacks"] + ([spec["head"]["layer"]] if "layer" in spec["head"] else [])
    has_outline = "outline" in spec["head"]
    ls = [Layer(**k) for k in specs]
    nest(ls, spec["gap"])
    split = spec.get("split", 0.35)
    polys = []
    for i, ly in enumerate(ls):
        up, lo = ly.edges()
        half = up + lo[::-1]
        is_bud = i == len(ls)-1 and "layer" in spec["head"]
        sp = spec["head"].get("split", split) if is_bud else split
        cut = spec["head"].get("cut", 0) if is_bud else None
        if cut is not None and cut > 0:
            # a cut from the bud's top notch that tapers to nothing partway
            # down: the petals stay joined lower down, as in a real pour
            ys_ = [y for _, y in half]; top_, bot_ = min(ys_), max(ys_)
            depth = spec["head"].get("cut_depth", 1.0)
            def c(y):
                f = (y - top_) / ((bot_ - top_) * depth)
                return cut * max(0.0, 1 - f) ** spec["head"].get("cut_curve", 1.0)
            polys.append([(max(50 + sp + x, 50 + c(y)), y) for x, y in half])
            polys.append([(min(50 - sp - x, 50 - c(y)), y) for x, y in half])
        else:
            polys.append([(50 + sp + x, y) for x, y in half])
            polys.append([(50 - sp - x, y) for x, y in half])
    xs = [x for p in polys[:-2 if 'layer' in spec['head'] else None] for x, _ in p] if False else [x for p in polys for x, _ in p]
    ys = [y for p in polys for _, y in p]
    # 2. the wrap, in cup units (cup diameter = 100)
    W = spec["wrap"]
    if "Rs" in W:
        wrap, tip_y, bottom_in = bowl(W["sc"], W["Rs"], W["wb"], W["wt"], math.radians(W["a_end"]))
        W = dict(W, cy=W["sc"], R=W["Rs"] + W["wb"] / 2)
    else:
        wrap, hollow, tip_y = crescent(50, W["cy"], W["R"], W["t"], W["d"])
        bottom_in = hollow[1] + hollow[2]          # lowest point of the wrap's hollow
    # 3. scale the stacks to their target span and seat the lowest V in the hollow
    first = [x for p in polys[:2] for x, _ in p]
    k = spec["span"] / (max(first) - min(first))
    lowest = max(ys)
    vs = spec.get("vscale", 1.0)
    T = lambda x, y: (50 + (x-50)*k, bottom_in + spec["seat"] + (y-lowest)*k*vs)
    paths = [wrap]
    paths += ["M" + " L".join(f"{T(x,y)[0]:.2f} {T(x,y)[1]:.2f}" for x, y in p) + "Z" for p in polys]
    if spec.get("seam", 0) > 0:
        bud_low = max(T(x, y)[1] for p in polys[-2:] for x, y in p)
        sw = spec["seam"] / 2
        y0 = bud_low - spec.get("seam_up", 6)
        paths.append(f"M{50-sw:.2f} {y0:.2f} L{50+sw:.2f} {y0:.2f} L{50+sw*1.6:.2f} {bottom_in+1:.2f} L{50-sw*1.6:.2f} {bottom_in+1:.2f}Z")
    top_layer_top = min(T(x, y)[1] for p in polys[-2:] for x, y in p)
    top_span = max(T(x, y)[0] for p in polys[-2:] for x, y in p) - 50
    # 4. the head: one compact heart sitting in the top V
    H = spec["head"]
    if "outline" in H:
        o = H["outline"]
        head_top = o["neck_y"] - o["H"]
        paths += bud(50, head_top, o["W"], o["H"])
    elif "layer" in H:
        head_top = top_layer_top
    else:
        hw = top_span*2*H["w"]; hh = hw*H["aspect"]
        head_top = top_layer_top - hh*H["rise"]
        paths.append(heart_path(50, head_top, hw, hh, H["notch"]))
    # 5. the tail below the wrap: a hairline tapering to a point
    yb = W["cy"] + W["R"]
    if spec["tail"] > 0: paths.append(f"M{50-0.55:.2f} {yb-1:.2f} L50 {yb + spec['tail']:.2f} L{50+0.55:.2f} {yb-1:.2f}Z")
    def bbox(ps):
        pts = [T(x, y) for p in ps for x, y in p]
        return (round(max(x for x, _ in pts) - min(x for x, _ in pts), 1), round(max(y for _, y in pts) - min(y for _, y in pts), 1), round(min(y for _, y in pts), 1))
    info = dict(bud=bbox(polys[-2:]), lower=bbox(polys[:2]), upper=bbox(polys[2:4]),
                bud_top=round(min(T(x, y)[1] for p in polys[-2:] for x, y in p), 1),
                wrap_tip=round(tip_y, 1), wrap_w=2*W["R"], bottom=W["cy"] + W["R"])
    return paths, info

def svg(paths):
    g = ''.join(f'<path d="{d}"/>' for d in paths)
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4 -4 108 108" width="432" height="432">'
            '<defs><radialGradient id="c" cx="48%" cy="44%" r="56%"><stop offset="0" stop-color="#D9A066"/><stop offset=".7" stop-color="#C98A50"/><stop offset="1" stop-color="#A86C38"/></radialGradient></defs>'
            '<circle cx="50" cy="50" r="50" fill="url(#c)"/>'
            f'<g fill="#FBF5EC">{g}</g></svg>')

if __name__ == "__main__":
    spec = json.load(open(sys.argv[1]))
    paths, info = build(spec)
    print(info)
    open(sys.argv[2] + ".svg", "w").write(svg(paths))
    json.dump(paths, open(sys.argv[2] + ".json", "w"))
