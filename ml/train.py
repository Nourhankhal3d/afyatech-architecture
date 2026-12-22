"""Train the wait-time model (three quantiles) and export it as JSON for the Flutter app.

  python3 ml/train.py                 # trains on simulated clinic days
  python3 ml/train.py --csv real.csv  # trains on real rows (columns = FEATURES + wait)
"""
import argparse, json, shutil, sys
import numpy as np
from sklearn.ensemble import GradientBoostingRegressor
from simulate import FEATURES, simulate

ap = argparse.ArgumentParser()
ap.add_argument('--csv')
ap.add_argument('--days', type=int, default=4000)
ap.add_argument('--out', default='../assets/models/wait_model.json')
a = ap.parse_args()

if a.csv:
    data = np.loadtxt(a.csv, delimiter=',', skiprows=1)
    data = np.column_stack([np.arange(len(data)), data])
    source = 'real:' + a.csv
else:
    data = simulate(a.days)
    source = 'simulated'
g, X, y = data[:, 0], data[:, 1:-1], data[:, -1]
keep = y >= 0
g, X, y = g[keep], X[keep], y[keep]

# hold out whole days (never rows of a day that was trained on)
days = np.unique(g)
rng = np.random.default_rng(1)
test_days = set(rng.choice(days, size=len(days) // 5, replace=False))
te = np.array([d in test_days for d in g])
Xtr, ytr, Xte, yte = X[~te], y[~te], X[te], y[te]
print(f'rows train={len(ytr)} test={len(yte)} days={len(days)} source={source}')

QUANTILES = {'p25': 0.25, 'p50': 0.5, 'p75': 0.75}
models, preds = {}, {}
for name, q in QUANTILES.items():
    m = GradientBoostingRegressor(loss='quantile', alpha=q, n_estimators=60, max_depth=4,
                                  learning_rate=0.1, subsample=0.7, random_state=0)
    m.fit(Xtr, ytr)
    models[name], preds[name] = m, m.predict(Xte)

ahead, gap_mean = Xte[:, 0], Xte[:, 3]
base_fixed = (ahead + 1) * 15
base_smart = (ahead + 1) * gap_mean
# fair hand-made baseline: (ahead + c) x recent gap, with c chosen on TRAIN rows only
cs = np.arange(0, 2.01, 0.1)
c_best = cs[int(np.argmin([np.mean(np.abs((Xtr[:, 0] + c) * Xtr[:, 3] - ytr)) for c in cs]))]
base_tuned = (ahead + c_best) * gap_mean
mae = lambda p: float(np.mean(np.abs(p - yte)))
report = {
    'source': source, 'train_rows': int(len(ytr)), 'test_rows': int(len(yte)),
    'mae_minutes': {'fixed_15_per_patient': mae(base_fixed), 'ahead_times_recent_gap': mae(base_smart),
                    'tuned_ahead_times_recent_gap': mae(base_tuned),
                    'model_p50': mae(preds['p50'])},
    'coverage': {k: float(np.mean(yte <= preds[k])) for k in QUANTILES},
}
print(json.dumps(report, indent=2))


def tree(t):
    s = t.tree_
    return {'l': s.children_left.tolist(), 'r': s.children_right.tolist(),
            'f': s.feature.tolist(), 't': [round(float(v), 4) for v in s.threshold],
            'v': [round(float(v[0][0]), 4) for v in s.value]}


export = {'features': FEATURES, 'report': report, 'default_gap': 15.0, 'models': {}}
for name, m in models.items():
    export['models'][name] = {'init': round(float(m.init_.constant_.ravel()[0]), 4),
                              'lr': m.learning_rate, 'trees': [tree(e[0]) for e in m.estimators_]}
# golden vectors so the Dart implementation can be checked against scikit-learn
rows = Xte[:8]
export['golden'] = [{'x': [round(float(v), 4) for v in r],
                     **{k: round(float(models[k].predict(r.reshape(1, -1))[0]), 3) for k in models}}
                    for r in rows]
import os
os.makedirs(os.path.dirname(a.out), exist_ok=True)
json.dump(export, open(a.out, 'w'), separators=(',', ':'))
shutil.copyfile(a.out, '../functions/model/wait_model.json')  # the Cloud Function reads the same model
print('wrote', a.out, os.path.getsize(a.out) // 1024, 'KB')
