# Contribute compute on your terms

The default private pool lets its members share without credits. A pool owner can enable Give-to-Get. One successful twelve-position built-in model job earns one unit of work within that pool. Members cannot sell units, transfer them to other pools, or exchange them for public compute.

Stories260K jobs use unmetered private pools. The credit unit covers the fixed test workload only. Choosing a metered pool blocks the trained split. No story generation receives or spends a credit.

## Before you contribute

Run `open-intelligence sensors`. The result reports aggregate idle time in milliseconds, battery percentage, GPU utilization and thermal state. No key, pointer position or event stream is read. In a private directory you can pause or resume a profile at any time.

```sh
open-intelligence pause laptop
open-intelligence resume laptop
```

An idle contributor waits for a minute without input. An always-ready contributor accepts work during interaction. A laptop defaults to idle even with a role 2 invitation. Run `always-ready laptop` to accept the role locally or `idle-only laptop` to withdraw that permission. Local consent cannot upgrade a role 1 invitation. A worker stops at an activity, battery, load, thermal or manual veto. Start a new worker when the reason has cleared. An authenticated yield transfers work to a ready standby.

| Reading | Interpretation |
|---|---|
| Battery at 20% or below | Yield, including on external power |
| Battery from 21% to 100% | Eligible only when all other checks pass |
| GPU load at 80% or above | Yield |
| Thermal state 2 or 3 | Yield |
| 101 for battery | No battery reported |
| 101 for GPU | No load channel. Only an always-ready CPU can proceed |
| 18446744073709551615 for idle | No desktop idle service. Idle-only requests stay suspended |
| Unknown required reading or delayed scan | Suspend |

The Mac reads Core Graphics elapsed time, IOKit power sources, the accelerator's aggregate device utilization counter when available and Foundation thermal state. These are local observations. GPU counters vary by driver. Linux queries the calling user's GNOME idle monitor on the local session bus. It checks BAT0 through BAT3, up to ten thermal zones and the first eight DRM card load counters in sysfs. Linux uses the 78 and 85 degree thresholds from Omega Watt's warm and default ceilings. No fan, power, driver or firmware settings change. Unsupported sensors can prevent lending. An always-ready headless CPU still requires thermal data.

## Earn and spend

