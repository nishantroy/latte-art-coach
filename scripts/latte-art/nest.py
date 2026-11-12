import math, json

class Layer:
    """One poured layer, symmetric about x=50. Its spine runs from the stem
    (pulled down by v into the V) out to a tip `lift` higher, curving up
    (exponent p). Its width is pinched at the stem and swells to a round tip."""
    def __init__(s, L, lift, W, v=4, p=1.7, pinch=0.18, peak=0.75, tip=0.3, vspan=0.18, bias=0.0):
        s.L, s.lift, s.W, s.v, s.p, s.pinch, s.peak, s.tip, s.vspan, s.bias = L, lift, W, v, p, pinch, peak, tip, vspan, bias
        s.base = 0.0
    def spine(s, t):
        dip = s.v * max(0, 1 - t/s.vspan)**2
        return (s.L*t, s.base - s.lift*t**s.p + dip)
    def width(s, t):
        g = s.pinch + (1-s.pinch)*math.sin(math.pi/2*min(t/s.peak, 1))
        e = 1 - s.tip
        cap = math.sqrt(max(1 - ((t-e)/s.tip)**2, 0)) if t > e else 1
        return s.W * g * cap
    def edges(s, n=60):
        up, lo = [], []
        for i in range(n+1):
            t = i/n
            x, y = s.spine(t)
            x2, y2 = s.spine(min(t+1e-3, 1)); x1, y1 = s.spine(max(t-1e-3, 0))
            tx, ty = x2-x1, y2-y1; m = math.hypot(tx, ty) or 1
            nx, ny = -ty/m, tx/m
            if ny > 0: nx, ny = -nx, -ny
            w = s.width(t)
            # bias > 0 moves the bulk below the spine: a flatter top that the next layer nests into
            # ...but not at the stem, where the two lobes must join in one smooth V
            b = s.bias * min(max((t - 0.12) / 0.3, 0), 1)
            wu, wl = w*(1-b), w*(1+b)
            up.append((x+nx*wu, y+ny*wu)); lo.append((x-nx*wl, y-ny*wl))
        return up, lo

def nest(layers, gap):
    """Place each layer as low as it can sit while keeping `gap` of crema
    above the layer before it (y grows downward)."""
    prev = None
    for k, ly in enumerate(layers):
        if prev is None:
            ly.base = 0.0
        else:
            up_prev, _ = prev.edges(120)
            def upper_at(x):
                pts = sorted(up_prev)
                for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
                    if xa <= x <= xb:
                        return ya + (yb-ya)*(x-xa)/((xb-xa) or 1)
                return None
            ly.base = 0.0
            _, lo = ly.edges(120)
            need = []
            for x, y in lo:
                if x < 0.3: continue
                u = upper_at(x)
                if u is not None: need.append(u - gap - y)
            ly.base = min(need) if need else prev.base - 10
        prev = ly
    return layers

def to_paths(layers, stem_extra=8, tail_w=2.4):
    polys = []
    for ly in layers:
        up, lo = ly.edges()
        half = up + lo[::-1]
        polys.append([(50+x, y) for x, y in half])
        polys.append([(50-x, y) for x, y in half])
    ys = [y for p in polys for _, y in p]; xs = [x for p in polys for x, _ in p]
    top, bot = min(ys), max(ys) + stem_extra
    # fit into a circle of radius ~44 centred at 50,50
    h = bot - top; w = max(xs) - min(xs)
    k = min(80 / h, 82 / w)
    cy = (top + bot) / 2
    T = lambda x, y: (50 + (x-50)*k, 50 + (y-cy)*k)
    paths = ["M" + " L".join(f"{T(x,y)[0]:.2f} {T(x,y)[1]:.2f}" for x, y in p) + "Z" for p in polys]
    st, sb = T(50, layers[-1].base)[1], T(50, bot)[1]
    w0, w1 = 0.9, tail_w
    paths.append(f"M{50-w0/2:.2f} {st:.2f} L{50-w1/2:.2f} {sb:.2f} Q50 {sb+2.5:.2f} {50+w1/2:.2f} {sb:.2f} L{50+w0/2:.2f} {st:.2f}Z")
    return paths

def tulip():
    ls = [Layer(37, 26, 5.0, v=5, p=2.0, pinch=0.6, peak=0.4, tip=0.16),
          Layer(29, 12.5, 6.8, v=5, p=1.6, pinch=0.14, peak=0.8, tip=0.34),
          Layer(24.5, 11.5, 6.4, v=5, p=1.6, pinch=0.14, peak=0.8, tip=0.34),
          Layer(20, 10.5, 6.0, v=4.5, p=1.6, pinch=0.14, peak=0.8, tip=0.36),
          Layer(11.5, 12, 6.4, v=4, p=1.15, pinch=0.3, peak=0.7, tip=0.46)]
    return to_paths(nest(ls, 1.4))

def rosetta():
    ls = [Layer(38, 23, 3.8, v=4, p=1.9, pinch=0.55, peak=0.4, tip=0.16)]
    n = 11
    for i in range(n):
        f = i/(n-1)
        L = 31 - f*25
        ls.append(Layer(L, 4 + L*0.36, 3.2 - f*1.4, v=3 - f*1.5, p=1.5, pinch=0.2, peak=0.62, tip=0.28))
    return to_paths(nest(ls, 1.05))

def svg(paths):
    g = ''.join(f'<path d="{d}"/>' for d in paths)
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-4 -4 108 108" width="432" height="432">'
            '<defs><radialGradient id="c" cx="48%" cy="44%" r="56%"><stop offset="0" stop-color="#D08A4E"/><stop offset=".6" stop-color="#B0662F"/><stop offset="1" stop-color="#6E3A1A"/></radialGradient></defs>'
            '<circle cx="50" cy="50" r="50" fill="url(#c)"/>'
            f'<g fill="#E9B783" opacity=".45" transform="translate(50 50) scale(1.012) translate(-50 -50)">{g}</g>'
            f'<g fill="#FBF5EC">{g}</g></svg>')

out = {"tulip": tulip(), "rosetta": rosetta()}
for k, v in out.items(): open(f"{k}5.svg", "w").write(svg(v))
json.dump(out, open("paths5.json", "w"))

def rosetta_small():
    ls = [Layer(38, 23, 4.6, v=4, p=1.9, pinch=0.55, peak=0.4, tip=0.16)]
    n = 6
    for i in range(n):
        f = i/(n-1)
        L = 30 - f*22
        ls.append(Layer(L, 4 + L*0.38, 4.6 - f*1.6, v=3 - f*1.2, p=1.5, pinch=0.22, peak=0.62, tip=0.3))
    return to_paths(nest(ls, 1.7))
out["rosetta_small"] = rosetta_small()
out["heart"] = json.load(open("paths3.json"))["heart"]
open("rosetta_small5.svg", "w").write(svg(out["rosetta_small"]))
json.dump(out, open("paths5.json", "w"))
