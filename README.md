# hls4ml tutorial for the Kria KV260

Train a jet tagger in Jupyter, compare it with compiled fixed-point C++, then build and test a PYNQ overlay. The shortest route is **1a → 1c → 5a → 5b**. Part 5a also runs in CPU mode. Parts 5b and 6c run on the board.

The lab has KR260 boards. The deployment notebooks currently target KV260. The host notebooks can run now in CPU mode. Hardware validation on KR260 requires a KR260 build.

## Start on the host

The project targets a native Ubuntu 24.04 x86-64 host. AMD lists Ubuntu 24.04 for both [Vitis 2025.2](https://docs.amd.com/r/2025.2-English/ug1742-vitis-release-notes/Installation-Requirements) and [Vivado 2025.2](https://docs.amd.com/r/2025.2-English/ug973-vivado-release-notes-install-license/Supported-Operating-Systems). No Docker setup is required. Use a Linux machine with Git, a C++ compiler (`g++`), Conda and internet access. Run from the repository root. Allow space for the ML libraries, Git submodules and datasets. The first run downloads the OpenML jets dataset. The CNN downloads SVHN and PySR installs Julia separately.

```bash
conda env create -f environment.yml -n hls4ml-kv260
conda activate hls4ml-kv260
python -m ipykernel install --user --name hls4ml-kv260 --display-name "hls4ml KV260"
jupyter lab
```

On an existing Jupyter server, refresh the page after registering the kernel. Select **hls4ml KV260** and use **Restart Kernel and Run All Cells** in each notebook. Keep the notebook in its chapter folder since paths are relative to that folder. Rerun 1a to create the native Keras checkpoint even if an old HDF5 model exists.

### Remote lab account

On the Ubuntu host, activate the environment and launch Jupyter from this checkout. For hardware runs, first source the AMD settings and export the build flag as described below.

```bash
jupyter lab --no-browser --ip=127.0.0.1 --port=8888 --ServerApp.port_retries=0
```

On your own computer, replace the account and host with the assigned SSH details. Keep the tunnel open. Use the URL printed by Jupyter, changing the local port to 8873 and keeping the token private.

```bash
ssh -N -L 8873:127.0.0.1:8888 account@ubuntu-host
```

### Intel Mac CPU setup

For an Intel Mac with Xcode command line tools and `uv`, use the separate CPU environment below. Graphviz's `dot` enables optional network diagrams. The XGBoost wheel also needs OpenMP (`brew install libomp` if missing).

```bash
uv venv --python 3.11 .venv
source .venv/bin/activate
uv pip install -r requirements-macos-intel.txt
export JULIA_DEPOT_PATH="$PWD/.runs/julia"  # keep the PySR packages local
jupyter lab
```

## Notebook order

CPU mode skips synthesis, linking and hardware reports. Checkpoints, datasets and generated projects are saved under `models/`, `data/` and `hls4ml_prjs/`.

| Chapter | Inputs and outputs |
|---|---|
| [1a Keras](1_getting_started/1a_train_keras.ipynb) and [1b PyTorch](1_getting_started/1b_train_pytorch.ipynb) | Either creates the shared standardized train/test split. Each saves its own model. Run both for the full course. |
| [1c Conversion](1_getting_started/1c_hls4ml_synth.ipynb) | Select the trained framework with `MODEL_TYPE`. Compare its predictions with the compiled model. |
| [2a QKeras](2_quantization/2a_qkeras.ipynb) and [2b Brevitas](2_quantization/2b_brevitas.ipynb) | Run 1a before 2a and 1b before 2b. Compare quantized networks with their baselines. |
| [3a Reuse](3_advanced_config/3a_reuse_factor.ipynb) and [3b Profiling](3_advanced_config/3b_profiling.ipynb) | Use the same framework as 1c. For the report comparison, synthesize 1c first. |
| [4a CNN](4_advanced_models/4a_qkeras_cnn_svhn.ipynb) and [4b SNN](4_advanced_models/4b_snn.ipynb) | Standalone SVHN and synthetic time-series lessons. NeuroBench metrics are optional. |
| [5a Build](5_deployment/5a_build_kv260.ipynb) and [5b Board validation](5_deployment/5b_validate_pynq.ipynb) | Use the 1a Keras model. The board notebook travels with its own driver and reference data. |
| [6a BDT](6_more_models/6a_bdt.ipynb) and [6b Symbolic regression](6_more_models/6b_symbolic_regression.ipynb) | 6a uses a Part 1 baseline and a separate Conifer design. Extract its ZIP on the board to run [6c](6_more_models/6c_validate_bdt.ipynb). 6b uses the shared data. Its symbolic C++ stage requires AMD math libraries. |

## Build on Linux with AMD 2025.2

The [hls4ml VitisUnified documentation](https://fastmachinelearning.org/hls4ml/backend/vitis_unified.html) lists KV260 support for matching Vivado and Vitis 2025.2. Install K26 device support and the KV260 board files. The [pinned platform Tcl](https://github.com/fastmachinelearning/hls4ml/blob/f6353bbfecd70ff0c884b95ccb70085fc5403261/hls4ml/templates/vitis_unified/kv260/tcl_scripts/kv260_axi_all_platform_2025.2.tcl) selects SOM 1.4 and carrier 1.3. These board files describe the module and carrier interfaces to Vivado on the build host. To check installation, run the following in the Vivado Tcl console and inspect the returned part and board versions.

```tcl
get_parts -quiet xck26-sfvc784-2LV-c
get_board_parts -quiet *kv260*
```

Follow [AMD's environment setup](https://docs.amd.com/r/2025.2-English/ug1742-vitis-release-notes/Setting-Up-the-Environment-to-Run-the-Vitis-Software-Platform) and replace the example installation path. Use a short project path without spaces. If training elsewhere, copy `models/keras_model_part1.keras` and the matching `data/jet-tagging/` to the build checkout.

```bash
conda activate hls4ml-kv260
source /tools/Xilinx/2025.2/Vitis/settings64.sh
export HLS4ML_BUILD=1
command -v vivado v++ vitis-run xclbinutil
jupyter lab
```

Open 5a in the Jupyter session launched from this shell and run all cells. For remote access, use the Jupyter launch command from the remote lab section instead. The build flag enables hardware steps in the host notebooks. Unset it and restart Jupyter for CPU mode. For 6b, set `HLS_ROOT` to the installation containing `include/hls_math.h` and `lnx64/lib/csim` if autodetection fails.

## Deploy and check predictions

If the Ubuntu host can reach the KV260 over the lab network, open a second tunnel from your computer. Replace `BOARD_IP` with the address reachable from the host. Change port 9090 if the lab uses a different [Kria-PYNQ Jupyter port](https://github.com/Xilinx/Kria-PYNQ#3-open-jupyter).

```bash
ssh -N -L 8874:BOARD_IP:9090 account@ubuntu-host
```

Open [the board's JupyterLab](http://127.0.0.1:8874/lab) and sign in with the lab's board credentials. The host JupyterLab on local port 8873 and board JupyterLab on local port 8874 have separate filesystems. Download the ZIP from the host, upload it to the board and extract it in the board's Jupyter terminal with `unzip kv260.zip -d jet-run`.

1. Inspect routed timing, clock and resource reports in `hls4ml_prjs/jet_kv260/final_reports/`. Resolve timing violations before deploying. Transfer `hls4ml_prjs/jet_kv260/kv260.zip` from the successful build to the KV260.
2. Extract into a fresh folder. Keep `system.bit`, `system.hwh`, `axi_master_driver.py`, `test.npz`, `build.json` and the 5b notebook together.
3. On the board, use the [Kria-PYNQ](https://github.com/Xilinx/Kria-PYNQ) Jupyter kernel with FPGA programming access, NumPy and `nest_asyncio`. The lab reports Ubuntu 22.04.4 and PYNQ 3.0.1. The host training environment is unnecessary here. Make sure the board is free before loading an overlay.
4. Run 5b from the extracted folder. Record accelerator throughput, class agreement and maximum absolute error. The notebook requires identical class decisions and an absolute score error of at most 1e-6 against the compiled 5a reference. Keep `kv260_predictions.npy` and the executed notebook with the build reports.

See [migration and validation notes](MIGRATION.md) for what has been tested. The [upstream slides](https://docs.google.com/presentation/d/1c4LvEc6yMByx2HJs8zUP5oxLtY6ACSizQdKvw5cg5Ck/edit?usp=sharing) provide background. Files in `archived/` describe older platforms.

```{tableofcontents}
```
