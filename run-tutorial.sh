#!/usr/bin/env bash
# Execute the same notebooks as the interactive KR260 route, retaining outputs separately.
set -euo pipefail
cd "$(dirname "$0")"
unset HLS4ML_BUILD
export JET_FLOW=tcl
kernel=${KERNEL_NAME:-hls4ml-shockley}
output="$PWD/executed/$kernel"
mkdir -p "$output"

lesson() {
    echo "Running $1"
    python -m nbconvert --to notebook --execute --ExecutePreprocessor.timeout=-1 \
        --ExecutePreprocessor.kernel_name="$kernel" --output-dir="$output" --output="$2" "$1"
}

case "${1:-}" in
    train|build)
        lesson 1_getting_started/1a_train_keras.ipynb 1a
        lesson 1_getting_started/1c_hls4ml_synth.ipynb 1c
        lesson 2_quantization/2a_qkeras.ipynb 2a
        if [[ "$1" == train ]]; then exit 0; fi
        ;;
    keras|qkeras|both) ;;
    validate)
        lesson 7_deployment/7c_validation.ipynb 7c
        echo "Open $output/7c.ipynb"
        exit 0
        ;;
    *)
        echo "Usage: bash run-tutorial.sh train|build|keras|qkeras|both|validate" >&2
        exit 2
        ;;
esac
for model in keras qkeras; do
    if [[ "$1" == build || "$1" == both || "$1" == "$model" ]]; then
        export JET_MODEL="$model"
        lesson 7_deployment/7a_bitstream.ipynb "7a-$model"
        python - "$output/7a-$model.ipynb" <<'PYTHON'
import json
import sys
from pathlib import Path

for cell in json.loads(Path(sys.argv[1]).read_text())["cells"]:
    for output in cell.get("outputs", []):
        for line in "".join(output.get("text", [])).splitlines():
            if line.startswith("Download "):
                print(line)
PYTHON
    fi
done
