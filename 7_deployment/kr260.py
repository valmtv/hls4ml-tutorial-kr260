"""Drive the AXI master jet tagger from the KR260 processor."""

import time

import numpy as np
from pynq import allocate

KERNEL = "myproject_axi_master_1"
INPUT_POINTER = "gmem_in0_ptr_"
OUTPUT_POINTER = "gmem_out0_ptr_"
AP_CTRL = 0x00
AP_START = 0x01
AP_DONE = 0x02

# Preserve the allocations if the kernel stops responding while accessing DDR.
_active_buffers = []


def _pointer_offsets(registers, prefix):
    # Keras may give the input and output layers different suffixes across runs.
    candidates = [key[:-2] for key in registers if key.startswith(prefix) and key.endswith("_1")]
    if len(candidates) != 1:
        raise ValueError(f"Expected one 64-bit pointer with prefix {prefix}, found {candidates}")
    name = candidates[0]
    return tuple(registers[f"{name}_{word}"]["address_offset"] for word in (1, 2))


def _write_pointer(ip, offsets, buffer):
    low, high = offsets
    address = int(buffer.device_address)
    ip.write(low, address & 0xFFFFFFFF)
    ip.write(high, address >> 32)


def predict(overlay, inputs, timeout_seconds=10):
    """Run a batch of jets and return the five scores per jet and elapsed seconds."""
    if _active_buffers:
        raise RuntimeError("The previous run may still be using DDR. Ask the lab to reset the FPGA before retrying.")
    if inputs.ndim != 2 or inputs.shape[1] != 16 or len(inputs) == 0:
        raise ValueError(f"Expected a batch with 16 features per input, got {inputs.shape}")

    registers = overlay.ip_dict[KERNEL]["registers"]
    input_offsets = _pointer_offsets(registers, INPUT_POINTER)
    output_offsets = _pointer_offsets(registers, OUTPUT_POINTER)
    batch_offset = registers["batch_size"]["address_offset"]
    ip = getattr(overlay, KERNEL)

    can_release = True
    try:
        input_buffer = allocate(shape=inputs.shape, dtype=np.float32)
        _active_buffers.append(input_buffer)
        output_buffer = allocate(shape=(len(inputs), 5), dtype=np.float32)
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
        # Poll continuously to avoid a millisecond of sleep on short batches.
        while not ip.read(AP_CTRL) & AP_DONE:
            if time.monotonic() - started >= timeout_seconds:
                raise TimeoutError("The FPGA did not finish. Buffers remain allocated until lab recovery.")
        elapsed = time.monotonic() - started
        can_release = True
        output_buffer.invalidate()
        scores = np.array(output_buffer, copy=True)
    finally:
        if can_release:
            while _active_buffers:
                _active_buffers.pop().freebuffer()

    return scores, elapsed
