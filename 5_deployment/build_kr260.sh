#!/usr/bin/env bash
set -euo pipefail

deployment_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
tutorial_dir=$(dirname -- "$deployment_dir")
kernel_project="$tutorial_dir/hls4ml_prjs/jet_kv260"
hls_dir="$kernel_project/vitis_workspace/myproject"
hls_work_dir="$hls_dir/hls_2026_1_check"
build_root="$tutorial_dir/hls4ml_prjs/jet_kr260"

command -v vitis-run >/dev/null
command -v vivado >/dev/null
for artifact in "$hls_work_dir/hls/syn/report/csynth.rpt" "$kernel_project/export/test.npz"; do
    if [[ ! -s "$artifact" ]]; then
        printf 'Missing %s. Complete 5a in CPU mode and the HLS synthesis check first.\n' "$artifact" >&2
        exit 1
    fi
done

mkdir -p "$build_root"
build_dir=$(mktemp -d "$build_root/build.XXXXXX")
printf 'KR260 build directory: %s\n' "$build_dir"
ip_archive="$build_dir/accelerator.zip"
package_config="$hls_dir/kr260_package.${build_dir##*.}.cfg"
trap 'rm -f -- "$package_config"' EXIT

# Preserve the original HLS sources and the configuration used by 5a.
sed -e 's/^package\.output\.format=.*/package.output.format=ip_catalog/' \
    "$hls_dir/hls_kernel_config_csim.cfg" > "$package_config"
printf '\npackage.output.file=%s\n' "$ip_archive" >> "$package_config"
(
    cd "$hls_dir"
    vitis-run --mode hls --package --config "$package_config" --work_dir "$hls_work_dir"
) 2>&1 | tee "$build_dir/package.log"

python3 -m zipfile -e "$ip_archive" "$build_dir/ip_repo"
(
    cd "$build_dir"
    vivado -mode batch -nojournal -source "$deployment_dir/build_kr260.tcl" \
        -tclargs "$build_dir"
) 2>&1 | tee "$build_dir/build.log"

cp "$kernel_project/export/test.npz" "$deployment_dir/validate_kr260.py" "$build_dir/overlay/"
(
    cd "$build_dir/overlay"
    python3 -m zipfile -c "$build_dir/kr260.zip" system.bit system.hwh test.npz validate_kr260.py
)
printf '\nBoard package: %s/kr260.zip\n' "$build_dir"
