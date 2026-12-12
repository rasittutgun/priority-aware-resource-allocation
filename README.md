# Revision

Octave code for the revised scheduler, the reference schedulers and the
evaluation in Section 5 of the manuscript.

## Folder layout

| Folder | Contents |
| --- | --- |
| `src/` | Scheduler, reference schedulers, slot placement, simulator, traffic model, metrics, helpers |
| `tests/` | Worked-example trace, unit and stress tests, smoke test of the full pipeline |
| `experiments/` | Pilot run, sweep definition and runner, result collection, figures, `numbers.tex` |
| `output/` | `results.csv`, `results_latq.mat`, `pilot_results.csv`, `numbers.tex`, `figures/`, `runs/` (one file per simulation run) |
| `logs/` | Test, smoke-test and sweep logs |

## Running

Start Octave in the repository root and add the subfolders to the path:

```
>> setup_paths
>> test_trace        % worked example: legacy reproduction + revised result
>> test_alloc_units  % unit tests U1-U8 + 3000-case stress test
>> run_pilot         % all schedulers at loads 0.6 / 1.0 / 1.5 -> output/pilot_results.csv
```

Full evaluation (548 runs, about 4-8 h on 2 cores, runs in the background):

```
bash run_all.sh      # tests -> smoke test -> 2 parallel sweeps -> output/
```

Progress: `tail -f logs/sweep_shard1.log logs/sweep_shard2.log`. Finished when
`logs/run_all.log` ends with `ALL DONE`. A stopped sweep resumes where it left
off (run the script again).

Regenerate only the LaTeX numbers or the figures from an existing `output/results.csv`:

```
>> setup_paths
>> make_numbers_tex  % -> output/numbers.tex (copy it next to the manuscript)
>> make_figures      % -> output/figures/ (needs output/results_latq.mat)
```

## Files

| File | Purpose |
| --- | --- |
| `setup_paths.m` | Adds `src/`, `tests/`, `experiments/` to the path and moves to this folder |
| `run_all.sh` | One command for the full evaluation |
| `src/alloc_proposed.m` | Revised scheduler (Algorithm 1). Every change is a `cfg` flag, so the global-expiring variant (GEV) and each ablation run from the same code |
| `src/alloc_baseline.m` | FCFS-DAMA, Round-Robin, Strict Priority, Proportional Fair, EDF |
| `src/place_slots.m` | Slot placement shared by the proposed scheme and all baselines |
| `src/run_frames.m` | Multi-frame simulation: queues, deadlines, drops, EDF service per terminal |
| `src/traffic_model.m` | Per-terminal class, priority, deadline and arrival rate |
| `src/sim_params.m` | All simulation parameters with defaults (basis of Table 5) |
| `src/metrics.m` | PDR per class, latency (mean, p95) in ms, Jain overall and per class, utilization, throughput, run time, channel switches |
| `src/scheme_list.m` | The schedulers compared in Section 5. The scheme named `Proposed (v1)` in `results.csv` is the global-expiring variant, labelled GEV in the paper and the figures |
| `src/make_frame.m` | Initialized time-frequency matrix |
| `src/check_allocation.m` | Invariants: reserved cells untouched, no double booking, half-duplex, counts |
| `src/print_tf.m` | Prints a time-frequency matrix |
| `src/poisson_rnd.m`, `src/set_seed.m` | Helpers (no statistics package needed; reproducible seeds) |
| `tests/test_trace.m` | Worked example of the manuscript |
| `tests/test_alloc_units.m` | Unit and stress tests |
| `tests/smoke_test.m` | Whole pipeline on tiny runs, run before the sweep |
| `experiments/run_pilot.m` | Short pilot of all schedulers |
| `experiments/sweep_jobs.m` | All 548 runs: main (on/off), Poisson, number of channels, run time vs K, ablation |
| `experiments/run_sweep.m` | Runs one shard of the jobs, one result file per run, resumable |
| `experiments/collect_results.m`, `experiments/read_results.m` | `output/runs/*.mat` -> `output/results.csv`, `output/results_latq.mat` |
| `experiments/make_figures.m` | Figures with 95% confidence intervals (PDF + EPS) |
| `experiments/make_numbers_tex.m` | `numbers.tex`: a LaTeX macro for every reported value |
