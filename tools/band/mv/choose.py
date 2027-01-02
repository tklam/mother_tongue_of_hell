"""Takes the best pictures that the processor can draw in time: python3 choose.py <seconds of film> <workers> <hours> < the PROBE lines of film.py
Prints: smoothing passes, every how many pictures one is drawn, hours. Size and shadows are always the full ones."""
import sys
long, workers, hours = float(sys.argv[1]), int(sys.argv[2]), float(sys.argv[3]); seen = {}
for line in sys.stdin: _, s, t = line.split(); seen.setdefault(int(s), []).append(float(t))
workers_ = max(1, len(seen[2])); first = max(seen[1][1::2] or seen[1]) if workers_ == 1 else max(sorted(seen[1])[:workers_]); more = max(.5, max(seen[2]) - first)        # the very first picture also prepares things, so it does not count
for passes, every in ((8, 1), (4, 1), (2, 1), (1, 1), (2, 2), (1, 2)):
    need = long * 24 / every * (first + (passes - 1) * more + .4) * 1.1 / workers / 3600
    if need <= hours: break
print(passes, every, round(need, 1))
