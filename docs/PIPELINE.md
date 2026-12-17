# Running a split model

A stage owns a contiguous range of decoder layers. The owner keeps the token embedding and output head. Each worker returns the updated hidden state for one position and retains its own attention keys and values. A stage can own the complete range. The test model is small enough to compare the complete output from four independent processes with a single process on a laptop.

The examples below use the synthetic four-layer model. See [Split a story](STORIES.md) for the five-layer trained decoder, the 64-element activation contract and its multi-worker replay.

## Run the comparison

With the [offline model inputs](../README.md#reproduce-the-checks) ready, run `scripts/gate_all.sh` on Apple Silicon or Arm Linux, or `scripts/gate_all.sh x86linux` on Arm Linux with QEMU. The local IPC part of the gate is [tests/pipeline.sh](../tests/pipeline.sh). This is also a compact example of how to connect the worker processes. The executables, checksums and assembled programs go under `build/<target>/`. The gate runs the installed compiler and refuses a different hash. It uses GNU timeout and the strict Omega inspector. Install SPIRV-Tools to run the external validator.

After building, select the corresponding executable, for example on a Mac.

```sh
oi=build/a64macos/open-intelligence
"$oi" model
"$oi" tile local info
mkdir -m 700 layer-two
"$oi" send-layer builtin 2 | "$oi" receive-layer layer-two 2
"$oi" slice layer-two 2 3
```

Only one file crosses the stream. The receiver verifies the expected index, exact length, full SHA-256, header, data layout and finite scales before exclusive creation. A different layer, one changed weight, a truncated header or even one extra byte fails. The loader checks the file again when the stage starts. For offline creation use `layer DIRECTORY INDEX`. The word `builtin` selects independent generation of just the requested layers. Use a new, private directory each time.

The four-worker protocol uses private FIFO pairs named `0.request` and `0.response` through `3.request` and `3.response`. Start each worker with `stage DIRECTORY FIRST LIMIT`, its request pipe on standard input and response pipe on standard output. Limit is exclusive. Run `pipeline FIFO_DIRECTORY 12 3 --audit` on the coordinator for 12 positions starting with token 3. Diagnostics use standard error. Standard output is raw little-endian binary32, 32 scores at each position. Do not use a terminal as the tensor stream.

With an audit, the coordinator keeps a reference cache and recomputes the expected reply from the actual incoming activation. A successful check forwards the worker's result. The first discrepancy terminates the stream. This costs an extra complete model evaluation and a copy of the test weights. Without an audit, only the worker needs its assigned layer. Close and discard a stream on an error. See [the frame contract](PROTOCOL-OMPL01-OMPP01.md#ompp01).

## What the compiler controls

The model has four pre-normalized decoder layers, two attention heads, 16 hidden elements, a 64-position causal cache and a synthetic vocabulary of 32 symbols. It uses rotary embeddings, attention and a gated feed-forward block. The input, output and norm calculations are ordered Omega code. Each Q, K, V, attention output, gate, up and down projection uses the compiler's operation 7, `mxfp4_moe_gemm`. Each row blends two 16-element MXFP4 dot products. The per-expert scale and order of operations are fixed.

The canonical 2,984-byte SafeTensors subset is deliberately narrow. It consists of the eight-byte header count, a padded 256-byte JSON header, U8 blocks of shape `[7,16,2,12]` and F8_E4M3 norm weights of shape `[2,16]`. A 12-byte block contains eight packed weight bytes, one shared exponent and three zero bytes. No general parser or offsets supplied by a remote peer control allocation. A different model requires its own manifest and execution contract.

`scripts/compiler.sh` assembles the pinned Omega source in [compiler/vendor](../compiler/vendor). The build uses the upstream chip descriptions, resource planner, independent EGP3 checker and emitters. The gate regenerates the catalog with [pack.om](../compiler/pack.om), compares every byte, tests the compiler and compares each profile's 96-byte OM3C01 with the CLI's certificate. It validates two emitted SPIR-V modules where the external validator is installed. The catalog is part of the executable. There is no user-supplied shader, driver path or executable in a frame.

| Requested profile | Execution |
|---|---|
| `local` | Generated NEON on Apple Silicon and Arm Linux. Scalar Omega on x86 Linux. |
| `--reference` | Ordered CPU implementation of the same operation. |
| `--simulate amd-rdna4` or `--simulate intel-xe2-spv` | CPU interpreter for the emitted SPIR-V module. |
| `--simulate intel-xe2` | CPU evaluator for the locked SIMD16 Xe2 instruction stream. Raw Xe device submission is disabled. |
| `--simulate sm121` | CPU interpreter for the emitted Blackwell program. |
| `--device intel-xe2-spv` or `--device amd-rdna4` | Optional Linux OpenCL build. Requires a matching supported device and driver. |
| `--device sm121` | Optional Arm Linux GB10 build. Requires the matching NVIDIA kernel driver, firmware, device access and an authorized hardware window. |

Use `--profiles A B C D` on the coordinator to pin the expected profile of each worker. Profile names include `local`, `reference`, `apple-m`, `grace-x925`, `arm-linux-a64` and the four GPU targets. The shorthand `--simulate A B C D` only permits GPU targets. A worker selects simulation or hardware locally. The hash describes the same compiled operation in either case. Treat a hardware label as unverified without a separate physical receipt.

Set `OI_ARM_PROFILE=grace-x925` for the Spark CPU build. The default Arm Linux profile is generic. The seeded [frame emitter](../compiler/frame.om) adapts the compiler's NEON tile to a fixed 640-byte call frame. The linker checks the full original slot and the catalogued generated code before binding it. The result is one executable. The external tile compiler and its files are unnecessary during inference.

## Optional Linux GPU packages

Physical execution status at M2 is NOT_RUN for Intel Arc and AMD RDNA4. The Spark GB10 run is BLOCKED_HARDWARE because the host uses VFIO and the required NVIDIA device nodes are absent. No hardware throughput claim follows from a simulator run.

On Arm Linux, build the desired flavor from the same source and pinned compiler.

```sh
OI_DRIVER=opencl scripts/build.sh x86linux
OI_DRIVER=opencl scripts/build.sh a64linux
OI_DRIVER=gb10 OI_ARM_PROFILE=grace-x925 scripts/build.sh a64linux
```

These packages go under `build/<target>-opencl` or `build/a64linux-gb10`. The default static binary returns 69 for a device request. The OpenCL executable depends on the system's ELF loader and `libOpenCL.so.1`. It verifies the selected platform and device, vendor, device name, address width, FP capabilities, endianness and SPIR-V support. Platform and device indices default to zero. Override both as decimal arguments after the profile. Unsupported names and unavailable capabilities fail closed. An advertised capability does not establish that a driver can build this program. Driver compilation and each transfer must succeed.

The GB10 adapter accepts only the pinned NVRM ABI and its fixed board selection. It uses the existing context, channel, mapping and completion code with a bounded wait and an extra guard region. It does not use VFIO or change kernel bindings. Keep the shared machine's hardware policy and queue in force. The hardware paths check each returned word against the ordered CPU operation before using that projection. A mismatch aborts the stage. Unavailable hardware remains unqualified. The driver gate uses an isolated filesystem without devices to exercise refusals, and the test-only call slot exercises the OpenCL interface with simulated results.

## Proof scope

Set `EV` to the directory containing `evidentia_store` and `evidentia_kernel_v2` built from the Evidentia revision in [omc.lock](../omc.lock). Run `scripts/replay.sh pool` and `scripts/replay.sh stage`. Each command independently encodes the source, compares the bytes with the checked-in graph, verifies its pinned root with no axioms and compares the full goal list. A false theorem and corrupted bytes must be refused. These are standalone developments with no imported axioms.

* The pool graph models two accepted successor steps, signature space, prior authority, retained revocation and two necessary disclosure conditions. `pmAdvance` checks the terminal epoch, `pmAuthority` reads the old delegates, `pmRetained` preserves bans and `allowPublic` enforces the Boolean guard. The proof assumes successful signature and admission checks.
* The stage graph proves associativity of the four deterministic transformations used in `tinyRun` and `ppSplit`, substitutivity of an equal state under a deterministic readout, and exclusion of a changed lane and a distinct old counter. The proof assumes identical transforms, no counter wrap and bitwise equality at the observation boundary. `ppCheck`, `tinyEqual` and the process tests exercise these assumptions.
* The historical Arm Linux kernel can replay the archived M1 bytes with `HISTORICAL_EV=/path/to/evidentia_kernel scripts/check_proof.sh build/m1-history`. Choose a fresh output path. No historical source is regenerated.

The graphs do not verify machine-code correspondence, floating-point equivalence on arbitrary inputs, driver behavior, signatures or a device's honesty. Those obligations need independent evidence. The tiny model's output comparison covers the tested inputs and implementations.

## Source and lineage

The compiler snapshot is `omega-mv` at `7d0d3eed1df8da613b0bf018739bdf6225fb7b85`. The earlier Op 7 parent is retained in the lock. The Hopper compiler gate also runs. Its fixed shapes do not match this model. The SPIR-V and SM121 interpreters adapt the earlier `gpu/spirv/llm_run.om` and `seed/sm121/sim_sm121.om` to bound, embedded inputs. Ordered math comes from `src/algebra/phase_twin.om` and `om/gpu/q36/decode/decode_run.om`. The OpenCL adapter derives from `gpu/spirv/opencl.om` with per-call workspaces. The specialized linker checks the entire import stub after declaration-first assembly. The GB10 adapter derives from `gpu/tile/run_gb10.om` and `gpu/nvidia/native` with a one-warp launch, checked transfers, bounded loops and the vector example omitted. The unchanged compiler imports are listed in [vendor.sha256](../compiler/vendor.sha256).

Retain the signed parent and its tests. Verify the parent checksum list, rebuild from a separate archive, run the prior tests against the successor and the successor's compatible tests on the parent, then exercise the new capability and its failure controls. The pinned Omega Immortal contract checker provides independent file digests. This application lineage does not claim a sealed OMGN01 promotion of a frozen model.
