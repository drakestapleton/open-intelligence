# Omega, the language of *Open Intelligence.*

Give one layer of a language model to a computer you trust. Your computer runs the other layers, keeps the tokenizer and writes the next word. Start with one computer, then invite a second into your private pool. No account is required.

[**Download for Apple Silicon**](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-a64macos.tar.gz) · [Arm Linux](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-a64linux.tar.gz) · [Spark Grace](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-a64linux-grace.tar.gz) · [x86 Linux](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-x86linux.tar.gz) · [Checksums](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/SHA256SUMS.txt)

## Open Studio

Extract the archive into a private folder. Open a terminal in that folder and run

```sh
./open-intelligence studio --stories model
```

Open [Studio](http://127.0.0.1:18180/), enter the session key from your terminal and click **Write**. The opening is “Once upon a time”. A five-layer [Llama 2 story model](https://huggingface.co/karpathy/tinyllamas) writes the next few lines. The [first run](docs/FIRST-RUN.md) works offline. Keep your terminal output and the folder private once you start creating profiles.

This is an **experimental alpha**. Stories260K is a tiny completion model trained on children's stories. Expect repetition and mistakes. The [model guide](docs/STORIES.md) shows how to give a worker only its assigned weights, prove a replay match and check an interrupted run. The [Studio guide](docs/STUDIO.md) covers the menu bar, sharing controls and local Chat Completions API. Builds from source can also run the model [inside an editor](docs/EDITOR.md). Mac binaries are ad hoc signed. Linux standard builds are static.

For development, the [Arc kit](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-x86linux-arc.tar.gz) includes the static x86 executable and a separate OpenCL build. The [GB10 kit](https://github.com/drakestapleton/open-intelligence/releases/download/v0.1.0-alpha/open-intelligence-a64linux-gb10.tar.gz) includes the Grace build and an experimental driver build. The [device test](docs/STORIES.md#device-test) describes the hardware requirements. We exercised the split on Apple Silicon and Spark Grace CPUs. Physical Intel and AMD runs are `NOT_RUN`. Spark GB10 is `BLOCKED_HARDWARE` on the current host configuration.

## Share what you know

Offer a note, or one entry from your Cortex, to the people in your private pool. Sharing is local first and starts off. You read exactly what would leave before you offer it, and you can withdraw, block and report. It is for adults. [Share knowledge](docs/SHARING.md). This is in builds from source until the next release.

## Build from source

On Apple Silicon or Arm Linux with the pinned compiler, `omega-inspector` and GNU `timeout`, run

```sh
OUT_DIR=build/host scripts/build.sh
build/host/open-intelligence studio
```

Without a model directory, Studio uses the built-in four-layer test model. Type `Hello` in **Run** to see a sequence of token IDs. Use **Pools** to invite another computer to run layer 2.

On Linux, set `OMC` to the AArch64 compiler from the `omega-mv` commit in [omc.lock](omc.lock). Set `OMC_MAC` on macOS if the compiler is outside `~/.local/bin`. The build checks the compiler SHA-256 before compiling. For x86 Linux run `scripts/build.sh x86linux` on Arm Linux.

## See the tile compiler at work

Omega's [tile compiler](https://github.com/drakestapleton/omega-mv) chooses a schedule for each chip and emits code with a 96-byte resource certificate. All seven learned projections per layer of Stories260K use that compiler's tile operation by default. The four-layer test model uses the same operation. Arm builds execute the generated NEON kernel. You can also inspect the actual GPU programs and run them through CPU simulators.

```sh
build/host/open-intelligence tile local info
build/host/open-intelligence logits builtin 12 3 > native.bin
build/host/open-intelligence logits builtin 12 3 --simulate intel-xe2-spv > simulated.bin
cmp native.bin simulated.bin
```

The output contains 12 sets of 32 binary32 scores. A successful comparison is silent. This small deterministic model tests the pipeline. It has synthetic weights and cannot have a meaningful conversation. See [the pipeline guide](docs/PIPELINE.md) to split the run across four workers, check a layer before admitting it and build the opt-in Linux GPU executors.

## Invite a computer

Run these commands in a private directory with the compiled file named `open-intelligence`. For this local walk-through the owner and laptop use separate profiles on the same machine.

```sh
./open-intelligence create family
laptop=$(./open-intelligence identity laptop)
./open-intelligence enroll family "$laptop" 1
./open-intelligence invite family "$laptop" | ./open-intelligence join laptop
./open-intelligence show laptop
```

On two computers, create the laptop identity on the laptop. Send the public key to the owner and return the invite over a trusted private channel. Compare the printed pool key with the owner's. Never send a `.seed` file. An invite contains the membership list. A change takes effect on another device when that device verifies the signed update. Keep every update in order.

## Connect two computers

Start a worker on the contributor. Set `ENDPOINT` to its reachable IPv4 address and UDP port. Set `OWNER` and `WORKER` to the public keys from the invitation step.

```sh
./open-intelligence worker laptop "$OWNER" "$ENDPOINT"
```

On the owner, run the split and compare the logits to the reference.

```sh
./open-intelligence mesh family "$WORKER" "$ENDPOINT" 12 3 >split
./open-intelligence logits builtin 12 3 --reference >reference
cmp split reference
```

When the test is over, remove the laptop. In the single-machine example, run the two commands below. For separate machines transfer the exported file to the laptop and give it to `apply` on standard input.

```sh
./open-intelligence revoke family "$laptop"
./open-intelligence export family | ./open-intelligence apply laptop
```

[The transport guide](docs/TRANSPORT.md) covers automatic placement, warm standby, direct connections, the broker, optional private circuits and Bazinga checkpoints.

## Contribute a stage

Run `open-intelligence sensors` to check local readiness. Pause a worker with `open-intelligence pause laptop` and resume with `open-intelligence resume laptop`. A new laptop profile defaults to idle-only. Credit sharing is optional in private pools. [Earn, spend and verify a contribution](docs/CONTRIBUTING-COMPUTE.md).

## How the pieces fit

Signed membership, invitations, co-administration, revocation, prompt screening and the built-in model work across enrolled machines. A private pool can meter work with signed receipts, replay stages, promote a standby and quarantine repeated bad results. Use a private directory for local worker pipes. A certificate describes a program. It cannot identify who ran it or which physical device they used.

Private pools start with public overflow disabled. The `public-check` command only previews what the local filter would release. A positive result requires pool policy, a local opt-in, per-request consent, and a clean prompt. Treat prompts and intermediate activations as sensitive on any participating device.

Public jobs remain disabled. The local starter and private credit tests use the built-in model. Stories260K uses unmetered private pools only.

Read the [protocol and limitations](docs/PROTOCOL-OMPL01-OMPP01.md) before using real data. This is experimental software. Use disposable identities for evaluation.

## Reproduce the checks

Start by running `scripts/fetch-model.sh source build/stories260K` once, or set `OI_STORIES_SOURCE` to an offline copy of the two original files in [model.lock](model.lock). `scripts/gate_all.sh` runs the native tests. On Arm Linux, `scripts/gate_all.sh x86linux` also needs `qemu-x86_64`. The build produces an executable, the assembled seeded Omega unit, and checksums in the target directory under `build/`. The scripts assemble, sign, and exercise that program. All product behavior lives in Omega.

Set `EV` to the directory containing the pinned native Evidentia store and version 2 kernel to include [proof replay](docs/PIPELINE.md#proof-scope). Set `HISTORICAL_EV` to the archived Arm Linux kernel executable to replay the original M1 data too. These abstract results complement the executable controls.

Read the [pool checks](docs/evidence/m1/RECEIPT.md), [four-worker comparison](docs/evidence/m2/RECEIPT.md), [two-machine results](docs/evidence/m3/RECEIPT.md), [contribution checks](docs/evidence/m4/RECEIPT.md) and [Studio results](docs/evidence/m5/RECEIPT.md) for the tested inputs and hardware limits. The [release receipt](docs/evidence/m6/RECEIPT.md) records the 20% handoff, physical model split, failed attempts and [archive checksums](docs/evidence/m6/RECEIPT.md#archive-checksums). See [the reproduction guide](docs/STORIES.md#reproduction) for the complete model checks and packaging commands.

See [license](LICENSE) and [notice](NOTICE).
