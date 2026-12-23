#!/usr/bin/env bash
# Execute the same notebooks as the interactive KR260 route, retaining outputs separately.
set -euo pipefail
cd "$(dirname "$0")"
unset HLS4ML_BUILD
export JET_FLOW=tcl
kernel=${KERNEL_NAME:-hls4ml-shockley}
output="$PWD/executed/$kernel"
mkdir -p "$output"
python - "$kernel" <<'PYTHON'
import sys
from jupyter_client.kernelspec import KernelSpecManager

if sys.argv[1] not in KernelSpecManager().find_kernel_specs():
    raise SystemExit(f"Missing kernel {sys.argv[1]}. Finish setup with KERNEL_NAME={sys.argv[1]} bash setup-shockley.sh")
PYTHON

lesson() {
    echo "Running $1"
    python -m nbconvert --to notebook --execute --ExecutePreprocessor.timeout=-1 \
        --ExecutePreprocessor.kernel_name="$kernel" --output-dir="$output" --output="$2" "$1"
}

case "${1:-}" in
    all)
        # Run independent chapters in order. Part 6c needs a separate KV260.
        start=${2:-1a}
        pending=true
        for notebook in 1_getting_started/*.ipynb 2_quantization/*.ipynb 3_advanced_config/*.ipynb \
                        4_advanced_models/*.ipynb 6_more_models/6[ab]_*.ipynb; do
            name=${notebook##*/}
            id=${name%%_*}
            if [[ "$id" == "$start" ]]; then pending=false; fi
            if [[ "$pending" == true ]]; then continue; fi
            lesson "$notebook" "$id" || {
                echo "After fixing the error, resume with bash run-tutorial.sh all $id" >&2
                exit 1
            }
        done
        if [[ "$pending" == true ]]; then echo "Unknown host lesson: $start" >&2; exit 2; fi
        ;;
esac

case "${1:-}" in
    train|build)
        lesson 1_getting_started/1a_train_keras.ipynb 1a
        lesson 1_getting_started/1c_hls4ml_synth.ipynb 1c
        lesson 2_quantization/2a_qkeras.ipynb 2a
        if [[ "$1" == train ]]; then exit 0; fi
        ;;
    all|keras|qkeras|both) ;;
    validate)
        lesson 7_deployment/7c_validation.ipynb 7c
        echo "Open $output/7c.ipynb"
        exit 0
        ;;
    *)
        echo "Usage: bash run-tutorial.sh all [START]|train|build|keras|qkeras|both|validate" >&2
        exit 2
        ;;
esac
for model in keras qkeras; do
    if [[ "$1" == all || "$1" == build || "$1" == both || "$1" == "$model" ]]; then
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
echo "On the KR260, run 7b once per ZIP in separate folders. Return the prediction files to 7_deployment/ and run bash run-tutorial.sh validate."
