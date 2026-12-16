# Omega, the language of *Open Intelligence.*

Open Intelligence lets you choose which computers can work together on a model. A family can make a private pool, invite a laptop, and take it out of the pool when it changes hands. Each device keeps its own signing key. There is no account server.

## Open Studio

From a private checkout on Apple Silicon or Arm Linux with the pinned compiler, `omega-inspector` and GNU `timeout` available, run

```sh
OUT_DIR=build/host scripts/build.sh && build/host/open-intelligence studio
```

Open [Studio](http://127.0.0.1:18180/) and paste the session key from the first line of terminal output. Enter `Hello` in **Run**. The four-layer test model returns token IDs. Each one appears after Studio checks every output score against a separate reference run. Use **Pools** to invite another computer to run layer 2.

For persistent profiles, move the executable to a private directory before creating a pool. The [Studio guide](docs/STUDIO.md) covers the menu bar, worker setup, sharing rules and local Chat Completions API.

On Linux, set `OMC` to the AArch64 compiler from the `omega-mv` commit in [omc.lock](omc.lock). On macOS, set `OMC_MAC` if it is outside `~/.local/bin`. The build checks the compiler SHA-256 before compiling. To build for x86 Linux, run `scripts/build.sh x86linux` on Arm Linux.

## See the tile compiler at work

Omega's [tile compiler](https://interplane.io/drakestapleton/omega-mv) chooses a schedule for each chip and emits code with a 96-byte resource certificate. The four-layer test model runs seven tiled projections per layer. Arm builds execute the generated NEON kernel. You can also inspect the actual GPU programs and run them through CPU simulators.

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

Read the [protocol and limitations](docs/PROTOCOL-OMPL01-OMPP01.md) before using real data. This is experimental software. Use disposable identities for evaluation.

## Reproduce the checks

`scripts/gate_all.sh` runs the native tests. On Arm Linux, `scripts/gate_all.sh x86linux` also needs `qemu-x86_64`. The build produces an executable, the assembled seeded Omega unit, and checksums in the target directory under `build/`. The scripts assemble, sign, and exercise that program. All product behavior lives in Omega.

Set `EV` to the directory containing the pinned native Evidentia store and version 2 kernel to include [proof replay](docs/PIPELINE.md#proof-scope). Set `HISTORICAL_EV` to the archived Arm Linux kernel executable to replay the original M1 data too. These abstract results complement the executable controls.

Read the [pool checks](docs/evidence/m1/RECEIPT.md), [four-worker comparison](docs/evidence/m2/RECEIPT.md), [two-machine results](docs/evidence/m3/RECEIPT.md) and [contribution checks](docs/evidence/m4/RECEIPT.md) for the tested inputs and hardware limits.

See [contributors](CONTRIBUTORS.md), [license](LICENSE), and [notice](NOTICE).
