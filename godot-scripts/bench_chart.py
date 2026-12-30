"""Two charts from the frame meter's log: the average speed and the longest freeze, version by version.

    python bench_chart.py bench.txt                      one page with both charts, bench_chart.html beside the log
    python bench_chart.py bench.txt --scene level_3      only the lines whose scene holds this text
    python bench_chart.py bench.txt --out charts.html    another file name

The log is what frame_meter.gd writes with log=...; give every build its own label (label=0.4, label=0.5). Builds stand in the
order in which they first appear in the log. A build measured more than once is shown by its quietest run, the one with the lowest
average, and the longest freeze is taken from that same run. No packages are needed.
"""
import html, os, re, sys

LINE = re.compile(r"^\S+\s+(.*?)\s*(\S+)\s+avg ([\d.]+)\s+p95 [\d.]+\s+worst ([\d.]+)")
W, H, L, R, T, B = 1000, 420, 70, 40, 30, 60


def read(path, scene):
    runs, scenes = {}, set()
    for line in open(path, encoding="utf-8"):
        m = LINE.match(line)
        if not m or "NOTHING DRAWN" in line or scene not in m[2]:
            continue
        scenes.add(m[2])
        run = (float(m[3]), float(m[4]))
        label = m[1] or "no label"
        if label not in runs or run < runs[label]:
            runs[label] = run
    return runs, scenes


def nice(top):
    for step in (1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000, 5000):
        if top / step <= 5:
            return step
    return top / 5


def chart(labels, values, colour, unit, target, target_name):
    step = nice(max(values + [target]) * 1.1)
    top = step * (int(max(values + [target]) * 1.1 / step) + 1)
    x = lambda i: L + (W - L - R) * (i / (len(labels) - 1) if len(labels) > 1 else 0.5)
    y = lambda v: H - B - (H - T - B) * v / top
    out = ['<svg viewBox="0 0 %d %d" role="img">' % (W, H)]
    v = 0
    while v <= top:
        out.append('<line x1="%d" x2="%d" y1="%.1f" y2="%.1f" class="grid"/><text x="%d" y="%.1f" text-anchor="end">%g</text>' % (L, W - R, y(v), y(v), L - 10, y(v) + 5, v))
        v += step
    out.append('<line x1="%d" x2="%d" y1="%.1f" y2="%.1f" class="target"/><text x="%d" y="%.1f">%s</text>' % (L, W - R, y(target), y(target), L + 6, y(target) - 7, target_name))
    pts = " ".join("%.1f,%.1f" % (x(i), y(v)) for i, v in enumerate(values))
    out.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % (pts, colour))
    every = max(1, -(-len(labels) // 10))
    for i, (name, v) in enumerate(zip(labels, values)):
        out.append('<circle cx="%.1f" cy="%.1f" r="6" fill="%s"><title>%s: %.1f %s</title></circle>' % (x(i), y(v), colour, html.escape(name), v, unit))
        if i % every == 0 or i == len(labels) - 1:
            out.append('<text x="%.1f" y="%d" text-anchor="middle">%s</text>' % (x(i), H - B + 28, html.escape(name)))
        if i in (0, len(labels) - 1):
            out.append('<text x="%.1f" y="%.1f" text-anchor="middle" class="value">%.0f %s</text>' % (min(max(x(i), L + 40), W - R - 30), y(v) - 16, v, unit))
    return "\n".join(out + ["</svg>"])


def main():
    args = sys.argv[1:]
    opt = {"--scene": "", "--out": ""}
    for k in opt:
        if k in args:
            i = args.index(k)
            if i + 1 >= len(args):
                sys.exit("%s needs a value" % k)
            opt[k] = args[i + 1]
            del args[i:i + 2]
    if len(args) != 1:
        sys.exit(__doc__)
    runs, scenes = read(args[0], opt["--scene"])
    if not runs:
        sys.exit("no frame meter lines found in %s" % args[0])
    if len(scenes) > 1:
        sys.exit("the log holds several scenes, pick one with --scene: %s" % ", ".join(sorted(scenes)))
    labels = list(runs)
    out = opt["--out"] or os.path.join(os.path.dirname(os.path.abspath(args[0])), "bench_chart.html")
    rows = "".join("<tr><td>%s</td><td>%.1f</td><td>%.2f</td><td>%.1f</td></tr>" % (html.escape(n), 1000 / a, a, w) for n, (a, w) in runs.items())
    page = """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Speed by version</title><style>
body{background:#191919;color:#efefef;font:16px system-ui,sans-serif;max-width:1000px;margin:32px auto;padding:0 16px}
svg{width:100%%}svg text{fill:#9c9c9c;font-size:15px}svg .value{fill:#efefef;font-size:20px;font-weight:600}
.grid{stroke:#333}.target{stroke:#9c9c9c;stroke-width:1.5;stroke-dasharray:6 4}td,th{padding:4px 16px 4px 0;text-align:left}</style></head><body>
<h1>%s</h1><h2>Average speed, frames per second (higher is better)</h2>%s<h2>Longest freeze, ms (lower is better)</h2>%s
<table><tr><th>Build</th><th>FPS</th><th>Average, ms</th><th>Longest, ms</th></tr>%s</table></body></html>""" % (
        html.escape(scenes.pop()), chart(labels, [1000 / a for a, _ in runs.values()], "#00a888", "FPS", 60, "60 FPS"),
        chart(labels, [w for _, w in runs.values()], "#e76624", "ms", 33.3, "33 ms, two refreshes of a 60 Hz screen"), rows)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(page)
    print("%d builds -> %s" % (len(labels), out))


if __name__ == "__main__":
    main()
