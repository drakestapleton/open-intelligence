# Split a story across two computers

A prompt starts on your computer. For each position it runs the first two layers, sends 64 numbers to an invited worker, gets 64 numbers back, runs the last two layers and chooses a token. The worker needs one file. Both computers keep their own attention state for the duration of the request.

The [release archives](https://github.com/drakestapleton/open-intelligence/releases/tag/v0.1.0-alpha) contain a ready-to-run model. To try it alone, open a terminal in the extracted folder.

```sh
./open-intelligence stories verify model
printf 'Once upon a time' | ./open-intelligence stories run model 44
```

The command writes only the continuation and a newline to standard output. Counts, elapsed time and tile dispatches go to standard error. The prompt is read from standard input. Avoid a trailing newline unless you want it in the story. This small model learns narrative fragments. Do not rely on it for factual answers.

## Prepare the files

Skip this section for a full release kit. In a source checkout with the [built program](../README.md#build-from-source) copied to `./open-intelligence`, use either of the following approaches. The download helper needs curl, HTTPS and the pinned [model revision](../model.lock). The program, worker and test gates never initiate these downloads.

**A full model.** Create new directories. File creation is exclusive.

```sh
umask 077
scripts/fetch-model.sh source build/stories260K
mkdir model
./open-intelligence stories pack model <build/stories260K/stories260K.bin
./open-intelligence stories install model tok <build/stories260K/tok512.bin
./open-intelligence stories verify model
```

**A worker with one layer.** On the contributor run

```sh
scripts/fetch-model.sh 2 worker ./open-intelligence
./open-intelligence stories verify worker 2
```

The program lists nine byte ranges within the original checkpoint. Each response must include the exact requested range. The program constructs a deterministic 1,032-byte header and hashes the complete file before writing it. The 181,760 bytes of trained tensors for layer 2 become a 182,792-byte file. Wrong-sized, swapped or damaged slices fail. If a contributor already has the kit, copying only `model/layer2.safetensors` to `worker/` also works.

The requester can omit that layer. Download the remaining parts into a fresh folder on the requester's computer.

```sh
for part in 0 1 3 4 head tok; do
  scripts/fetch-model.sh "$part" requester ./open-intelligence || exit 1
done
```

Use `stories verify requester head` or `stories verify requester 3` for individual pieces. With no part specified, `verify` requires all seven files.

## Hand off layer 2

Use [Pools](STUDIO.md#give-a-worker-one-layer) to enroll a contributor named `laptop` in an unmetered private pool named `family`. The names are local to their computers. Confirm both have the same pool key and signed epoch. The worker follows the [local pause and idle rules](CONTRIBUTING-COMPUTE.md#before-you-contribute). For a quick test, use a device where those rules permit work. Do not share your session key, seed or private folder.

Set `OWNER` and `WORKER` to the requester's and contributor's public keys. Each can display its key with `./open-intelligence key PROFILE`. Set `CLIENT_EP` and `WORKER_EP` on both machines to reachable local IPv4 addresses and UDP ports, for example `192.168.1.10:8851` and `192.168.1.20:8850`. Start the contributor first.

```sh
./open-intelligence stories worker worker 2 3 laptop "$OWNER" "$WORKER_EP" "$CLIENT_EP"
```

On the requester run

```sh
printf 'Once upon a time' | ./open-intelligence stories mesh requester 44 family \
  2 3 "$WORKER" "$WORKER_EP" "$CLIENT_EP"
```

Substitute `model` for either directory if using a full kit. The worker exits after one job. Restart it for each test. For a browser session launch `./open-intelligence studio family --stories requester` and select the same worker in **Pools**. A local session requires all five layers.

Only trust workers with the information that may be recoverable from intermediate activations. The transport authenticates peers and protects messages in transit. A worker can still learn from the values it receives and return incorrect calculations. The Studio story view does not assert a numerical match.

## Compare every returned bit

With all seven parts on the requester, restart the worker and run

```sh
printf 'Once upon a time' | ./open-intelligence stories mesh model 44 family \
  --scores --audit 2 3 "$WORKER" "$WORKER_EP" "$CLIENT_EP" >split.f32
printf 'Once upon a time' | ./open-intelligence stories run model 44 \
  --scores --reference >scalar.f32
cmp split.f32 scalar.f32
shasum -a 256 split.f32
```

The requester replays each remote step with its own tile backend. The second command uses the scalar implementation for the whole model. There are 48 processed positions including prefill. The file holds 44 groups of 512 little-endian binary32 scores. The expected 90,112 bytes hash to `4a717b3b7d7c3cecb327ff242cce017ba17f78669f91572b45fd834ffb0a0802`. This is a comparison of the same ordered tile arithmetic. Direct FP32 projection uses different arithmetic.

The CLI accepts up to 512 UTF-8 bytes and a limit of 1 to 512 generated tokens, subject to 512 processed positions. The prefix includes the beginning-of-sequence token. The last input predicts the first output. Each additional token consumes one more position. `--scores` exposes the entire vector used to choose each output. Treat it as private. If a command fails, discard all partial output.

## More than one worker

A route is a sequence of `LO HI WORKER_KEY DEST BIND` groups. Layer numbers start at zero. The interval includes `LO` and stops before `HI`. Unassigned layers stay local. Each worker needs a distinct destination and the requester binds a different local endpoint per worker. Five disjoint spans are possible. A second group for exactly the same span designates one warm standby with a different identity.

For example, this request gives layer 1 to two workers and layers 3 and 4 to a third. The requester keeps the head, tokenizer and layers 0 and 2.

```sh
printf 'Once upon a time' | ./open-intelligence stories mesh local 8 family \
  1 2 "$PRIMARY" "$PRIMARY_EP" "$LOCAL1" \
  1 2 "$STANDBY" "$STANDBY_EP" "$LOCAL2" \
  3 5 "$LAST" "$LAST_EP" "$LOCAL3"
```

Both copies process the same positions in order. If both respond, every bit must match. After a pause or lost response the remaining copy can continue with its own cache. The program never promotes a cold worker mid-story. A trained span has 1,200 ms per layer to reply, up to 6,000 ms. A two-hop circuit reserves at least 4,500 ms. The fixed four-layer probe keeps its shorter direct deadline. The deadline bounds a contact attempt, and a standby comparison adds its own contact time. Authentication failure, stale membership, disagreement or failed audit ends the run. A retried datagram can elicit the cached reply without advancing the model twice.

For a **single** remote span, [broker and private circuits](TRANSPORT.md) are also available. In broker mode use the broker's endpoint as `DEST` and append `--via BROKER_KEY`. Replace the optional client address on the worker with `--via BROKER_KEY BROKER_EP`. For the two-relay policy use the first relay as `DEST` and append `--onion A_CARD B_CARD WORKER_CARD`. The worker uses `--onion B_EP B_CARD A_CARD OWNER_CARD`. Set up both relays and distribute the policy and member cards first. The [network tests](../tests/stories_network.sh) show complete examples.

## Where the tile compiler runs

[Stories260K](https://huggingface.co/karpathy/tinyllamas/tree/0bd21da7698eaf29a0d7de3992de8a46ef624add/stories260K) is Andrej Karpathy's five-layer Llama 2 model trained on TinyStories. Its vocabulary has 512 entries. Hidden states have width 64. Eight query heads share four key/value heads. The decoder uses RMS normalization, adjacent-pair rotary positions, causal attention, a 172-wide SwiGLU feed-forward layer and tied embedding and output weights.

The loader keeps the original binary32 tensors. The default path packs the seven matrices per layer for query, key, value, attention output, gate, down and up projections into the [Omega tile compiler's](PIPELINE.md) 16 by 16 MXFP4 operation. Each 16-element row uses six residual passes. Each pair uses twice its original scales with one-half mixing. Padding lanes are zero. The implementation accumulates the three pairs and the input blocks in a fixed order. The resulting 540 tile calls per layer per position drive the generated Arm code, the x86 scalar path, the simulators and the optional device adapters. The final vocabulary projection, normalization, attention and sampling run on the host.

`--fp32` uses direct, uncompressed floating-point projections. `--reference` uses the ordered scalar tile oracle. Both are local comparison modes. The [model test](../scripts/stories.sh) checks the greedy text against four runs of the independently built [upstream decoder](https://github.com/karpathy/llama2.c/blob/350e04fe35433e6d2941dce5a1f53308f87058eb/run.c). Equal text on those inputs does not establish equal FP32 scores or language quality on other prompts.

The [model files](../model.lock) and tokenizer are MIT licensed. See [the upstream license](../LICENSE-TINYLLAMAS). The release reorganizes tensor payloads by layer. No third-party runtime or model download runs during inference.

## Device test

Use the [Arc testing kit](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-x86linux-arc.tar.gz) on an authorized Linux x86-64 test machine. The static executable works without a GPU. First check the packaged program and run its CPU simulation.

```sh
sha256sum -c CHECKSUMS.txt
./open-intelligence tile intel-xe2-spv check <intel-xe2-spv.spv
spirv-val --target-env opencl2.2 intel-xe2-spv.spv
./open-intelligence stories run model 1 --scores --reference </dev/null >expected
./open-intelligence stories run model 1 --scores --simulate intel-xe2-spv </dev/null >sim
cmp expected sim
```

For a physical B580 or B60 test install the system OpenCL loader and a driver supporting SPIR-V on that device. Use the correct platform and device indices in place of `0 0`. Check the program exit before comparing output.

```sh
timeout -k 5 110 ./open-intelligence-opencl stories run model 1 \
  --scores --device intel-xe2-spv 0 0 </dev/null >observed && cmp expected observed
```

A successful run must produce the full 2,048-byte vector, match the reference and report 2,700 dispatched tiles. Record device identity, driver and OS versions, release digest, command, output digest and exit code together. Test AMD RDNA4 with `amd-rdna4` and the corresponding file. Raw Intel Xe2 supports simulation only. A worker can append the same `--simulate CHIP` or `--device CHIP PLATFORM INDEX` selection after its other arguments.

Physical Intel Arc and AMD execution is `NOT_RUN`. The physical GB10 gate is `BLOCKED_HARDWARE` because the matching driver and device nodes are unavailable on the tested Spark. The separate GB10 executable accepts `sm121` on the [pinned Spark configuration](PIPELINE.md#optional-linux-gpu-packages) only. Obtain an authorized hardware window first. No device installation, driver changes or binding changes are part of the package. A certificate, CPU simulation or result on a different GPU cannot qualify these targets.

## Reproduction

Set up the [build tools](../README.md#reproduce-the-checks). Use the pinned source files from [model.lock](../model.lock). Run `scripts/gate_all.sh TARGET 6` for the complete model suite. For individual checks run `6-kit`, `6-units`, `6-model`, `6-context`, `6-tiles`, `6-split`, `6-mixed`, `6-routes`, `6-private`, `6-web`, `6-stream` and `6-acp` in order. QEMU evaluates each emitted GPU program offline and uses four emulated x86 CPU workers for the network replay. Native Arm runs the four simulators in separate network workers. Keep all tests within their bounded stages.

The [Evidentia source](../proofs/stories.evp) covers the relation between deterministic local, remote and retry steps under the declared premises. Run `scripts/replay.sh stories` with `EV` set to the pinned Evidentia build. These abstract results depend on the step assumptions. They do not prove the arithmetic implementation, secrecy, device identity or compiler correctness.

To assemble the distribution on Arm Linux, place the qualified Mac executable, assembled unit and checksum file in `build/a64macos`. Run the Linux gates with `OI_ARM_PROFILE=grace-x925` for Arm and the normal compact x86 compiler for x86. Use `OI_X86_ICD_ROOT` for an optional isolated x86 loader test. This directory must have an x86-64 interpreter under `lib64` and the loader, C library and OpenCL ICD loader under `lib`. The test mounts no GPU devices. Build the generic Arm target separately and choose an unused destination.

```sh
OUT_DIR=build/a64linux-generic OI_ARM_PROFILE=auto scripts/build.sh a64linux
scripts/package.sh build/release
tests/package.sh build/release x86linux-arc
```

The packager uses GNU tar and gzip, normalizes file metadata and includes only a fixed list of files. `BUILD.txt` identifies the source manifest by SHA-256. `CHECKSUMS.txt` covers the extracted contents. Verify each archive against the release's external `SHA256SUMS.txt` before extraction. Run `tests/package.sh` with the corresponding kit name on the intended host.
