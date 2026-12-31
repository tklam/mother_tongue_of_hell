"""Takes one step with each leg out of recordings of people walking, for tools/gait.py: how every part of the body is turned, 40 times in a stride.
The recordings are from the motion library of Carnegie Mellon University (http://mocap.cs.cmu.edu, "free for all uses"), as the BVH files of Bruce Hahne:
https://github.com/una-dinosauria/cmu-mocap. The two halves of the stride are evened out, so that nobody limps and the loop has no seam.
Run: python3 tools/make_walks.py <folder with the .bvh files> (needs numpy). Writes tools/walks.json."""
import json, os, sys, numpy as np
WHO = {"Player": "35_10", "Mage": "12_01", "Rogue": "02_01", "Barbarian": "07_02", "Knight": "16_15"}
BONES = {"pelvis": "Hips", "spine_01": "LowerBack", "spine_02": "Spine", "spine_03": "Spine1", "thigh_l": "LeftUpLeg", "calf_l": "LeftLeg", "foot_l": "LeftFoot", "ball_l": "LeftToeBase", "upperarm_l": "LeftArm", "lowerarm_l": "LeftForeArm"}
BONES.update({k[:-1] + "r": v.replace("Left", "Right") for k, v in BONES.items() if k.endswith("_l")})
NEXT = {"thigh": "Leg", "calf": "Foot", "upperarm": "ForeArm", "lowerarm": "Hand"}
N = 40

def read(path):
    L = open(path).read().split("\n"); J, open_, i = [], [], 0
    while not L[i].startswith("MOTION"):
        t = L[i].split(); i += 1
        if not t: continue
        if t[0] in ("ROOT", "JOINT"): J.append(dict(name=t[1], up=open_[-1] if open_ else -1, ch=[])); now = len(J) - 1
        elif t[0] == "End": J.append(dict(name="End" + J[now]["name"], up=now, ch=[])); now = len(J) - 1
        elif t[0] == "{": open_.append(now)
        elif t[0] == "}": open_.pop()
        elif t[0] == "OFFSET": J[now]["at"] = np.array(t[1:4], float)
        elif t[0] == "CHANNELS": J[now]["ch"] = t[2:]
    return J, float(L[i + 2].split()[-1]), np.array([l.split() for l in L[i + 3:] if l.strip()], float)

def about(axis, degrees):
    a = np.radians(degrees); R = np.zeros((len(a), 3, 3)); i, j, k = {"X": (0, 1, 2), "Y": (1, 2, 0), "Z": (2, 0, 1)}[axis]
    R[:, i, i] = 1; R[:, j, j] = R[:, k, k] = np.cos(a); R[:, k, j] = np.sin(a); R[:, j, k] = -np.sin(a); return R

def joints(J, M):
    turns, places, c = [], [], 0
    for j in J:
        R = np.repeat(np.eye(3)[None], len(M), 0); T = np.repeat(j["at"][None], len(M), 0)
        for h in j["ch"]:
            if h.endswith("position"): T[:, "XYZ".index(h[0])] = M[:, c]
            else: R = R @ about(h[0], M[:, c])
            c += 1
        up = j["up"]; turns.append(R if up < 0 else turns[up] @ R); places.append(T if up < 0 else places[up] + np.einsum("nij,nj->ni", turns[up], T))
    return np.array(turns), np.array(places)

def nearest(R): u, _, v = np.linalg.svd(R); d = np.sign(np.linalg.det(u @ v)); u[..., -1] *= d[..., None]; return u @ v      # the turn nearest to an average of turns

def stride(path):
    J, dt, M = read(path); G, P = joints(J, M); at = {j["name"]: i for i, j in enumerate(J)}; hip = P[at["Hips"]][1:]
    way = hip[-1] - hip[0]; way[1] = 0; way /= np.linalg.norm(way); turn = about("Y", np.degrees([-np.arctan2(way[0], way[2])]))[0]; C = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)      # facing -y, z up
    leg = sum(np.linalg.norm(J[at[n]]["at"]) for n in ("LeftLeg", "LeftFoot")); hip = hip @ (C @ turn).T / leg
    apart = (P[at["LeftFoot"]] - P[at["RightFoot"]])[1:] @ way; apart = np.convolve(apart, np.ones(9) / 9, "same")
    tops = [i for i in range(20, len(apart) - 20) if apart[i] == apart[i - 20:i + 21].max() and apart[i] > 0]; long = min(np.diff(tops), key=lambda d: abs(d - np.median(np.diff(tops))))
    starts = [a for a, b in zip(tops, tops[1:]) if abs(b - a - long) < 8]; ends = [tops[tops.index(a) + 1] for a in starts]
    def phase(X):                                   # averages the strides; the end runs over into the beginning
        out = 0
        for a, b in zip(starts, ends):
            f = lambda p: X[np.clip(np.round(a + p * (b - a)).astype(int), 0, len(X) - 1)]; p = np.arange(N) / N; k = np.clip((p - .86) / .14, 0, 1).reshape(-1, *[1] * (X.ndim - 1)); k = k * k * (3 - 2 * k); out = out + f(p) * (1 - k) + f(p - 1) * k
        return out / len(starts)
    made = {}
    for ours, theirs in BONES.items(): D = G[at[theirs]][1:] @ G[at[theirs]][0].T; made[ours] = phase(C @ turn @ D @ C.T)
    S = np.diag([-1., 1, 1]); other = lambda n: n[:-1] + {"l": "r", "r": "l"}[n[-1]] if n[-2:] in ("_l", "_r") else n; half = lambda X: np.roll(X, -N // 2, 0)
    even = {n: nearest((made[n] + S @ half(made[other(n)]) @ S) / 2) for n in made}
    limbs = {n: ((lambda d: C @ (d / np.linalg.norm(d)))(P[at[{"l": "Left", "r": "Right"}[n[-1]] + NEXT[n.split("_")[0]]]][0] - P[at[BONES[n]]][0])).round(5).tolist() for n in made if n.split("_")[0] in NEXT}
    side = phase(hip[:, :1] - np.linspace(hip[0, 0], hip[-1, 0], len(hip))[:, None])[:, 0]; side = (side - half(side)) / 2
    fast = np.linalg.norm(hip[ends[-1]] - hip[starts[0]]) / ((ends[-1] - starts[0]) * dt)
    return dict(seconds=round(float(long * dt), 4), legs_a_second=round(float(fast), 4), side=side.round(5).tolist(), limbs=limbs, turns={n: R.reshape(N, 9).round(5).tolist() for n, R in even.items()}, source="CMU " + os.path.basename(path)[:-4])

if __name__ == "__main__":
    out = {w: stride(os.path.join(sys.argv[1], f + ".bvh")) for w, f in WHO.items()}
    for w, s in out.items(): print(w, s["source"], s["seconds"], "s, leg lengths a second", s["legs_a_second"], "side", max(s["side"]))
    json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "walks.json"), "w"), separators=(",", ":"))
