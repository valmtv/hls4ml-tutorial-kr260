# KV260 migration and validation record

This fork starts at upstream tutorial `7a87d76`. The eleven active upstream lessons remain Jupyter notebooks. Parts 5a, 5b and 6c add a neural-network deployment and two board checks. The archived PYNQ-Z2 notebooks and the separate original tutorial checkout are outside the active course. The 2023 standalone pruning exercise is absent from the upstream baseline.

## Run evidence

On an Intel Mac, the host runs used fresh Python 3.11 Jupyter kernels, Apple Clang as `g++`, TensorFlow 2.16.2, Keras 3.12.0 and PyTorch 2.2.2. The hls4ml and QKeras source revisions match the lab installation. The lab uses newer TensorFlow and PyTorch. The conda-forge section of `environment.yml` resolved for Linux x86-64 in a micromamba dry run with both Linux 5.15 and glibc 2.35, and Linux 6.8 and glibc 2.39 (Ubuntu 24.04). That check excludes the pip install and notebook execution on Linux.

| Lesson | Local CPU result |
|---|---|
| 1a, 1b | Trained both models and saved the shared 830,000-event split. Held-out accuracy was 76.39% for Keras and 76.38% for PyTorch. |
| 1c | Compiled C++ accuracy was 76.38% for Keras and 76.31% for PyTorch. |
| 2a | QKeras reached 75.12% and compiled C++ reached 75.13%. |
| 2b | Brevitas → QONNX → hls4ml completed. Brevitas and compiled C++ both reached 76.20%. |
| 3a, 3b | Reuse, profiling and tracing completed for both frameworks. Compiled accuracy with reduced first-layer weight precision was 76.20% for Keras and 76.12% for PyTorch. |
| 4a | The full SVHN test set reached 88.16% in QKeras. On the same 3,000-image subset, QKeras reached 86.93% and compiled C++ reached 86.87%. |
| 4b | Test accuracy was 97.67% for PyTorch and 95.00% for compiled sequence inference. NeuroBench is optional. |
| 5a | Generated the KV260 Tcl, link script, AXI master driver and test batch. The 10 ns, reuse-16 C++ model agreed with Keras on 1,018 of 1,024 decisions. The maximum absolute score difference was 0.07482. |
| 6a | XGBoost scored 75.90% and Conifer C++ scored 75.88%. Generated the KV260 project, then exported the 256-event reference separately using the compiled bridge. A reduced run exercised all host cells after adding the reference export. |
| 6b | Installed Julia, trained all five symbolic expressions and achieved 70.54% test accuracy. AMD math simulation and synthesis remain untested. |
| 5b, 6c | Offline tests exercise packaging and scoring with simulated peripherals. Real board results are pending. |

All twelve host notebooks completed in CPU mode across individual runs. Local runs skipped the optional Graphviz diagrams because `dot` was unavailable. On Intel macOS, `uv pip check` flags the XGBoost 1.7.5 wheel's internal CPython 3.8 tag. Its native x86-64 library loaded and completed training and conversion under Python 3.11.

The Part 5a comparison includes quantization effects. Part 5b uses the exact compiled reference saved in 5a. The board test requires all 1,024 class decisions to agree with that reference and checks every score to within 1e-6.

## Lab acceptance checklist

- [ ] Create the Linux environment and run the host notebooks in Jupyter in CPU mode. Record any results that differ from the local runs.
- [ ] Prepare the deployment for the lab's **KR260**. Check for a compatible KR260 Vitis platform for Part 5 and use Conifer's KR260 configuration for Part 6. The current build instructions describe the KV260 implementation.
- [ ] Run 5a with synthesis enabled once the KR260 platform is ready. Record requested and linked clock, routed worst slack, LUT, FF, DSP and BRAM usage. Keep the reports with the ZIP.
- [ ] Extract the ZIP on the board and run 5b in the lab's PYNQ 3.0.1 kernel. Keep the output scores, accuracy, class agreement, maximum error and measured accelerator throughput.
- [ ] Run the other synthesis exercises on the build host. Check the Part 1c and Part 3a reports use matching framework and clock. Verify availability of AMD simulation libraries for 6b. Check Conifer's separate place-and-route results and run 6c from its own archive.

The [VitisUnified documentation](https://fastmachinelearning.org/hls4ml/backend/vitis_unified.html) and the [pinned backend](https://github.com/fastmachinelearning/hls4ml/blob/f6353bbfecd70ff0c884b95ccb70085fc5403261/hls4ml/backends/vitis_unified/vitis_unified_backend.py) describe the supported hardware flow. CPU results do not establish device fit, timing closure or board compatibility.
