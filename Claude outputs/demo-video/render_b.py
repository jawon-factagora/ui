#!/usr/bin/env python3
"""Clip B renderer: real Screen Studio recording + HTML-drawn captions/highlights,
animated gradient background and an eased wide<->zoom camera.
usage: render_a.py <rec.mp4> <workdir> <out.mp4> [45|169]
"""
import subprocess, sys, os, html, json

REC, WORK, OUT = (os.path.abspath(a) for a in sys.argv[1:4])
FMT = sys.argv[4] if len(sys.argv) > 4 else "45"
os.makedirs(WORK, exist_ok=True)
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
FPS = 30
SS = 2  # supersampling for the camera move (kills sub-pixel jitter)
# app area inside the recording, in logical px (recording px = 2x): below the browser bar, right of the tab strip
APP = (56, 47, 1456, 902)

if FMT == "45":
    W, H = 1080, 1350
    STAGE = (24, 340, 1032, 986)
    TXT = dict(left=56, top=92, width=968, size=52, label=24)
    NOTE_Y, CAMW = 1300, 1.0
elif FMT == "916":
    W, H = 1080, 1920
    STAGE = (24, 560, 1032, 1180)
    TXT = dict(left=56, top=250, width=968, size=66, label=26)
    NOTE_Y, CAMW = 1830, 1.0
else:
    W, H = 1920, 1080
    STAGE = (560, 40, 1320, 1000)
    TXT = dict(left=84, top=360, width=430, size=48, label=22)
    NOTE_Y, CAMW = 1030, 1.25
SX, SY, SW, SH = STAGE
MARGIN = 44
Z_WIDE = min((SW - 2 * MARGIN) / APP[2], (SH - 2 * MARGIN) / APP[3])
WIDE = (APP[0] + APP[2] / 2, APP[1] + APP[3] / 2)

LABEL = "FACTAGORA TAX · IRS NOTICES"
NOTE = ""
GRAPH, FORM, CHAT = (1180, 610, 640), (1280, 560, 420), (582, 430, 560)
PARTS = [
    dict(src=(8.5, 23.0), sp=4, cap="A CP2000 lands.<br><span class=hl>$6,000</span> proposed. Due Dec 31.",
         cam=[(0, "W"), (1.6, "W"), (2.6, GRAPH)]),
    dict(src=(23.0, 27.2), sp=1.2, cap="Paste the notice.<br>Hit start.",
         cam=[(0, GRAPH), (0.6, FORM)], hl=[(1.6, 3.4, 1117, 442, 1443, 620)]),
    dict(src=(27.2, 138.0), sp=30, cap="Four steps run<br>while you work.",
         cam=[(0, FORM), (0.7, "W"), (3.7, "W", 1.08)]),
    dict(src=(139.0, 149.0), sp=2, cap="No client file?<br>It says so. No guessing.", xf=True,
         cam=[(0, "W"), (0.2, "W"), (1.0, CHAT)], hl=[(1.4, 4.8, 336, 192, 840, 277)]),
    dict(src=(181.0, 196.0), sp=2.5, cap="It reuses how your firm<br>handled this before.",
         cam=[(0, CHAT), (0.7, (955, 500, 640))], hl=[(1.0, 3.1, 866, 466, 1044, 524)]),
    dict(src=(196.0, 205.0), sp=3, cap="Plus a cited IRS<br>call script.",
         cam=[(0, (955, 500, 640)), (0.7, (582, 330, 560))], hl=[(1.0, 2.9, 326, 380, 838, 458)]),
    dict(src=(694.8, 697.8), sp=1, hold=1.0, cap="And the email<br>to your client.", xf=True,
         cam=[(0, "W"), (0.2, "W"), (1.0, (582, 400, 560))], hl=[(1.3, 3.9, 404, 180, 790, 226)]),
    dict(src=(230.0, 236.0), sp=1.2, cap="Save it. The next notice<br>starts smarter.", xf=True,
         cam=[(0, "W"), (0.2, "W"), (1.0, (582, 500, 560))], hl=[(1.4, 4.9, 688, 678, 822, 714)]),
    dict(src=(744.0, 751.0), sp=1, hold=0.6, cap="You review and sign.<br>Nothing goes out without you.", xf=True,
         cam=[(0, "W"), (0.2, "W"), (1.1, (1190, 720, 520))], hl=[(1.4, 7.4, 1108, 664, 1278, 796)]),
]
END_DUR, XF = 3.2, 0.3
SEL = os.environ.get("SEL")  # e.g. "0,3,7": pick scenes for a short cut
CAPS = json.loads(os.environ.get("CAPS", "{}"))  # {"7": "new caption"}
if SEL:
    idx = [int(x) for x in SEL.split(",")]
    picked = []
    for n, i in enumerate(idx):
        p = dict(PARTS[i])
        if str(i) in CAPS:
            p["cap"] = CAPS[str(i)]
        if n > 0 and idx[n - 1] != i - 1:
            p["xf"] = True
        picked.append(p)
    PARTS = picked
