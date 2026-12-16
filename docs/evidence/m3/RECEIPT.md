# M3. Enrolled machines and verified recovery

On 2026-12-16 Codex exercised clean Git archives of `b9509c2c4965c83693fd80ba81731ae7efedae5a`. Both hosts verified the archive's `SHA256SUMS.txt`, SHA-256 `667b21a1a1cec4c3a5864e5fb8729c1109520253804649cc271630c7dc4ca718`. See [source pins](../../../omc.lock) and the [transport guide](../../TRANSPORT.md).

## Reproduce

Run `scripts/gate_all.sh TARGET 1`, then `2`, `3-units`, `3-transport` and `3-private` in the same archive. For x86 Linux also run `3-stock`. Argument `3` runs all the transport groups. Use `EV` for the pinned native Evidentia build, `HISTORICAL_EV` for the archived Arm Linux kernel, and `BAZINGA` for a checkout of the pinned project with the native binary. Arm Linux used `OI_ARM_PROFILE=grace-x925`. These are CPU checks. The separate package tests hide physical devices.

| Target | Machine | Bytes | Executable SHA-256 |
|---|---|---:|---|
| `a64macos` | Apple Silicon | 560048 | `0d28c79cf88f240d4ca6b8995128a620bd7ad55f795366f9fbe6fd42e3d588bd` |
| `a64linux` | Spark Grace | 511524 | `bb315d149d3ee68182e079a3dd55261243d69b088c46bd61f6c3dfd38aafa92a` |
| `x86linux` | QEMU on Spark | 1471447 | `98bb5f856dc43a3e976463418b6ddbc373193c6d3e61f488bf6e10d5010b3570` |

Assembled source SHA-256 in that order was `3e77fa21deb7038d6e40c914de06de7ea646f850416c11c2b50cdd0ca5ac1c5e`, `8f60cf9800663e5caf04a60230b16fcb9285bf505592b80ad09874c255991417` and `408334eb8bb66f4416c63e31b750149f0f1cc96bfe3797dc68bb259744ff8a64`. Mac compiler SHA-256 was `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. Linux used `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` and the x86 emitter built from it, `22fed9c3ea82f11e844ec82ac5988ec7c16b7c0d8968a29128c72800d54805b0`. The Mac signature verified. The full strict inspector scan was supplemented with ordered groups because the pinned tool reports at most 256 functions per pass. On the Mac the three groups covered 231, 213 and 165 functions, matching all 609 declarations.

All three targets passed the M1, M2 and M3 groups. The x86 build with the stock emitter was 2,612,189 bytes. Its help, model, Tile metadata and both logit streams matched the compact build. The loopback tests measured promotion at 491 ms on Mac, 481 ms on Grace and 491 ms in QEMU. The longer private-route deadlines cover the per-hop work under emulation. They do not change the regular failover limit.

## Two physical machines

All runs used the built-in synthetic model, 12 positions starting with token 3. Compare every byte with `logits builtin 12 3 --reference`. The Mac requested work. Spark ran layer 2 using the Grace Tile program on the split runs. The Mac also did the independent layer replay. Each run produced 384 FP32 logits, 1,536 bytes. Every comparison matched exactly, SHA-256 `bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631`.

| Run | First logits, ns | Completion, ns | Observation |
|---|---:|---:|---|
| Directed discovery and `mesh` | 51189459 | 76835125 | Worker discovered in 15 ms |
| `tunnel` | 44219875 | 77955416 | Encrypted direct |
| `wan` with forced relay | 280113750 | 324939583 | Broker captured 7,306 bytes |
| `wan` with introduction | 356050625 | 400384083 | Direct, zero forwarded bytes |
| `onion` | 133659792 | 464183625 | Two relays, 16 forward and 15 return cells each |
| `auto` | 57557958 | 58304000 | Local, remote worker completed zero positions |
| `mesh-paced` with stage loss | 169141083 | 1594933000 | Promoted after 483 ms |

Each timing is one monotonic interval in the coordinator, with session setup and without command startup or shutdown. The private timer starts after local card validation. These are observations under shared load. They do not establish throughput or a latency distribution. The cost screen measured 14,313 ns per local layer, 21,802 ns per replay and 2,498,042 ns for the encrypted opening round trip. A separate directed probe from an unpinned port timed out as expected. The pinned port returned a reply in 16 ms. A host management connection timed out during one direct-test setup. A fresh worker and a verified LAN management connection completed the reported run.

The clean standby test checked the worker process identity, parent and working directory before sending SIGKILL after position 4 and before position 5. The child exited 137. The warm spare was a separate Mac process. It finished the 12 positions within the 1,500 ms promotion requirement for the transition. The paced run includes deliberate waits. There were two physical machines. The private route used one relay process on each of those machines.

The relay checker found all 24 unique encrypted stage records and no clear OMPP magic, generated token sequence, boundary vector or logit block. The detector rejected an inserted clear activation with status 61. Capture SHA-256 was `54fe6cfb922d71bccc5091c77dd9f72c0823fb3ce5a34bb02147cb40bf7e33c4`. The capture, device identities, keys and private addresses remain outside the repository.

## Independent checks

A separate fresh Bazinga test store carried the 104-byte checkpoint from the Mac to Spark. The two stores agreed on the segment and blob hashes. A second pull returned up to date. Spark independently verified the checkpoint against its local OMPL01 chain. This used synthetic roots and the upstream `sample.omrc` admission fixture. It establishes storage and verification behavior only. It grants no compute or spending rights.

The transport proof graph had 22 declarations, seven goals, zero declared axioms and root `39bc1ba7a78cf24a3a2e5ea64ae1931c58c728e0087b0671a373f6ae14d47a64`. Independent native replay rejected an extra advancement with status 76 and damaged bytes with status 74. The executable checks cover signed head changes during generation, policy and role denial, replay, directional keys, hybrid fragments and changed data. The ML-KEM driver ran five selected NIST examples and rejected the altered input. During development the same Mac implementation also matched all 105 calls in the upstream ACVP corpus.

Physical Apple Silicon and Spark Grace CPU execution passed. Physical GB10 is BLOCKED_HARDWARE under VFIO. Physical Intel Arc and AMD are NOT_RUN. Internet NAT traversal, a public relay deployment, a Pi and independent relay operators are NOT_RUN. No open-weight quality, accelerator speed or anonymity conclusion follows from the synthetic fixture.
