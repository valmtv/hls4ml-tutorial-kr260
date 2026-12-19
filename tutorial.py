"""Common host settings for the KV260 notebooks."""

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

PART = 'xck26-sfvc784-2LV-c'
BUILD = os.getenv('HLS4ML_BUILD', '0') == '1'


def check_tools(*, link=False):
    """Fail before a requested build if the kernel inherited an old toolchain."""
    tools = ['vivado', 'vitis-run', 'v++']
    if link:
        tools.append('xclbinutil')
    missing = [tool for tool in tools if not shutil.which(tool)]
    if not sys.platform.startswith('linux') or missing or not os.getenv('XILINX_VITIS'):
        raise RuntimeError(
            f'Source AMD 2025.2 settings64.sh on Linux before launching Jupyter. Missing tools: {missing}'
        )
    for tool, flag in [('vivado', '-version'), ('v++', '--version')]:
        result = subprocess.run([tool, flag], capture_output=True, text=True, check=True)
        version = result.stdout + result.stderr
        if not re.search(r'\b[vV]?2025\.2\b', version):
            raise RuntimeError(f'Expected {tool} 2025.2, got {version[:300]}')
    print(f'Building for {PART} with AMD 2025.2')


def symbolic_paths():
    """The symbolic backend needs proprietary math headers even for emulation."""
    root = Path(os.environ.get('HLS_ROOT', os.environ['XILINX_VITIS']))
    for path in (root, root.parent / 'Vitis_HLS', root.parent / 'Vivado'):
        if (path / 'include/hls_math.h').exists() and (path / 'lnx64/lib/csim/libhlsmc++-GCC46.so').exists():
            return dict(hls_include_path=str(path / 'include'), hls_libs_path=str(path / 'lnx64'))
    raise RuntimeError('Set HLS_ROOT to the AMD installation containing include/hls_math.h and lnx64/lib/csim.')


if BUILD:
    check_tools()
else:
    print(f'CPU mode for {PART}. Set HLS4ML_BUILD=1 before launching Jupyter for synthesis.')