NOEND = os.environ.get("NOEND") == "1"


# ---------- camera ----------
def kv(k):
    if k[1] == "W":
        return Z_WIDE * (k[2] if len(k) > 2 else 1.0), WIDE[0], WIDE[1]
    cx, cy, w = k[1]
    return SW / (w * CAMW), cx, cy


def ease_py(p):
    return 8 * p ** 4 if p < .5 else 1 - (-2 * p + 2) ** 4 / 2


def cam_at(kfs, t):
    """python twin of cam_expr (used to place highlights)"""
    if t >= kfs[-1][0]:
        return kv(kfs[-1])
    for i in range(len(kfs) - 1):
        a, b = kfs[i][0], kfs[i + 1][0]
        if t < b:
            (z0, x0, y0), (z1, x1, y1) = kv(kfs[i]), kv(kfs[i + 1])
            s = ease_py(min(max((t - a) / (b - a), 0), 1))
            z = z0 * (z1 / z0) ** s
            u = s if abs(z1 - z0) < 1e-9 else (1 / z - 1 / z0) / (1 / z1 - 1 / z0)
            return z, x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
    return kv(kfs[0])


def cam_expr(kfs):
    """zoom in log space + centre tied to 1/zoom (zoom toward a fixed point), easeInOutQuart"""
    z_last, x_last, y_last = kv(kfs[-1])
    Z, X, Y = f"{z_last:.6f}", f"{x_last:.3f}", f"{y_last:.3f}"
    for i in range(len(kfs) - 2, -1, -1):
        a, b = kfs[i][0], kfs[i + 1][0]
        (z0, x0, y0), (z1, x1, y1) = kv(kfs[i]), kv(kfs[i + 1])
        p = f"clip((t-{a})/{b - a},0,1)"
        s = f"if(lt({p},0.5),8*pow({p},4),1-pow(-2*{p}+2,4)/2)"
        z = f"({z0:.6f}*pow({z1 / z0:.8f},{s}))"
        u = s if abs(z1 - z0) < 1e-9 else f"((1/{z}-{1 / z0:.8f})/{1 / z1 - 1 / z0:.8f})"
        Z = f"if(lt(t,{b}),{z},{Z})"
        X = f"if(lt(t,{b}),({x0:.3f}+({x1 - x0:.3f})*{u}),{X})"
        Y = f"if(lt(t,{b}),({y0:.3f}+({y1 - y0:.3f})*{u}),{Y})"
    return Z, X, Y


# ---------- HTML -> PNG ----------
CSS = """html,body{margin:0;width:%(W)dpx;height:%(H)dpx;background:transparent;overflow:hidden;
 font-family:-apple-system,BlinkMacSystemFont,'SF Pro Display','Helvetica Neue',sans-serif;-webkit-font-smoothing:antialiased}
.t{position:absolute;left:%(left)dpx;top:%(top)dpx;width:%(width)dpx;color:#fff}
.lab{font:600 %(label)dpx/1 'SF Mono',Menlo,monospace;letter-spacing:.14em;color:#7FB0FF;margin-bottom:20px;white-space:nowrap}
.h{font-weight:700;font-size:%(size)dpx;line-height:1.1;letter-spacing:-.02em;text-shadow:0 2px 24px rgba(0,0,0,.35)}
.hl{color:#FFD45C}
.note{position:absolute;left:0;width:100%%;top:%(note)dpx;text-align:center;color:#B7C3E0;font-size:24px}"""


def shot(name, body, w=W, h=H, opaque=False):
    css = CSS % dict(W=w, H=h, note=NOTE_Y, **TXT)
    p = os.path.join(WORK, name + ".html")
    open(p, "w").write(f"<!doctype html><meta charset=utf-8><style>{css}</style><body>{body}</body>")
    png = os.path.join(WORK, name + ".png")
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    f"--user-data-dir={WORK}/chrome-prof",
                    "--default-background-color=" + ("000000ff" if opaque else "00000000"),
                    f"--window-size={w},{h}", f"--screenshot={png}", "file://" + p],
                   check=True, capture_output=True)
    return png


def rrect(name, w, h, x, y, rw, rh, r):
    return shot(name, f'<div style="position:absolute;left:{x}px;top:{y}px;width:{rw}px;height:{rh}px;'
                      f'border-radius:{r}px;background:#fff"></div>', w, h, opaque=True)


