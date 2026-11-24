#!/bin/bash
# Full evaluation: unit tests -> smoke test of the whole pipeline -> full
# sweep on two parallel Octave processes -> results, figures, numbers.tex.
# Survives closing the terminal. A stopped sweep resumes: run this again.
#
# Octave is found automatically (PATH, Homebrew, Snap, Flatpak, or a shell alias).
# To force a command:  OCTAVE="/path/to/octave" bash run_all.sh
cd "$(dirname "$0")" || exit 1
mkdir -p logs output

find_octave() {
  if [ -n "$OCTAVE" ]; then echo "$OCTAVE"; return 0; fi
  for c in octave octave-cli /opt/homebrew/bin/octave /usr/local/bin/octave /usr/bin/octave \
           /snap/bin/octave /var/lib/flatpak/exports/bin/org.octave.Octave \
           "$HOME/.local/share/flatpak/exports/bin/org.octave.Octave"; do
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return 0; fi
  done
  if command -v flatpak >/dev/null 2>&1 && flatpak info org.octave.Octave >/dev/null 2>&1; then
    echo "flatpak run org.octave.Octave"; return 0
  fi
  # alias defined in the interactive shell (~/.bashrc)
  local a
  a=$(bash -ic 'alias octave 2>/dev/null' 2>/dev/null | sed -n "s/^alias octave='\(.*\)'$/\1/p")
  if [ -n "$a" ]; then echo "$a"; return 0; fi
  return 1
}

OCT=$(find_octave)
if [ -z "$OCT" ]; then
  echo "Could not find Octave. Run 'type octave' in your terminal and start this script as:"
  echo "  OCTAVE=\"<what type octave shows>\" bash run_all.sh"
  exit 1
fi
export OCT
echo "Using Octave: $OCT"

echo "1/3 Unit tests..."
$OCT --no-gui --eval "setup_paths; test_trace; test_alloc_units" > logs/tests.txt 2>&1
if ! grep -q "All 8 tests passed" logs/tests.txt; then
  echo "Tests failed - nothing started. See logs/tests.txt"; exit 1
fi

echo "2/3 Smoke test of the full pipeline (a few minutes)..."
$OCT --no-gui --eval "setup_paths; smoke_test" > logs/smoke.txt 2>&1
if ! grep -q "SMOKE TEST PASSED" logs/smoke.txt; then
  echo "Smoke test failed - nothing started. See logs/smoke.txt"; exit 1
fi

echo "3/3 Starting the sweep on 2 cores in the background."
nohup bash -c '
  $OCT --no-gui --eval "setup_paths; run_sweep(1,2)" > logs/sweep_shard1.log 2>&1 &
  $OCT --no-gui --eval "setup_paths; run_sweep(2,2)" > logs/sweep_shard2.log 2>&1 &
  wait
  echo "Sweep finished $(date). Collecting results..."
  $OCT --no-gui --eval "setup_paths; collect_results; make_numbers_tex; make_figures"
  echo "ALL DONE $(date)"
' > logs/run_all.log 2>&1 &

echo "Running (PID $!). Progress: tail -f logs/sweep_shard1.log logs/sweep_shard2.log"
echo "Finished when logs/run_all.log ends with ALL DONE."
