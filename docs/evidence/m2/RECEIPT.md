# M2. Four Tile workers and one reference

On 2026-12-16 Codex ran clean Git archives of `e4a437860500e52c6397cc89484826ef79b63fea`. Each archive verified against the checksum list at that commit, SHA-256 `663a2ad429870f956d3f2fcf711803701e42bb38f01360b8822a26f319b339ec`. No prompts or credentials from a user were used.

## Reproduction

Use the tools in [omc.lock](../../../omc.lock) and the [pipeline guide](../../PIPELINE.md). Run `EV=/path/to/native/tools scripts/gate_all.sh TARGET` from each archive. Also set `OI_ARM_PROFILE=grace-x925` and `HISTORICAL_EV=/path/to/historical/kernel` on Spark Arm. Wall limits were 116 seconds on Mac and 110 seconds on Linux for each complete invocation. All three exited zero. The default executables were as follows.

| Target | Execution | Bytes | Executable SHA-256 |
|---|---|---:|---|
| a64macos | Exit 0 on Apple Silicon, ad hoc signed | 330224 | `c6e39e50d5803f1cf246557d27723a5ba35b52dcdb8b8e3395c4f3fea3775d8f` |
| a64linux | Exit 0 on Spark Grace CPU, static ELF | 282372 | `1bb5ed074afff664bd3c43c10a4b2c5e63106f69f62663ef47cbe459134f3e9f` |
| x86linux | Exit 0 under qemu-x86_64, static ELF | 1267849 | `c416530796ebd5088c9c246b994e6acb9ecabc9547cc57e546137ca522c93899` |

The assembled sources in that order hashed to `3a109c9e2dad783d281e3ea9c55d7e77fcc5c795855ca1766af3c86c23952c47`, `bdf33527038e32482ae83cd1201ce2e5a5c076faaaf3a56551a18a7300112bde` and `a7aa7b0c5011c49e5faa4837b80b67cf7d36d5afe0788a0f94f0f8a48ff75556`.

Mac compiler SHA-256 was `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. Linux used `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`. The configured Omega MCP compile service used an older compiler, `34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3`. It accepted the assembled Arm application but produced different code. The pinned revision cross-built on Mac and the pinned Linux compiler on Spark independently emitted `f6c4a45e6592d2ac692a87c16b7ab3f0fbce618860ba3e5791ae51795d3ffa9e` for that source before NEON specialization. The test binaries above include the build's target-specific specialization. Strict scans returned CLEAN. Register pressure, eager bounds and XOR heuristics remain visible.

## Results

The built-in fixture ran one token step at a time. The reference and each process pipeline wrote all 32 FP32 logits per step. Each target passed four modes, direct, audited, mixed and profiles. Each mode used four workers and compared all 1,536 bytes to a monolithic run. Each match was exact across all 12 steps and all targets.

```text
tokens=12 logits=384 max_ulp=0 sha256=bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631
steps=12 replay=77 reordered=77 tiles=5376
layer=2 bytes=2984 sha256=915bc5d7801a411a82705d376b70687498dd7529e2fc152aa46a3a0e7a669947
```

The receiver read and retained only layer 2. Wrong layer, short and trailing inputs failed. A flipped shard was refused with 61 before any request. Separately, a worker changed one activation or its certificate and recomputed the outer digest. The independent audit refused both with 61 before stage 2. Earlier testing exposed a missing length check on a short import. The corrected build rejects the input, including the case that had faulted.

The Tile self-test passed 57 positive cases, 23 controls and eight tamper checks. The unified gate passed 61 positives. The Arm comparison matched the reference on 8,192 rows per Arm profile tested. CPU interpreters checked emitted SPIR-V, Xe2 and SM121 code. OpenCL test doubles exercised 25 faults. The optional OpenCL ELF needs the system ICD loader. The Arm hardware adapters correctly refused missing devices with 69.

Physical Apple Silicon and Grace CPU execution passed. Physical Intel Arc and AMD RDNA4 are NOT_RUN. Physical GB10 is BLOCKED_HARDWARE under VFIO with no NVIDIA device interface. No GPU timing, cross-vendor silicon parity or real-model quality follows from the fixture.

## Independent replay and continuity

The native OMEV02 kernels were `c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc` on Mac and `a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc` on Spark. Both accepted the re-encoded graphs with zero declared axioms, matched the pinned graph roots and goal manifests, rejected false proofs with 76 and rejected corrupt files with 74. The x86 job used host replay. The model assumptions and executable correspondence limits are recorded in [proof scope](../../PIPELINE.md#proof-scope).

| Graph | OMEV02 file SHA-256 | Slab root |
|---|---|---|
| Pool | `1633d33f573c1565e42f9fb65395c5a91806831bb702a24d11820dba27c01e92` | `37dc3e2be7ef5944c37d373be779ff167a202066326388f5babd518863eed668` |
| Stage | `e35df9cba4e34f3e037f578a9853f6ec2399aee545cb93ce4740de1c62dd524a` | `affe3bdf79ef5529fccde99820e62bde658c82c111fe141d0083b55f0c02e038` |

Arm also replayed the preserved M1 native certificates and refused the historical false control. The signed parent `df80c2c217d73ee6a0cece0d2d3be18fd223b658` retained checksum list `d5d2ac4eb49cf3b357640bc840e51eb274b6f62ff168af65f946f4543a44e706`. Its Mac executable rebuilt to [the original hash](../m1/RECEIPT.md). Parent and successor passed the lifecycle checks. Omega Immortal's contract checker rejected a stage proof as an OMGN01 model with 20. This application update carries no frozen-model promotion.