PADH = 22  # glow room around a highlight box


def hl_png(name, w, h):
    return shot(name, f'<div style="position:absolute;left:{PADH}px;top:{PADH}px;width:{w}px;height:{h}px;'
                      f'box-sizing:border-box;border:4px solid #FFD45C;border-radius:12px;background:rgba(255,212,92,.12);'
                      f'box-shadow:0 0 0 6px rgba(255,212,92,.22),0 0 26px 6px rgba(255,200,60,.45)"></div>',
                w + 2 * PADH, h + 2 * PADH)


BW, BH = int(W * 1.7), int(H * 1.7)
bg_png = shot("bgbig", f"""<div style="position:absolute;inset:0;background:
 radial-gradient(38% 30% at 22% 28%, rgba(46,108,255,.55), transparent 70%),
 radial-gradient(42% 34% at 78% 70%, rgba(92,64,230,.55), transparent 70%),
 radial-gradient(30% 26% at 70% 18%, rgba(30,160,255,.30), transparent 70%),
 radial-gradient(34% 30% at 25% 82%, rgba(60,40,190,.40), transparent 70%),
 linear-gradient(160deg,#071233 0%,#04060E 55%,#0A0B2A 100%)"></div>""", BW, BH, opaque=True)
stage_mask = rrect("stagemask", W, H, SX, SY, SW, SH, 28)
win_mask = rrect("winmask", APP[2] * 2, APP[3] * 2, 0, 0, APP[2] * 2, APP[3] * 2, 26)


def bg_chain(t0, src="[BG]", out="[bg]"):
    ax, ay = BW - W, BH - H
    return (f"{src}split[b1][b2];"
            f"[b1]crop={W}:{H}:x='{ax/2}+{ax/2}*sin((t+{t0})/9)':y='{ay/2}+{ay/2}*cos((t+{t0})/11)'[c1];"
            f"[b2]hflip,vflip,crop={W}:{H}:x='{ax/2}+{ax/2}*cos((t+{t0})/13)':y='{ay/2}+{ay/2}*sin((t+{t0})/8)'[c2];"
            f"[c1][c2]blend=all_mode=lighten,format=rgb24{out}")


def run(cmd):
    subprocess.run(cmd, check=True)


def enc(out):
    return ["-c:v", "libx264", "-crf", "15", "-preset", "fast", "-pix_fmt", "yuv420p", out]


def dur_of(p):
    return (p["src"][1] - p["src"][0]) / p["sp"] + p.get("hold", 0)


starts, t = [], 0.0
for p in PARTS:
    starts.append(t - (XF if p.get("xf") and t > 0 else 0))
    t = starts[-1] + dur_of(p)
end_start = t - XF