Create an owner and two contributors using the [invitation guide](../README.md#invite-a-computer). The commands below assume separate private profile directories on each device. Replace the variables with the public keys and endpoints established during setup. Starting from the default policy, the owner turns on metering.

```sh
open-intelligence policy family 38
open-intelligence export family > epoch.ompl
```

Copy just the signed update to each participant. Use `apply laptop < epoch.ompl` or the corresponding local profile name. A new participant joining after the change already has that epoch.

On the first contributor, try a one-time local example. This uses that device's own CPU. Then offer the verified Tile stage to the owner. Keep the output of `starter` private.

```sh
open-intelligence starter laptop 3 > first
open-intelligence offer laptop "$OWNER" "$FIRST_EP" "$OWNER_EP"
```

The owner sponsors the request. After the first run, repeat the offer and the sponsored request twice more for three audited contributions. Compare the output with `logits builtin 12 3 --reference`.

```sh
open-intelligence give family "$FIRST_KEY" "$FIRST_EP" 3 --bind "$OWNER_EP" > scores
open-intelligence credits family "$FIRST_KEY"
```

The laptop can now ask the second contributor to work. The laptop signs a single-use ticket, which authorizes the owner to debit one unit for a specific model, stage, token, length and set of eligible workers. Transfer this private ticket to the owner. Start `offer` on the second contributor using its own profile and endpoints.

```sh
open-intelligence ticket laptop 3 "$SECOND_KEY" > request.ticket
```

The owner checks the signature, funds and current manifest, runs the request and returns the result over the participants' trusted channel.

```sh
open-intelligence spend family "$SECOND_KEY" "$SECOND_EP" --bind "$OWNER_EP" < request.ticket > result
open-intelligence credits family "$FIRST_KEY"
open-intelligence credits family "$SECOND_KEY"
```

To add a hot standby, include its key after the worker key in `ticket` and its key and address after the primary endpoint in `spend`. For `give` put the extra pair after the token. A standby must use its own profile and invitation. Its socket uses a separate source port.

## What gets checked

Every stage answer is compared with a local ordered reference on the same inputs, including the sign bit of zero. Nonfinite values fail. The first three good jobs also trigger a second full end-to-end replay with an empty KV cache. After probation an independent draw samples one job in twenty. The issuer draws a private 16-bit value, discards 65520 through 65535 and samples residue zero modulo twenty. Eight discarded draws refuse a new job. Sampling never relaxes the stage check.

Three authenticated bad results quarantine the member. Timeout, revocation, a local failure or a contributor returning to work earns no credit and no fraud strike. One returned result settles the job. A standby cannot be paid a second time for the same reservation. A single credit measures the specific test job. It makes no claim about relative speed, energy or model quality.

A worker may append `--simulate intel-xe2`, `--simulate intel-xe2-spv`, `--simulate amd-rdna4` or `--simulate sm121` to exercise a compiled GPU path on its CPU. Supported device builds accept `--device CHIP PLATFORM INDEX` after the endpoint arguments. Use only an available authorized device with matching drivers and sensors. The encrypted acknowledgement includes the worker's claimed execution mode and compiled profile. Mode 0 means host, 1 simulation, 2 device adapter. The owner verifies the certificate digest. Neither the digest nor a correct output proves physical GPU use.

Physical device coverage for this milestone is BLOCKED_HARDWARE on GB10 under VFIO and NOT_RUN on Intel Arc and AMD. The built-in model uses host execution or a separately selected target.

## Journal, checkpoints and recovery

The owner is the sole writer. Each slot is an exclusively created, flushed `PROFILE.N.omdn`. Read operations start at the first slot, pin the root to the pool identity, verify every signature and predecessor, and reconstruct the counters. An open job consumes a signed reservation before routing. One close record either credits the selected worker or returns the unit. A request produces no external scores before settlement. A failed output stream after settlement does not reverse the work.

Only a successful payout carries the Droid Net `OMDN01` prefix and `trit=1`. Private reservation, cancellation and fault records use separate labels. Signatures cover everything before `|pk=`. The fixed 296-byte event encoded as lowercase hex contains the slot, previous line hash, roster digest and epoch, ticket nonce, three public keys, ticket hash, certificate and output commitments, operation, winner or failing sides, audit mask, length, model profile, target and execution mode and verifier profile. Each positive line can be given privately to the selected worker for `verify-earning PROFILE < receipt` at the matching pool epoch. The command checks one historical fact. Only the complete owner journal controls spending.

```sh
open-intelligence check-ledger family
open-intelligence ledger-seal family > checkpoint
open-intelligence verify-ledger-seal family < checkpoint
```

Keep the latest signed 104-byte checkpoint separately. A private [Bazinga store](TRANSPORT.md) can carry that witness. It contains a sequence number, a chain digest and a signature. It cannot settle a job. An earlier valid prefix or a fork requires an independent witness to detect. Never merge competing histories by concatenating the files. A local machine compromise, a lost signing key or two authorities cloning the same seed breaks this trust model. Back up the complete directory and pin the witness outside it.

If the owner was interrupted during a reservation, stop the interrupted request, check for `pending=1` and use `cancel-job family` once. The cancellation refunds the unit and retires the ticket. Torn records fail closed. Restore a verified backup before resuming. This release bounds a journal at 4,096 slots and serializes paid jobs. It has no automatic compaction.

## Public admission

The [Open Humanity admission rules](https://interplane.io/drakestapleton/aien-architecture-mv) reserve public inference for admitted users. The starter runs locally and consumes no network quota. `verify-tier PROFILE TRUSTED_ISSUER_KEY < lease` checks the Halo OMHLV1 signature, issuer, device, validity times, tier, quota and quarantine fields. Pin the issuer through an independent trusted channel.

A lease cannot prove current unspent funds, stake or a live revocation check. Open Intelligence keeps public dispatch disabled pending the online admission and escrow service. The test pool is private. Combined onion and metered routing is also refused. A separate unmetered private pool can use [the encrypted two-relay route](TRANSPORT.md#optional-private-route).

## Verification

After stage 1, run `scripts/gate_all.sh TARGET 4`. The bounded subgroups are `4-host`, `4-units`, `4-earn`, `4-fraud`, `4-yield`, `4-race` and `4-chips`. Build the units before the integration groups. The injected transitions and changed answers live only in a separate test executable. The clock test measures a local monotonic interval on one host. It cannot bound physical sensor latency, OS scheduling, a remote network or a GPU launch.

The native Evidentia ledger graph checks the abstract payment and veto conditions, exclusive choice, one unit added, duplicate refusal and cancellation arithmetic. It assumes honest input bits. Runtime tests check the correspondence in `ldReserve`, `ldClose`, `ldResult`, `igEvaluate` and `nrRouted`. The graph does not establish cryptography, transaction durability, system timing or physical hardware identity.
