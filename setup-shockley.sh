#!/bin/bash
set -euo pipefail

command -v python3.12 >/dev/null
command -v git >/dev/null
command -v g++ >/dev/null

kernel_name=${KERNEL_NAME:-hls4ml-shockley}
kernel_env="$HOME/.venvs/$kernel_name"
python3.12 -m venv "$kernel_env"
kernel_python="$kernel_env/bin/python"
"$kernel_python" -m pip install --upgrade pip
"$kernel_python" -m pip install -r "$(dirname "$0")/requirements-host.txt"
"$kernel_python" -m pip check
KERAS_BACKEND=tensorflow CUDA_VISIBLE_DEVICES=-1 "$kernel_python" - <<'PYTHON'
import hls4ml
import keras
import qkeras
import tensorflow
import torch

for package in (tensorflow, keras, torch, hls4ml, qkeras):
    print(package.__name__, getattr(package, '__version__', package.__file__))
PYTHON
"$kernel_python" -m ipykernel install --user --name "$kernel_name" --display-name "hls4ml ($kernel_name)"
