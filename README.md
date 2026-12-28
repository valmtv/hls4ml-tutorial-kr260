# hls4ml tutorial for the Kria KR260

How do we get from a trained neural network to a prediction on an FPGA? We'll train a classifier for particle jets, convert it to fixed-point arithmetic and run it on a Kria KR260. Then we'll compare all five scores for each jet with the predictions we made on the host.

This fork adapts the [hls4ml tutorial](https://github.com/fastmachinelearning/hls4ml-tutorial) for the KR260. The original Part 7 used a QKeras checkpoint from an older course and a PYNQ-Z2. Choose the Keras baseline from Part 1a or the quantization-aware model from Part 2a. The three original notebooks remain in `archived/`.

We tested the Tcl build with Vitis and Vivado 2026.1 on Linux and ran both models on a KR260. For each model, all 1,024 predicted classes matched the fixed-point C++ reference and all five scores per jet agreed within `1e-6`. Your classification accuracy can vary with training.

## Which notebook do I open?

| Lesson | Where | What you'll do |
| --- | --- | --- |
| [1a · Getting started with Keras](1_getting_started/1a_train_keras.ipynb) | Host | Download the data, train a network and save its weights and test set. |
| [1c · Convert to hls4ml](1_getting_started/1c_hls4ml_synth.ipynb) | Host | Select `MODEL_TYPE = 'keras'` and compare predictions after conversion. |
| [2a · Quantization with QKeras](2_quantization/2a_qkeras.ipynb) | Host | Optional. Train the six-bit model for comparison. |
| [7a · Bitstream generation](7_deployment/7a_bitstream.ipynb) | Host | Compile a fixed-point reference, synthesize the accelerator and build the KR260 overlay. |
| [7b · Deployment](7_deployment/7b_deployment.ipynb) | KR260 | Open the copy included in `kr260.zip`, program the FPGA and classify 1,024 jets. |
| [7c · Validation](7_deployment/7c_validation.ipynb) | Host | Bring back each `jet_*_predictions.npz` and compare scores, decisions and ROC curves. |

The host runs the training and FPGA tools. The board runs its own JupyterLab with PYNQ. You can use a browser for both sessions. Keep each notebook in its chapter folder so the relative paths work.

## Set up the host

Start in a Linux x86-64 shell with Git, g++, Python 3.12 and the Python venv module. Use a short path without spaces. The first run downloads packages and the OpenML dataset.

```bash
git clone https://github.com/valmtv/hls4ml-tutorial-kv260.git
cd hls4ml-tutorial-kv260
bash setup-shockley.sh
```

The script creates a Python environment in `~/.venvs/hls4ml-shockley` and registers the **hls4ml (hls4ml-shockley)** kernel for the lessons above. If you already have JupyterLab running, refresh the page and select that kernel.

For a new JupyterLab session, run the following from the repository directory. The lab host provides AMD Vitis and Vivado 2026.1 on PATH. If you use another host, load your AMD tools environment first. Part 7a needs the K26 device and the KR260 SOM and carrier board files, version 1.1.

```bash
command -v v++ vitis-run vivado
unset HLS4ML_BUILD
~/.venvs/hls4ml-shockley/bin/jupyter lab --no-browser --ip=127.0.0.1 --port=8888 --ServerApp.port_retries=0
```

For remote access, open another terminal on your laptop. Replace `account@host` with your lab SSH alias or login.

```bash
ssh -N -L 127.0.0.1:8873:127.0.0.1:8888 account@host
```

Open [JupyterLab on the host](http://127.0.0.1:8873/lab) and use the token printed in the host terminal. Leave both terminals open. In 7a, use the [Vivado GUI](7_deployment/VIVADO.md) or the automated Tcl route. For an automatic build from the notebook, set `flow = 'tcl'` in 7a or export `JET_FLOW=tcl` before starting JupyterLab. In GUI mode, run one cell at a time. Stop after the IP repository path appears, wire the design and generate the bitstream in Vivado, then close the project and run the export cell.

### Optional synthesis in Parts 1–6

Leave `HLS4ML_BUILD` unset for the KR260 walkthrough. Part 7a runs its own build. To explore the earlier synthesis cells, set `export HLS4ML_BUILD=1` before starting JupyterLab on Linux with `vitis-run` and `vivado` on PATH. These cells target the K26 device. Part 6a requires a separate `build_kv260 = True` choice to build its KV260 overlay. For Part 6b, if automatic detection fails, set `HLS_ROOT` to the AMD installation containing `include/hls_math.h` and `lnx64/lib/csim/libhlsmc++-GCC46.so`.

## Run the full host tutorial

In a terminal on the host, activate the environment and run the notebooks in lesson order. The terminal runner starts its own kernels. JupyterLab only needs to be running when you want to use the browser.

```bash
source ~/.venvs/hls4ml-shockley/bin/activate
bash run-tutorial.sh all
```

| Stage | Lessons | Where |
| --- | --- | --- |
| Train and convert the jet classifiers | 1a, 1b, 1c, 2a, 2b | Host |
| Explore reuse, profiling, CNNs and spiking networks | 3a, 3b, 4a, 4b | Host |
| Train trees and fit symbolic expressions | 6a, 6b | Host |
| Build the Keras and QKeras overlays | 7a twice | Host |
| Run each overlay | 7b from each ZIP | KR260 |
| Compare the returned predictions | 7c | Host |

The first four rows run automatically. Parts 1–6 use their default model selections with optional hardware builds disabled. Only 7a invokes Vitis and Vivado. The separate [6c exercise](6_more_models/6c_validate_bdt.ipynb) needs a KV260 and the Conifer overlay from 6a. Keep it separate from the KR260 lab. Archived notebooks use older environments.

Part 4a downloads SVHN and 6b installs Julia on first use. These lessons can take time. If a lesson fails, fix the error and resume from its ID, for example `bash run-tutorial.sh all 4a`. If training is complete, use `bash run-tutorial.sh both` to start at 7a.

## Compare two designs

Run 7a once per model with a fresh kernel. Choose `keras` and then `qkeras` in the first cell, keeping the data split, 100 MHz clock and reuse factor of 16 fixed. Use a separate folder on the board for each ZIP. Part 7c reads all returned predictions and compares accuracy, throughput and resource use.

For a shorter route focused on deployment, `build` runs 1a, 1c, 2a and 7a twice. The two Vivado builds run sequentially. Open the executed copies under `executed/hls4ml-shockley/`. Use `bash run-tutorial.sh both` to rebuild from the two existing checkpoints, or replace `both` with `keras` or `qkeras` for one model.

```bash
source ~/.venvs/hls4ml-shockley/bin/activate
bash run-tutorial.sh build
# After completing 7b on the board and uploading the results to 7_deployment/
bash run-tutorial.sh validate
```

## Set up the board session

Use the KR260 running [Kria-PYNQ](https://github.com/Xilinx/Kria-PYNQ) assigned to you. If only the host can reach the board, open a second tunnel on your laptop. Replace `BOARD_IP` with the board address and adjust port 9090 if your lab uses another port.

```bash
ssh -N -L 127.0.0.1:19090:BOARD_IP:9090 account@host
```

Open [JupyterLab on the board](http://127.0.0.1:19090/lab) and sign in with the lab credentials. The ZIP from Part 7a contains the board notebook, driver, input batch and matching hardware files. Before programming the FPGA, confirm the board is free.

1. **Host → laptop.** In host JupyterLab, find the `kr260.zip` printed by [7a](7_deployment/7a_bitstream.ipynb) or the terminal runner. Right-click it and choose **Download**. Transfer one model at a time so both archives keep the same name.
2. **Laptop → KR260.** In board JupyterLab, create a new folder for this model, open it and upload `kr260.zip`. In a temporary Python notebook in that folder, run the cell below.

   ```python
   from zipfile import ZipFile
   with ZipFile("kr260.zip") as package:
       package.extractall()
   ```

3. **KR260.** Refresh the file browser. Open the extracted `7b_deployment.ipynb` with the PYNQ kernel and choose **Run → Run All Cells**. Keep the hardware files, driver and inputs together. Download the printed `jet_*_predictions.npz` and shut down the kernel. Repeat in another empty folder for the second model.
4. **Laptop → host.** Upload each prediction file unchanged to `7_deployment/` beside [7c](7_deployment/7c_validation.ipynb). Keep the original host build directories. Run 7c or `bash run-tutorial.sh validate`. Check the FPGA scores against the fixed-point reference for each model, then compare classification accuracy and throughput.

## Explore the other lessons

Part 1b trains a PyTorch model. Parts 2–4 explore quantization, reuse, profiling and other architectures. Part 6 covers decision trees and symbolic regression. The Conifer deployment in Part 6 targets a separate KV260 design. The Linux setup includes the host packages for these chapters. PySR downloads Julia on first use. NeuroBench metrics in 4b and Graphviz (`dot`) diagrams are optional and skipped when unavailable. PYNQ comes from the board image. The Conda environment is also available.

```bash
conda env create -f environment.yml
conda activate hls4ml-tutorial
jupyter lab
```
