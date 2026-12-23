#!/bin/bash
set -euo pipefail

command -v python3 >/dev/null
command -v git >/dev/null
command -v g++ >/dev/null

kernel_env="$HOME/.venvs/hls4ml-shockley"
python3 -m venv "$kernel_env"
kernel_python="$kernel_env/bin/python"

# Versions used by the fork's tested Keras path. The notebook server has its own environment.
"$kernel_python" -m pip install \
    ipykernel \
    'numpy==1.26.4' \
    pandas \
    scikit-learn \
    matplotlib \
    pydot \
    'tensorflow==2.16.2' \
    'keras==3.12.0' \
    'hls4ml[keras-v3] @ git+https://github.com/fastmachinelearning/hls4ml.git@f6353bbfecd70ff0c884b95ccb70085fc5403261'

"$kernel_python" -m pip check
KERAS_BACKEND=tensorflow CUDA_VISIBLE_DEVICES=-1 "$kernel_python" -c \
    'import hls4ml, keras, sklearn, tensorflow; print("hls4ml", hls4ml.__version__); print("TensorFlow", tensorflow.__version__)'
"$kernel_python" -m ipykernel install --user --name hls4ml-shockley --display-name "hls4ml Shockley"
