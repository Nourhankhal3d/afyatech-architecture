"""Synthetic clinic-queue simulator. Produces the same observable features the app has at runtime.

There is no real queue history yet, so the model is trained on days simulated here. Every number
below is an ASSUMPTION about how clinics behave, not a measurement. Replace this file's output
with a CSV exported from Firestore `queue_entries` (see train.py --csv) once real data exists.
"""
import numpy as np

FEATURES = ['ahead', 'ahead_priority', 'called_today', 'gap_mean', 'gap_last',
            'since_last_call', 'hour', 'weekday']
DEFAULT_GAP = 15.0  # used by the app before two calls have happened


def simulate_day(rng, day_id):
    mu = float(np.clip(rng.lognormal(np.log(14), 0.4), 6, 40))   # doctor's typical visit, minutes
    noise = rng.uniform(0.2, 0.5)
    fatigue = rng.uniform(0.0, 0.25)                            # visits get longer through the day
    click = rng.uniform(0.3, 2.5)                               # receptionist delay to "next patient"
    open_h = rng.choice([8, 9, 10, 16])
    weekday = int(rng.integers(0, 7))
    n = int(rng.integers(6, 32))
    lunch = (open_h + 4.0) * 60 if rng.random() < 0.4 and open_h < 12 else None
    # check-in times (minutes from midnight), booked slots spread over the session
    span = n * mu * rng.uniform(0.7, 1.1)
    arrive = np.sort(open_h * 60 + rng.uniform(-5, span, n))
    urgent = rng.random(n) < 0.05
    noshow = rng.random(n) < 0.08
    new_visit = rng.random(n) < 0.4

    waiting, calls, order = [], [], []      # calls: (time, patient)
    pending = list(range(n))
    t = open_h * 60.0
    called_at = {}
    free_at = t
    lunch_done = False
    while pending or waiting:
        while pending and arrive[pending[0]] <= free_at:
            i = pending.pop(0)
            if urgent[i]:
                waiting.insert(0, i)
            else:
                waiting.append(i)
        if not waiting:
            free_at = arrive[pending[0]]
            continue
        if lunch and not lunch_done and free_at >= lunch:
            free_at += 30
            lunch_done = True
            continue
        i = waiting.pop(0)
        tc = free_at
        called_at[i] = tc
        calls.append((tc, i))
        if noshow[i]:
            dur = 15.0
        else:
            f = 1.3 if new_visit[i] else 0.8
            dur = mu * f * rng.lognormal(0, noise) * (1 + fatigue * (tc - open_h * 60) / 480)
        free_at = tc + dur + click

    # snapshots: while patient p waits, sample times between its check-in and its call
    rows = []
    times = [c[0] for c in calls]
    for p in range(n):
        for _ in range(int(rng.integers(1, 4))):
            t0 = rng.uniform(arrive[p], called_at[p]) if called_at[p] > arrive[p] else arrive[p]
            made = [(tc, q) for tc, q in calls if tc <= t0]
            gaps = [made[k + 1][0] - made[k][0] for k in range(len(made) - 1)][-5:]
            gaps = [min(g, 90) for g in gaps]
            # entries checked in by t0 and not yet called, in call order
            wait_now = [q for q in range(n) if arrive[q] <= t0 and called_at[q] > t0]
            wait_now.sort(key=lambda q: called_at[q])
            if p not in wait_now:
                continue
            idx = wait_now.index(p)
            rows.append([
                day_id, idx, sum(1 for q in wait_now[:idx] if urgent[q]), len(made),
                float(np.mean(gaps)) if gaps else DEFAULT_GAP, gaps[-1] if gaps else DEFAULT_GAP,
                min(t0 - (made[-1][0] if made else arrive[0]), 120.0),
                t0 / 60.0, weekday, called_at[p] - t0,
            ])
    return rows


def simulate(days, seed=7):
    rng = np.random.default_rng(seed)
    out = []
    for d in range(days):
        out += simulate_day(rng, d)
    return np.array(out, dtype=float)