clips, prev_cap = [], None
ax, ay, aw, ah = (v * 2 for v in APP)
for i, p in enumerate(PARTS):
    a, b = p["src"]; sp = p["sp"]; hold = p.get("hold", 0); dur = dur_of(p)
    cap = p["cap"] if FMT != "169" else p["cap"].replace("<br>", " ")
    body = f'<div class=t><div class=lab>{LABEL}</div><div class=h>{cap}</div></div>'
    if p.get("note"):
        body += f'<div class=note>{html.escape(p["note"])}</div>'
    cap_png = shot(f"cap{i}", body)
    animate_cap = p["cap"] != prev_cap
    prev_cap = p["cap"]

    Z, CX, CY = cam_expr(p["cam"])
    ox = f"{SS}*({SX + SW / 2}-(({CX})-{APP[0]})*({Z}))"
    oy = f"{SS}*({SY + SH / 2}-(({CY})-{APP[1]})*({Z}))"
    inputs = ["-i", REC, "-loop", "1", "-framerate", str(FPS), "-i", bg_png, "-loop", "1", "-framerate", str(FPS),
              "-i", cap_png, "-loop", "1", "-i", stage_mask, "-loop", "1", "-i", win_mask]
    fc = (f"[1:v]fps={FPS},format=rgb24[BG];" + bg_chain(starts[i]) + ";"
          f"[bg]split[bgA][bgS];[bgS]scale={W*SS}:{H*SS}:flags=bicubic[bg2];"
          f"[0:v]trim={a}:{b},setpts=(PTS-STARTPTS)/{sp},fps={FPS},tpad=stop_mode=clone:stop_duration={hold},"
          f"crop={aw}:{ah}:{ax}:{ay},format=rgba[app];"
          f"[4:v]format=gray[wm];[app][wm]alphamerge[win];"
          f"[win]scale=w='trunc({APP[2]}*{SS}*({Z})/2)*2':h='trunc({APP[3]}*{SS}*({Z})/2)*2':eval=frame:flags=bicubic[ws];"
          f"[bg2][ws]overlay=x='{ox}':y='{oy}':eval=frame:format=auto[comp2];"
          f"[comp2]scale={W}:{H}:flags=lanczos,format=rgba[comp];"
          f"[3:v]format=gray[sm];[comp][sm]alphamerge[stage];"
          f"[bgA][stage]overlay=0:0[v0]")
    last = "[v0]"
    # highlights, placed with the (still) camera at t_in
    for j, (ti, to, x0, y0, x1, y1) in enumerate(p.get("hl", [])):
        z, cx, cy = cam_at(p["cam"], ti)
        hx = SX + SW / 2 + (x0 - cx) * z; hy = SY + SH / 2 + (y0 - cy) * z
        hw, hh = round((x1 - x0) * z), round((y1 - y0) * z)
        png = hl_png(f"hl{i}_{j}", hw, hh)
        k = 5 + j
        inputs += ["-loop", "1", "-framerate", str(FPS), "-i", png]
        fc += (f";[{k}:v]format=rgba,fade=t=in:st={ti}:d=0.18:alpha=1,fade=t=out:st={to - 0.2}:d=0.2:alpha=1[h{j}];"
               f"{last}[h{j}]overlay=x={round(hx) - PADH}:y={round(hy) - PADH}:shortest=1[v{j + 1}]")
        last = f"[v{j + 1}]"
    if animate_cap:  # caption slides up + fades in
        fc += (f";[2:v]format=rgba,fade=t=in:st=0:d=0.22:alpha=1[cp];"
               f"{last}[cp]overlay=x=0:y='18*(1-min(t/0.28,1))':shortest=1,format=yuv420p[o]")
    else:
        fc += f";{last}[2:v]overlay=0:0:shortest=1,format=yuv420p[o]"
    out = os.path.join(WORK, f"part{i}.mp4")
    run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", fc, "-map", "[o]", "-t", f"{dur:.3f}", *enc(out)])
    clips.append((out, dur, p.get("xf", False)))

end_txt = shot("end", f"""<div style="position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;color:#fff;text-align:center">
 <div style="font-weight:700;font-size:{90 if FMT == '45' else 96}px;letter-spacing:-.02em">Factagora <span style="color:#7FB0FF">Tax</span></div>
 <div style="margin-top:28px;font-size:42px;font-weight:600;line-height:1.2">IRS notice replies,<br>drafted and cited in minutes.</div>
 <div style="margin-top:28px;font-size:26px;color:#B7C3E0">Built for CPA &amp; EA firms</div>
 <div style="margin-top:56px;font-size:34px;font-weight:600;padding:18px 38px;border-radius:999px;background:#2F6BFF">Book a demo → factagora.tax</div></div>""")
endv = os.path.join(WORK, "end.mp4")
run(["ffmpeg", "-v", "error", "-y", "-loop", "1", "-framerate", str(FPS), "-i", bg_png, "-loop", "1", "-framerate", str(FPS), "-i", end_txt,
     "-filter_complex", f"[0:v]fps={FPS},format=rgb24[BG];" + bg_chain(end_start) +
     ";[1:v]format=rgba,fade=t=in:st=0.15:d=0.3:alpha=1[e];[bg][e]overlay=x=0:y='24*(1-min(max(t-0.15,0)/0.35,1))',format=yuv420p[o]",
     "-map", "[o]", "-t", str(END_DUR), *enc(endv)])
if not NOEND:
    clips.append((endv, END_DUR, True))

inputs, fc, prev, t = [], [], "[0:v]", clips[0][1]
for c, _, _ in clips:
    inputs += ["-i", c]
for k in range(1, len(clips)):
    _, d, xf = clips[k]
    lab = f"[x{k}]"
    pre = f"{prev}settb=AVTB[p{k}];[{k}:v]settb=AVTB[q{k}];"
    if xf:
        fc.append(pre + f"[p{k}][q{k}]xfade=transition=fade:duration={XF}:offset={t - XF:.3f}{lab}")
        t += d - XF
    else:
        fc.append(pre + f"[p{k}][q{k}]concat=n=2:v=1:a=0{lab}")
        t += d
    prev = lab
fc.append(f"{prev}format=yuv420p[vout]")
run(["ffmpeg", "-v", "error", "-y", *inputs, "-f", "lavfi", "-t", f"{t:.3f}", "-i", "anullsrc=r=48000:cl=stereo",
     "-filter_complex", ";".join(fc), "-map", "[vout]", "-map", f"{len(clips)}:a",
     "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
     "-c:a", "aac", "-shortest", OUT])
print(f"done {OUT} {t:.1f}s")
