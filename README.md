# Omega, the language of *Open Intelligence.*

Open Intelligence lets you choose which computers can work together on a model. A family can make a private pool, invite a laptop, and take it out of the pool when it changes hands. Each device keeps its own signing key. There is no account server.

**Start with a private pool.** From a checkout with the pinned compiler, `omega-inspector`, and GNU `timeout` available, run this on Apple Silicon or Arm Linux.

```sh
OUT_DIR=build/host scripts/build.sh && build/host/open-intelligence --help
```

On Linux, set `OMC` to the AArch64 compiler from the `omega-mv` commit in [omc.lock](omc.lock). On macOS, set `OMC_MAC` if it is outside `~/.local/bin`. The build checks the compiler SHA-256 before compiling. To build for x86 Linux, run `scripts/build.sh x86linux` on Arm Linux.

## Invite a computer

Run these commands in a private directory with the compiled file named `open-intelligence`. For this local walk-through the owner and laptop use separate profiles on the same machine.

```sh
./open-intelligence create family
laptop=$(./open-intelligence identity laptop)
./open-intelligence enroll family "$laptop" 1
./open-intelligence invite family "$laptop" | ./open-intelligence join laptop
./open-intelligence show laptop
./open-intelligence revoke family "$laptop"
./open-intelligence export family | ./open-intelligence apply laptop
```

On two computers, create the laptop identity on the laptop. Send the public key to the owner and return the invite over a trusted private channel. Compare the printed pool key with the owner's. Never send a `.seed` file. An invite contains the membership list. A change takes effect on another device when that device verifies the signed update. Keep every update in order.

## How the pieces fit

The first milestone implements signed membership, device invitations, co-administration, revocation, and prompt screening. It operates locally. The next milestone uses [Omega's tile compiler](https://interplane.io/drakestapleton/omega-mv) to compile and check the work assigned to each stage. Transport, contribution accounting, the local dashboard, and open-weight releases follow in that order.

Private pools start with public overflow disabled. The `public-check` command only previews what the local filter would release. A positive result requires pool policy, a local opt-in, per-request consent, and a clean prompt. Treat prompts and intermediate activations as sensitive on any participating device.

Read the [protocol and limitations](docs/PROTOCOL-OMPL01-OMPP01.md) before using real data. This is experimental software. Use disposable identities for evaluation.

## Reproduce the checks

`scripts/gate_all.sh` runs the native tests. On Arm Linux, `scripts/gate_all.sh x86linux` also needs `qemu-x86_64`. The build produces an executable, the assembled seeded Omega unit, and checksums in the target directory under `build/`. The scripts assemble, sign, and exercise that program. All product behavior lives in Omega.

The [proofs](proofs/) model authorization, revocation, size bounds, and consent. Run `scripts/check_proof.sh build/proof-run` in a new output directory with the native Evidentia tools installed. Each positive check has a deliberately broken control. The proofs cover the stated models only.

See [contributors](CONTRIBUTORS.md), [license](LICENSE), and [notice](NOTICE).
