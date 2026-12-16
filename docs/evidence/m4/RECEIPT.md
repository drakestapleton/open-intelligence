# M4. Credit, quarantine and interruption

Codex ran clean Git archives of `5fd606fb66c930ca5b8f7314b2db76bedc4085e3` on 2026-12-16. The source list `SHA256SUMS.txt` verified on both hosts and had SHA-256 `3036ff0d5ae0ca79938ff873414103508df39d6dbea283a5a3f7d04a4de495c1`. The [contributor guide](../../CONTRIBUTING-COMPUTE.md) describes how to repeat the jobs and what the counters mean.

## Build and replay

Use the [pinned compilers](../../../omc.lock) and the M3 environment. Run `scripts/gate_all.sh TARGET 1`, then `2`, `3-units`, `3-transport`, `3-private`, `4-host`, `4-units`, `4-earn`, `4-fraud`, `4-yield`, `4-race` and `4-chips`. Mac grouped 3 and 4. Grace grouped 4 and used `OI_ARM_PROFILE=grace-x925`. The x86 run also exercised `3-stock`. Every group exited 0.

| Target | Machine | Bytes | Executable SHA-256 |
|---|---|---:|---|
| `a64macos` | Apple Silicon | 642160 | `851219cfa4eeae1f928b5ee34bd0ef977588947d4b6b9c4462f2c4a4b119d857` |
| `a64linux` | Spark Grace | 587456 | `b953eb836d02bebfaab122a4c46d653b02b866329a97fe13f6dbab79562b4315` |
| `x86linux` | QEMU on Spark | 1690920 | `b7acfff9d4ee4741c3a97353c962c1e8c4813d53a3f6ea3a26bd7f05831e803a` |

In the same order the assembled sources were `d6cabe92a3376f9576343786829d67ec3662bee4a6ba2fcf6b8c080437ba06a6`, `d887799d8fea031c07571abf66f543476ad79067086f9df78845be51fe13e9ee` and `b43adbef28d84df0f7d7758bd14fd557266b9a5e76464b904886b7489511b514`. The Mac compiler was `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. The Linux pin was `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`. The compact x86 emitter was `22fed9c3ea82f11e844ec82ac5988ec7c16b7c0d8968a29128c72800d54805b0`. The Arm Linux MCP build agreed with the cross build. The strict inspector checks include ordered groups to cover the full application.

The ledger OMEV02 graph replayed with 29 declarations, zero axioms and root `595c1fbd85c1d02e47ad552016de3e5990797e04a34f175a283fe37f828317f8`. The false proposition returned 76. Corrupt bytes returned 74. This checks the abstract payment predicates and arithmetic. The parser, cryptography, operating system and the execution of those predicates require separate tests.

## Two machines and one owner

An Apple Silicon owner enrolled a Spark Grace worker on the LAN and sponsored three jobs. Each completed a separate independent replay. The worker signed a 244-byte ticket for one job on a different enrolled device on the Mac. The owner's replay of that ticket returned 74 and wrote no scores. The worker finished with two units, three verified jobs, three audits and zero strikes. The other device held one unit. All four jobs settled and none remained pending.

The worker verified its own slot 2 earning, mode 0, Tile profile 1, audited. The unmodified Droid Net verifier at `70a39f0ddbf4f9e199e265d6007c58386ca23cbf`, binary SHA-256 `d39ba5fcbbe332329970c79efbf1fe2fa0bf611f23adbc72fbf08de27b2e0931`, read the eight-record history and reported `verified=4 rejected=0`. Altering the final signature nibble in each payout while preserving hex syntax gave `verified=0 rejected=4` and exit 1. Local verification of a changed payout returned 61. The test suite also rejected altered and repeated claims, stale membership, torn and reordered records, simultaneous spends and three modified activations with valid frame hashes. The last control earned zero and quarantined the worker. An abandoned reservation could be refunded once.

The one-use local starter on Spark, paid output, interrupted generation and monolithic reference for token 3 all matched `bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631`, 12 positions and 384 logits. A repeat of the starter returned 74. The starter is local to a profile. The private sponsor and this fixture confer no public inference rights. Public service remains disabled under the Open Humanity admission rules.

A private Bazinga store admitted the 104-byte signed ledger witness with the upstream test receipt. Over UDP the Spark replica pulled three records, verified one promotion, one active grant and zero refusals, then reported up to date. The returned blob matched `82faa59034abe38c97421209a4ed5e50d4c4cb14c7bd4e58842fae04c3d14c95` and the owner verified it against its journal. The store replicated a witness only. The test receipt carries no production entitlement.

## Yield and hardware scope

On the two physical hosts a real `pause` on Spark produced reason 6 at the position 4 boundary. The worker reported a local yield in 55,474 ns and the Mac reported standby promotion in 1 ms. These are separate local intervals. The following table reports injected event to standby takeover on loopback, measured with one monotonic clock in each test. The sensor fixtures are excluded from the consumer executable.

| Target | Mouse ns | Battery ns | Load ns | Thermal ns |
|---|---:|---:|---:|---:|
| Apple Silicon | 694917 | 570542 | 562750 | 512416 |
| Grace | 609804 | 896402 | 913266 | 913730 |
| QEMU x86 | 13856018 | 17828405 | 15629351 | 14549505 |

All injected events met the 100 ms test limit with one settlement and exact output. Actual HID, battery and thermal transitions were not timed. These measurements do not bound network delays or the duration of an in-flight device kernel. Earlier development trials included a pause during startup and a UDP timeout. The clean runs above waited for worker readiness.

Only CPU execution on Apple Silicon and Grace was physical. The built-in model uses synthetic weights. The Intel Xe2, Xe2 SPIR-V, AMD RDNA4 and SM121 worker tests ran in simulation. Cross-vendor physical sampling, Arc, AMD and Pi were NOT_RUN. Spark GPU access was BLOCKED_HARDWARE during VFIO work. No device qualification follows from the CPU or packet checks.
