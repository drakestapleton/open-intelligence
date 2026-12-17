# M6. A Llama split across two computers

On 2026-12-17 UTC, OpenAI Codex tested Open Intelligence at `a286f7e4f565662180d4a8d57d1eb6ce4d41b67c`. The Mac ran layers 0, 1, 3 and 4. The Spark ran layer 2. Both executed the Omega tile compiler's generated Arm kernels. The two computers returned exactly the reference scores for 44 new tokens.

The [machine-readable record](gates.d9298c89b4a640411c1f08ae10ee4a12169cd4772137369999c94778822ff64a.json) lists the exit code and log digest of each attempt. All 85 gate groups passed. The single interrupted attempt appears alongside its retry.

## Reproduction

Use a clean archive of that commit for the builds. The SHA-256 of its `SHA256SUMS.txt` is `84dbff184d236c358e96b9248b262a124648f91288fe92498763ad9f1d0909d8`. Both hosts checked all 276 listed files. The subsequent receipt commit adds documentation and refreshes the root list. To rebuild the distributed bytes, use the source commit above.

Follow the [build instructions](../../../README.md#reproduce-the-checks) and [M4 environment](../m4/RECEIPT.md#build-and-replay). Use the [pinned compilers](../../../omc.lock), [model inputs](../../../model.lock) and a separate output directory for each target. Set `EV` to the native kernel directory, `BAZINGA` to the pinned tools, and `OI_STORIES_SOURCE` to the two model files’ directory. Use `HISTORICAL_EV` on Arm Linux and an isolated `OI_X86_ICD_ROOT` on the x86 test path. Run `scripts/gate_all.sh TARGET STAGE` for each stage in order on `a64macos`, `a64linux` and `x86linux`. The [M5 stages](../m5/RECEIPT.md#reproduction) come first, including `3-stock` on x86. Then run `6-kit`, `6-units`, `6-model`, `6-context`, `6-tiles`, `6-split`, `6-mixed`, `6-routes`, `6-private`, `6-web` and `6-stream`. The Mac used `OI_STUDIO_QA_PORT=18181` for Studio QA. Spark used its Grace profile, CPU 2 and the shared lock. Each test stage had a limit under 120 seconds, excluding the lock wait.

| Build | Scope | Passed groups | Bytes | Executable SHA-256 |
|---|---|---:|---:|---|
| Apple Silicon | PHYSICAL_PASS | 28 | 921232 | `340810d35d08c224bde3e16baf12fd72cac753feabdb40f0917540305c84c47f` |
| Spark Grace | PHYSICAL_PASS | 28 | 884736 | `44fd9dabc1db61e1f25f4787dea97a0618ff3f0f06b792288a8c8ec0845d975f` |
| x86 Linux | QEMU on Spark | 29 | 1417497 | `a96a5d17d851e2a00b5eb601359622d9f697a08cf833f1d53837118e5477e3fc` |
| Generic Arm Linux | Kit, model and context on Grace | 3 additional | 884736 | `31eb469653f5b8d0a39e7395e75b785efe1a989faaf8623740b845da660847e6` |
| Optional x86 OpenCL | Loader checks only | — | 1567737 | `1c24742ddc687d57e5969e9d147c41d5b8f3a25380c8e45188a30f421ff9cb26` |
| Optional GB10 | BLOCKED_HARDWARE | — | 940516 | `6f3ba43e5a50a522246b7c053ec9a8ebba1bd39394bb85f813285286591086bf` |

The Mac build passed strict ad hoc signature verification. The standard Linux binaries are static. The x86 OpenCL executable also needs the ICD loader. Each assembled application passed the strict Omega inspector and the additional function scans in [the build](../../../scripts/build.sh).

The isolated compiler service used the Linux compiler at `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`. Its default source limit required a larger local test allowance for the full unit. Stripping comments and indentation under the normal limit gave the same portable binary as the 620,565-byte unit. Its SHA-256 was `30b8d27f99fa0e31dc57347bfca412781523af8994d330a0a0c4cbb055a821a0`. Applying the Omega NEON and network bindings reproduced both Arm Linux executables above.

## Two independent comparisons

1. **Text.** Build the [pinned upstream program](https://github.com/karpathy/llama2.c/blob/350e04fe35433e6d2941dce5a1f53308f87058eb/run.c) separately. The Mac command was `clang -std=c11 -O2 -ffp-contract=off upstream.c -lm -o upstream`. The executable's SHA-256 was `8970d90045eae3a0d58b4e0b63b583f61193dc994e08a6971e83a6185c67aff5`. Run `./upstream stories260K.bin -z tok512.bin -t 0.0 -s 93 -n 48 -i "$prompt"` with an empty input, `Once upon a time`, `The little dog` and `A girl had a red hat.` Both the direct FP32 and residual tile modes matched all four greedy outputs, including the opening and final newline. The upstream code serves only as a test oracle.
2. **Scores.** Follow [the replay procedure](../../STORIES.md#compare-every-returned-bit) with `Once upon a time`. Compare the whole file from `--scores` against the ordered scalar tile reference. It contains 44 groups of 512 binary32 scores. The 90,112 bytes have SHA-256 `4a717b3b7d7c3cecb327ff242cce017ba17f78669f91572b45fd834ffb0a0802`. The bit match applies to this arithmetic and these inputs. Matching text does not imply equal intermediate values in direct FP32 mode.

The [five-layer model](https://huggingface.co/karpathy/tinyllamas/tree/0bd21da7698eaf29a0d7de3992de8a46ef624add/stories260K) exercises all seven learned projections of each layer through tile operation 7. A 512-position test reached the last valid slot. The next request beyond the context bound failed before output. The tests refused malformed input, an invalid layer, a one-bit change and attempts to replace a file.

## What crossed the LAN

The requester directory lacked layer 2. The worker directory contained only `layer2.safetensors`, 182,792 bytes with digest `6eb901abe1f479c1eaa0baf3f545376321b5948f3075f54caad736835b6c4786`. The [range fetch](../../../scripts/fetch-model.sh) received nine partial responses for the layer. Omega built the file with its 1,032-byte header and checked the pinned result. The directory restriction describes the model loader's inputs. The worker still has the permissions of the user who starts it.

* The CLI found the worker in 18 ms and processed 48 positions including prefill. The Apple and Grace kernels executed 103,680 and 25,920 projection tiles respectively. The requester reported 158,668,125 ns to the first score vector and 513,621,208 ns to finish. These are single-run observations.
* A second run with all weights available to `--audit` replayed all 48 remote steps locally. Both score files matched the reference. Studio and the streaming API each made a fresh request with the local layer missing. Both reported `local/0-1 peer/2 local/3-4`. The API delivered 47 JSON events, 5 input tokens, 44 new tokens and one terminal marker. The opening, continuation and newline hashed to `c1a365a05bd7fe44afbcb2e5047405b113bfdc9b76214fe2afaedc7353604592`.
* Four Spark processes each loaded one layer and simulated AMD RDNA4, Xe2 SPIR-V, Xe2 and SM121 respectively. The Mac kept layer 4 and checked 48 remote steps. The 8-token result had 16,384 score bytes with digest `d4cd8aa40701fde6850a791d9f53cc13e416c0016a958e1fe5bb694d3fb63e50`. Three more runs paused the layer 2 process at position 5. A fifth process using the Grace CPU had matched all five prior positions and finished each run with that digest.
* The same short input traversed a Mac-hosted broker and a separate two-hop hybrid circuit. Each path reproduced the digest. The 11,914-byte broker capture held 24 protected stage records. The scanner found no clear test prompt, token IDs, activation vector, OMPP01 record or scores. Introducing a clear vector caused exit 61. This is a bounded observation. A participating worker sees its own activations.
* Each hop recorded 31 fixed cells. The coordinator refused a direct route under the private policy. Applying a new signed epoch to both hops closed each with exit 65. A request with the retired cards exited 65 without producing scores.

## Contributor cutoff

[Guard tests](../../../tests/guard.om) exercised every percentage from 0 through 100 for both roles and both device requirements. The battery check blocks sharing at 20% and below. At 21% the remaining checks still apply. The GPU load ceiling remains 80%. Studio showed the local percentage, manual precedence and the automatic pause after manual release. The fixture also checked unavailable readings and a battery-free desktop.

A separate Mac worker fixture and a production worker on Spark both processed layer 2 for the first four positions. Only the fixture received a synthetic battery reading of 21%. When it changed to 20%, the Mac contributor reported reason 2, yielded at position 4 and exited 76. The production requester, which lacked layer 2, promoted the Grace standby and recovered all 90,112 score bytes. Personal Studio requests matched the upstream story during the low reading, a manual pause and its release.

The built-in model tests measured the following local times from the injected 21% to 20% transition until the standby took over. Each job settled once and matched all 384 scores.

| Machine | Elapsed ns |
|---|---:|
| Apple Silicon | 465542 |
| Spark Grace | 967690 |
| x86 Linux under QEMU | 7957933 |

No test physically discharged a battery or established a time bound for hardware sensing, scheduling or the LAN.

## Review and limits

* The first Studio map could show a local layer when its file was absent. The map now reports **Unassigned**, refreshes after a repair and rejects stale placement. Activity also used to say **Sharing allowed** during an automatic pause. The current view distinguishes the battery cutoff and a manual hold.
* The earlier candidate `9a1e4f2` lost a reply after promoting a standby. A separate five-layer simulator run exceeded the built-in model's 480 ms deadline. Trained workers now have 1,200 ms per layer, up to 6,000 ms, with a minimum 4,500 ms for two hops. The built-in probe kept its deadline. The full-span control checked 8,100 tile calls for three positions. Arm tested this interval with the SM121 simulator and QEMU with the Xe2 simulator. QEMU also used four emulated CPU workers for the split and exercised the four GPU programs separately.
* A Mac transport run yielded at position 1 with reason 3, the GPU load guard. The identical stage passed after load fell. A cross-machine trial started before the Mac test worker existed and a compiler comparison preceded the generic build. Both checks ran again with their inputs present.
* A Spark-hosted broker passed the local route tests on loopback and on its LAN address. When the requester was on the Mac, the Spark broker forwarded no records, both endpoints returned 75 and the broker hit the host timeout. The cause remains open. Use the tested Mac-hosted broker or the direct pair on this LAN. WAN traversal across unrelated networks remains unverified.
* [Evidentia replay](../../../proofs/stories.evp) matched all eight named theorem entries. The version 2 kernel accepted 21 declarations with no axioms at root `7f6878704b4d0485b959627b1ac842b8a800addc736dfbe72370ceda2c20f074`. The broken argument and damaged bytes failed with exits 76 and 74. The result assumes equal initial state and corresponding local and remote steps. Executable comparisons supply separate evidence. The historical kernel also replayed the archived pool proof on Arm Linux.
* Intel Arc B580 and B60, AMD RDNA4 and Raspberry Pi 5 are NOT_RUN on physical hardware. In a device-free x86 environment, both models returned 69 for the Intel and AMD device paths. Spark lacked a matching loaded NVIDIA driver and device nodes. No hardware result carries over from a different release. The model runs in private, unmetered pools. Public inference stays disabled pending the [admission and escrow service](../../CONTRIBUTING-COMPUTE.md#public-admission).

## Distribution

[Rebuild the archives](../../STORIES.md#reproduction) from the source commit at the top of this receipt. A second source export with independent builds of all six executables produced byte-identical archives. The [archive checksums](#archive-checksums) are separate from the repository's source checksums. The archive list itself hashes to `5f49e02ce8ffe8c1778f48db6f241976ba0a2a4bb8f7723ed6ed60fa968acf5a`.

Run `tests/package.sh DIRECTORY KIT` for each archive on its corresponding host. Each extracted kit passed the fixed file list, internal checksums, a 44-token score comparison and the rejection of a damaged layer. The Arc test also compared the program certificates, checked both SPIR-V programs and compared simulated scores. The extracted Mac kit started on `127.0.0.1:18180`, refused an unauthenticated model listing and generated the expected story through Studio. The brand check reported zero failures and warnings across 42 HTML captures and their local assets.

These results cover the automated checks. The operator accepted automation in place of the manual Studio review. The packaged model is small and specialized. No run measured general question answering or the speed of a larger model.


## Archive checksums

The [downloadable SHA256SUMS.txt](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/SHA256SUMS.txt) contains these six lines. In the directory with all six archives, run `shasum -a 256 -c SHA256SUMS.txt`. For a single download, run `shasum -a 256` with the archive name and compare the result with its line below.

```text
bc4ca1b60f8dcca97d90ee041166002a1e118674e0418b3ed997f2b8036cc6b2  open-intelligence-a64linux-gb10.tar.gz
280215f028b426aaa7a6d03f6b4cc217eacfa8119e5443614b77565f2fabe04c  open-intelligence-a64linux-grace.tar.gz
65ef83a8e613f7a4e677516c4cf2c2fc0525aed178ac20690d11a6662e0b6470  open-intelligence-a64linux.tar.gz
d7b97fcf834addbcb65c106b9855ea5a35fac668b5809608f60532f2ad65d994  open-intelligence-a64macos.tar.gz
ef9b7b5121284df1c2853a677db4b56ea9b0b246531e15b5f05756d0f7662a07  open-intelligence-x86linux-arc.tar.gz
d8b228eac0fd6a24b17d4ccad028060bd9e09c277d979f764f045cceddb9498c  open-intelligence-x86linux.tar.gz
```

The GB10 device check is BLOCKED_HARDWARE. The Intel and AMD physical device checks are NOT_RUN. These hashes identify the files you downloaded.
