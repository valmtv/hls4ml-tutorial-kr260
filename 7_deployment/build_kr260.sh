#!/usr/bin/env bash
set -euo pipefail

deployment_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
kernel_project=${1:?Pass the absolute run directory from Part 7a}
hls_dir="$kernel_project/vitis_workspace/myproject"
hls_work_dir="$hls_dir/kernel"
build_dir="$kernel_project/vivado"

case "${2:-auto}" in
    auto|prepare|finish) stage=${2:-auto} ;;
    *) echo "Use auto, prepare or finish" >&2; exit 2 ;;
esac
command -v vitis-run >/dev/null
command -v vivado >/dev/null
for artifact in "$hls_work_dir/hls/syn/report/csynth.rpt" "$kernel_project/export/inputs.npz"; do
    if [[ ! -s "$artifact" ]]; then
        printf 'Missing %s. Run the prediction and synthesis cells in 7a first.\n' "$artifact" >&2
        exit 1
    fi
done

if [[ "$stage" != finish ]]; then
    if [[ -e "$build_dir" ]]; then
        mv "$build_dir" "$kernel_project/previous-$(date +%s)-$$"
    fi
    mkdir "$build_dir"
    printf 'KR260 build directory: %s\n' "$build_dir"
    ip_archive="$build_dir/accelerator.zip"
    package_config="$hls_dir/kr260_package.cfg"
    trap 'rm -f -- "$package_config"' EXIT

    # Preserve the original HLS sources and the configuration used by 7a.
    sed -e 's/^package\.output\.format=.*/package.output.format=ip_catalog/' \
        "$hls_dir/hls_kernel_config_csim.cfg" > "$package_config"
    printf '\npackage.output.file=%s\n' "$ip_archive" >> "$package_config"
    (
        cd "$hls_dir"
        vitis-run --mode hls --package --config "$package_config" --work_dir "$hls_work_dir"
    ) 2>&1 | tee "$build_dir/package.log"

    python3 -m zipfile -e "$ip_archive" "$build_dir/ip_repo"
fi
if [[ "$stage" == prepare ]]; then
    echo "Add $build_dir/ip_repo to the Vivado IP catalog."
    exit 0
fi
(
    cd "$build_dir"
    vivado -mode batch -nojournal -source "$deployment_dir/build_kr260.tcl" \
        -tclargs "$build_dir" "$stage"
) 2>&1 | tee "$build_dir/build.log"

cp "$kernel_project/export/inputs.npz" "$deployment_dir/kr260.py" "$deployment_dir/7b_deployment.ipynb" "$build_dir/overlay/"
(
    cd "$build_dir/overlay"
    python3 -m zipfile -c "$build_dir/kr260.zip" system.bit system.hwh inputs.npz kr260.py 7b_deployment.ipynb
)
printf '\nBoard package: %s/kr260.zip\n' "$build_dir"
