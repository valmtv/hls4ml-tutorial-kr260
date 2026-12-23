#!/bin/bash
set -euo pipefail

command -v python3.12 >/dev/null
command -v git >/dev/null
command -v g++ >/dev/null

kernel_name=${KERNEL_NAME:-hls4ml-shockley}
kernel_env="$HOME/.venvs/$kernel_name"
kernel_python="$kernel_env/bin/python"
requirements="$(dirname "$0")/requirements-host.txt"
case "${1:-}" in
    --repair)
        # Resume the earlier installation that stopped at pip check.
        test -x "$kernel_python" || { echo "Run setup-shockley.sh first" >&2; exit 1; }
        "$kernel_python" -m pip install "$(grep '^xgboost @ ' "$requirements")"
        ;;
    "")
        python3.12 -m venv "$kernel_env"
        "$kernel_python" -m pip install --upgrade pip
        "$kernel_python" -m pip install -r "$requirements"
        ;;
    *) echo "Usage: bash setup-shockley.sh [--repair]" >&2; exit 2 ;;
esac
"$kernel_python" -m pip check
KERAS_BACKEND=tensorflow CUDA_VISIBLE_DEVICES=-1 "$kernel_python" - <<'PYTHON'
from importlib.util import find_spec

# Avoid importing PySR here because it can start a Julia installation.
required = "ipykernel nbconvert jupyterlab numpy pandas scipy sklearn matplotlib pydot brevitas onnx onnxscript onnxoptimizer qonnx snntorch conifer pysr sympy"
missing = [name for name in required.split() if find_spec(name) is None]
if missing:
    raise SystemExit(f"Missing host packages: {missing}. Run bash setup-shockley.sh without --repair.")

import hls4ml
import keras
import qkeras
import tensorflow
import torch
import xgboost

for package in (tensorflow, keras, torch, hls4ml, qkeras, xgboost):
    print(package.__name__, getattr(package, '__version__', package.__file__))
PYTHON
"$kernel_python" -m ipykernel install --user --name "$kernel_name" --display-name "hls4ml ($kernel_name)"
