"""Program the KR260 and compare its predictions with the host's fixed-point reference."""

import time
from pathlib import Path

import numpy as np
from pynq import Overlay, allocate

KERNEL = "myproject_axi_master_1"
INPUT_POINTER = "gmem_in0_ptr_input_layer"
OUTPUT_POINTER = "gmem_out0_ptr_layer9_out"
AP_CTRL = 0x00
AP_START = 0x01
AP_DONE = 0x02

# Preserve the allocations if the kernel stops responding while accessing DDR.
_active_buffers = []


def _pointer_offsets(registers, name):
    return tuple(registers[f"{name}_{word}"]["address_offset"] for word in (1, 2))


def _write_pointer(ip, offsets, buffer):
    low, high = offsets
    address = int(buffer.device_address)
    ip.write(low, address & 0xFFFFFFFF)
    ip.write(high, address >> 32)


def run(timeout_seconds=10):
    """Run in the board's Jupyter kernel after the lab has made the FPGA available."""
    if _active_buffers:
        raise RuntimeError("The previous run may still be using DDR. Ask the lab to reset the FPGA before retrying.")

    directory = Path(__file__).resolve().parent
    with np.load(directory / "test.npz") as batch:
        inputs = batch["x"].astype(np.float32)
        reference = batch["reference"]
        labels = batch["labels"]
    if inputs.ndim != 2 or inputs.shape[1] != 16 or len(inputs) == 0:
        raise ValueError(f"Expected a batch with 16 features per input, got {inputs.shape}")
    if reference.shape != (len(inputs), 5) or not np.isfinite(reference).all():
        raise ValueError("The host reference must have five finite scores per input")

    overlay = Overlay(str(directory / "system.bit"), download=False)
    registers = overlay.ip_dict[KERNEL]["registers"]
    input_offsets = _pointer_offsets(registers, INPUT_POINTER)
    output_offsets = _pointer_offsets(registers, OUTPUT_POINTER)
    batch_offset = registers["batch_size"]["address_offset"]
    overlay.download()
    ip = getattr(overlay, KERNEL)

    can_release = True
    try:
        input_buffer = allocate(shape=inputs.shape, dtype=np.float32)
        _active_buffers.append(input_buffer)
        output_buffer = allocate(shape=reference.shape, dtype=np.float32)
        _active_buffers.append(output_buffer)
        np.copyto(input_buffer, inputs)
        input_buffer.flush()
        _write_pointer(ip, input_offsets, input_buffer)
        _write_pointer(ip, output_offsets, output_buffer)
        ip.write(batch_offset, len(inputs))
        ip.read(AP_CTRL)  # Clear any previous completion status before starting.
        started = time.monotonic()
        can_release = False
        ip.write(AP_CTRL, AP_START)
        while not ip.read(AP_CTRL) & AP_DONE:
            if time.monotonic() - started >= timeout_seconds:
                raise TimeoutError("The FPGA did not finish. Buffers remain allocated until lab recovery.")
            time.sleep(0.001)
        elapsed = time.monotonic() - started
        can_release = True
        output_buffer.invalidate()
        scores = np.array(output_buffer, copy=True)
    finally:
        if can_release:
            while _active_buffers:
                _active_buffers.pop().freebuffer()

    np.save(directory / "kr260_predictions.npy", scores)
    print(f"Board accuracy: {np.mean(scores.argmax(axis=1) == labels):.4f}")
    print(f"Maximum absolute score difference: {np.max(np.abs(scores - reference)):.8g}")
    print(f"Processed {len(inputs)} inputs in {elapsed:.4f} s (includes polling)")
    np.testing.assert_allclose(scores, reference, rtol=0, atol=1e-6)
    np.testing.assert_array_equal(scores.argmax(axis=1), reference.argmax(axis=1))
    print("KR260 validation passed")
