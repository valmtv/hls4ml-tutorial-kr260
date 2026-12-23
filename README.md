# hls4ml tutorial for the Kria KR260

How do we get from a trained neural network to a prediction on an FPGA? We'll train a classifier for particle jets, convert it to fixed-point arithmetic and run it on a Kria KR260. Then we'll compare all five scores for each jet with the predictions we made on the host.

This fork adapts the [hls4ml tutorial](https://github.com/fastmachinelearning/hls4ml-tutorial) for the KR260. The original Part 7 used a QKeras checkpoint from an older course and a PYNQ-Z2. Here we use the Keras model you train in Part 1a. The three original notebooks remain in `archived/`.

## Which notebook do I open?

| Lesson | Where | What you'll do |
| --- | --- | --- |
| [1a · Getting started with Keras](1_getting_started/1a_train_keras.ipynb) | Host | Download the data, train a network and save its weights and test set. |
| [1c · Convert to hls4ml](1_getting_started/1c_hls4ml_synth.ipynb) | Host | Select `MODEL_TYPE = 'keras'` and compare predictions after conversion. |
| [7a · Bitstream generation](7_deployment/7a_bitstream.ipynb) | Host | Compile a fixed-point reference, synthesize the accelerator and build the KR260 overlay. |
| [7b · Deployment](7_deployment/7b_deployment.ipynb) | KR260 | Open the copy included in `kr260.zip`, program the FPGA and classify 1,024 jets. |
| [7c · Validation](7_deployment/7c_validation.ipynb) | Host | Bring back `kr260_predictions.npz` and compare scores, decisions and ROC curves. |

The host runs the training and FPGA tools. The board runs its own JupyterLab with PYNQ. You can use a browser for both sessions. Keep each notebook in its chapter folder so the relative paths work.

## Set up the host

Start in a Linux x86-64 shell with Git, g++, Python 3.12 and the Python venv module. Use a short path without spaces. The first run downloads packages and the OpenML dataset.

```bash
git clone https://github.com/valmtv/hls4ml-tutorial-kv260.git
cd hls4ml-tutorial-kv260
bash setup-shockley.sh
```

The script creates a Python environment in `~/.venvs/hls4ml-shockley` and registers the **hls4ml Shockley** kernel for the lessons above. If you already have JupyterLab running, refresh the page and select that kernel.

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

Open [JupyterLab on the host](http://127.0.0.1:8873/lab) and use the token printed in the host terminal. Leave both terminals open. The Part 7a notebook runs Vitis and Vivado in batch mode. The older `HLS4ML_BUILD` flag controls other chapters and should stay unset for this route.

## Set up the board session

Use the KR260 running [Kria-PYNQ](https://github.com/Xilinx/Kria-PYNQ) assigned to you. If only the host can reach the board, open a second tunnel on your laptop. Replace `BOARD_IP` with the board address and adjust port 9090 if your lab uses another port.

```bash
ssh -N -L 127.0.0.1:19090:BOARD_IP:9090 account@host
```

Open [JupyterLab on the board](http://127.0.0.1:19090/lab) and sign in with the lab credentials. The ZIP from Part 7a contains the board notebook, driver, input batch and matching hardware files. Follow the extraction instructions at the end of 7a. Before programming the FPGA, confirm the board is free.

## Explore the other lessons

Part 1b trains a PyTorch model. Parts 2–4 explore quantization, reuse, profiling and other architectures. Part 6 covers decision trees and symbolic regression. The Conifer deployment in Part 6 targets a separate KV260 design. For these additional chapters use the full Conda environment.

```bash
conda env create -f environment.yml
conda activate hls4ml-tutorial
jupyter lab
```
