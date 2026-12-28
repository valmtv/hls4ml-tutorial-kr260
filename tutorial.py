"""Shared K26 device and optional synthesis settings for Parts 1–6."""

import os
import shutil
import sys
from pathlib import Path

# This identifies the FPGA. Part 7 selects the KR260 carrier in Vivado.
PART = 'xck26-sfvc784-2LV-c'
BUILD = os.getenv('HLS4ML_BUILD', '0') == '1'


def check_tools():
    """Check the commands used by the optional HLS and RTL synthesis cells."""
    if not sys.platform.startswith('linux'):
        raise RuntimeError('Run synthesis on the Linux build host or unset HLS4ML_BUILD.')
    missing = [tool for tool in ('vitis-run', 'vivado') if not shutil.which(tool)]
    if missing:
        raise RuntimeError(f"Missing from PATH: {', '.join(missing)}. Start Jupyter in the AMD tools environment.")


def symbolic_paths():
    """Find the AMD math headers and simulation library needed by Part 6b."""
    root = os.getenv('HLS_ROOT') or os.getenv('XILINX_VITIS')
    runner = shutil.which('vitis-run')
    if root or runner:
        root = Path(root).expanduser() if root else Path(runner).resolve().parent.parent
        for path in (root, root.parent / 'Vitis_HLS', root.parent / 'Vivado'):
            if (path / 'include/hls_math.h').is_file() and (path / 'lnx64/lib/csim/libhlsmc++-GCC46.so').is_file():
                return dict(hls_include_path=str(path / 'include'), hls_libs_path=str(path / 'lnx64'))
    raise RuntimeError('Set HLS_ROOT to the AMD installation containing include/hls_math.h and lnx64/lib/csim.')


if BUILD:
    check_tools()
    print(f'Optional synthesis enabled for {PART}.')
else:
    print(f'CPU mode for {PART}. Part 7 builds the KR260 overlay separately.')
