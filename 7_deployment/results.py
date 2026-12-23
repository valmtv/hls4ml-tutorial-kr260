"""Read one board run together with its host predictions and routed utilization."""

from pathlib import Path

import numpy as np


def utilization(path):
    names = {"CLB LUTs": "LUTs", "CLB Registers": "FFs", "Block RAM Tile": "BRAM tiles", "DSPs": "DSPs"}
    counts = {}
    for line in path.read_text().splitlines():
        fields = line.split("|")
        if len(fields) >= 4:
            name = fields[1].strip().rstrip("*").strip()
            if name in names:
                counts[names[name]] = float(fields[2].strip().replace(",", ""))
    missing = set(names.values()) - counts.keys()
    if missing:
        print(f"Check {path} for {sorted(missing)}")
    return counts


def read_run(path):
    with np.load(path) as predictions:
        run = predictions["run"].item()
        board = predictions["scores"]
        rates = predictions["rates"]
    if not run.startswith("jet_") or Path(run).name != run or path.name != f"{run}_predictions.npz":
        raise ValueError(f"Check the run identifier and file name in {path}")
    project = Path("../hls4ml_prjs/kr260") / run
    with np.load(project / "reference.npz") as batch:
        result = dict(batch)
    labels = result["labels"]
    if board.shape != (len(labels), len(result["classes"])) or not np.isfinite(board).all():
        raise ValueError(f"Invalid scores in {path}")
    if board.shape != result["reference"].shape or board.shape != result["keras_scores"].shape:
        raise ValueError(f"Check the reference batch for {run}")
    model = {"keras": "Keras", "qkeras": "QKeras"}[result["model_type"].item()]
    result["model"] = model
    result["board"] = board
    result["summary"] = {
        "Run": run,
        "Model": model,
        "CPU accuracy": np.mean(result["keras_scores"].argmax(axis=1) == labels),
        "FPGA accuracy": np.mean(board.argmax(axis=1) == labels),
        "Jets/s (1024)": rates[0],
        "Jets/s (16384)": rates[1],
        **utilization(project / "vivado/utilization.rpt"),
    }
    return result
