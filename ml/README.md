# Wait-time model

Predicts minutes until a waiting patient is called (25th / 50th / 75th percentile).

* Model: scikit-learn `GradientBoostingRegressor` (quantile loss), 60 trees of depth 4 per quantile. Plain tabular regression, not RAG and not a language model.
* Inputs (8): patients ahead, priority patients ahead, calls so far today, mean and last gap between calls, minutes since the last call, hour, weekday.
* Training data: **simulated** clinic days (`simulate.py`), because no real queue history exists yet. Accuracy numbers in `assets/models/wait_model.json` (`report`) are on simulated held-out days and say nothing about real clinics.
* Run: `python3 ml/train.py` (needs numpy, scikit-learn). Output: `assets/models/wait_model.json`, evaluated in Dart by `lib/ETAModule/Logic/wait_model.dart`, checked against scikit-learn by `test/wait_model_test.dart`.
* Retrain on real data: export one row per (waiting patient, moment) with columns `ahead,ahead_priority,called_today,gap_mean,gap_last,since_last_call,hour,weekday,wait` and run `python3 ml/train.py --csv rows.csv`.
