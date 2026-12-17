# Studio

Studio runs on the computer where you launch it. With a [release kit](../README.md#open-studio), choose **Write** to continue a story. For a small deterministic check, launch without model files and choose **Run**.

## Start a private session

Use a private working directory on each device. From the unpacked kit, launch the model. If you [built the executable](../README.md#build-from-source) without any model files, omit `--stories model`.

```sh
umask 077
./open-intelligence studio --stories model
```

Open [127.0.0.1:18180](http://127.0.0.1:18180/). Paste the 64-character **session key** from the first line of standard output. Anyone who has this key can operate Studio, including its pool controls. Keep terminal output private. Never enter a device seed here.

With Stories260K, leave the suggested opening or enter one of your own and select **Write**. **Continue** feeds the combined story back into the local model when enough room remains. Without model files, type `Hello` and select **Run**. The diagram shows which computer performs each part. The tesseract can be paused independently of compute sharing. The footer offers Amber, Parchment, High contrast and Red-green safe themes.

The `oi-tiny-1` model has four layers and synthetic weights. It hashes the sample into a single starting token and selects the highest scoring token at each step. It only produces IDs `t0` through `t31`. Expect a sequence such as `t9 t13 t18`, with no prose. A separate local scalar run supplies all 32 expected binary32 scores per position. A token appears only after every score matches bit for bit. A **0 ULP** result applies to that output. It cannot establish the physical identity of a device. Simulation is labeled.

Use `studio family` to reopen a profile named `family`. Profiles, keys, holds and signed records live in the working directory. Keep these files off source control and out of shared or synchronized folders. Use `--port 18183` to choose another unprivileged port or append `--headless` to omit the desktop control. Studio listens on IPv4 loopback only. Keep it off reverse proxies and remote port forwards.

## Give a worker one layer

Use two machines on your own network. Each must have an executable for its processor. Use synthetic samples. An enrolled worker sees its activation vectors and can learn information about the input.

1. On the requesting computer, open **Pools**, create a pool named `family` and note the owner public key. If another profile is open, expand **Create, join or open another pool**.
2. On the second computer, open **Pools**, choose **Create device** under **Join a pool** and name it `laptop`. Send its public key to the owner over a trusted channel.
3. In **Add a computer**, the owner enters that public key, chooses a permission and clicks **Add computer**. Select **Issue invitation** beside that member. Send only the `oi-pool://` invitation privately to that device. It contains the signed roster.
4. On `laptop`, paste the invitation and click **Join pool**. Compare the pool key directly with the owner before contributing. Confirm the same signed epoch appears on both machines.
5. From another terminal in the worker's private folder, run the command below. Set `OWNER` to the requesting owner's public key and `ENDPOINT` to the worker's actual IPv4 address and UDP port, for example `192.168.1.2:8850`.

```sh
./open-intelligence sensors
./open-intelligence worker laptop "$OWNER" "$ENDPOINT"
```

The worker waits up to a minute for a handshake and serves one job. Start it again for each new run. A device permitted to **Contribute when idle** needs a full minute without input and supported sensors. Check the [local limits](CONTRIBUTING-COMPUTE.md#before-you-contribute) before starting a worker. If both parties choose **Always ready**, the contributor can confirm locally with `./open-intelligence always-ready laptop`. Use `idle-only laptop` to withdraw that choice.

On the owner, expand **Use this worker** beside the member. Enter the same worker address and the requester's own reachable local IPv4 address and port. Select **Select worker**, return to **Run** and check the displayed worker fingerprint before sending `Hello`. The requester runs layers 0 and 1, the worker runs layer 2 and the requester finishes layer 3. The owner can restore local mode with **Use this computer only**. Selection also clears when you change profiles or restart Studio.

Studio checks both membership and the channel when a request begins. A missing worker stops the job. If another tab changes placement, return to **Run** to review the destination and submit again. An interruption after streaming starts leaves only the verified prefix. For standby, broker and private circuit options, see [transport](TRANSPORT.md).

### Use the trained model on two machines

Start Studio with `studio family --stories model`. Replace the worker command above with

```sh
./open-intelligence stories worker worker 2 3 laptop "$OWNER" "$ENDPOINT" "$CLIENT_EP"
```

Use a [directory named worker](STORIES.md#prepare-the-files) that holds layer 2, or replace the second `worker` with `model` for a whole kit. The requester keeps layers 0, 1, 3 and 4. Set `CLIENT_EP` to its address and port in the worker selection form. If the requester lacks layer 2, its map shows **Unassigned** until you choose a worker. When a required local file is missing or damaged, restore it from the original kit and choose **Check again**. The contributor starts a new process for each request. The **Continue** button is available only for local runs.

The story view displays the worker profile and time. There is no automatic replay of the remote layer. Use the [audited CLI comparison](STORIES.md#compare-every-returned-bit) with all model files for a numerical check. Choose the matching worker command when switching between models.

## Control sharing

**Activity** shows the local hold and, on an owner profile, the verified ledger. A credit represents one verified job in this pool. Pending reservations reduce the available amount. A ledger that fails verification hides balances. The [contribution guide](CONTRIBUTING-COMPUTE.md) explains receipts, probation and spending.

Contributors pause at **20% battery or below**. At 21% or higher a new job can start if idle, GPU load, temperature and manual controls allow it. A worker that already yielded needs a fresh start. The battery rule leaves your own local requests available.

Open **Activity** with a profile selected to see the local battery reading. Reopen the page for a fresh reading. **Paused by you** takes priority over **Paused · battery**. If you release a manual pause at 20%, the battery pause remains. **Automatic** leaves the decision to the worker for each stage. **Check failed** means a required sensor reading was unavailable. A computer without a battery omits the percentage. These readings stay on this device.

Click **OI** in the Mac menu bar to pause the active profile's contribution. Click again to release the hold. This leaves personal runs available. On Linux the tray requires a compatible StatusNotifier watcher and the user's session bus. If the desktop control is unavailable, use **Activity** or `./open-intelligence pause laptop` and `./open-intelligence resume laptop`.

Studio handles one connection at a time. The integrated icon processes clicks between requests. To keep the control responsive during a long request, start Studio with `--headless` and run `./open-intelligence tray laptop` in another terminal in the same folder. The standalone control stays on the named profile.

Each owner change in **Sharing rules** signs a new epoch.

| Rule | Effect |
|---|---|
| Give to get | Meter shared jobs through the contribution commands. Direct unpaid splits are refused. |
| Exact checks | Require exact replay. Studio always compares the built-in model. |
| Public overflow | Permit the additional opt-in checks. Public inference remains disabled. |
| Private relays | Require the private circuit path. Studio refuses a direct split. |

Use **Revoke** to remove a member. Send each [signed update](../README.md#connect-two-computers) in order to the remaining computers. Offline devices cannot learn about a revocation until they receive the update. A stale signed epoch prevents a new shared job with an updated peer.

## Local API

Studio serves a subset of the OpenAI Chat Completions interface. Supply the startup key as a bearer token. Requests use the active Studio route at admission. For a dedicated local endpoint, start a separate session on another port with no worker selected. Do not share the key with an external service.

In a second Bash or Zsh terminal, run `read -r -s ACCESS` and enter the key when the terminal waits. Then run

```sh
printf 'Authorization: Bearer %s\n' "$ACCESS" |
  curl --noproxy '*' -sS -N -H @- -H 'Content-Type: application/json' \
  --data '{"model":"oi-tiny-1","messages":[{"role":"user","content":"Hello"}],"max_completion_tokens":12,"stream":true,"stream_options":{"include_usage":true}}' \
  http://127.0.0.1:18180/v1/chat/completions
unset ACCESS
```

With `--stories model`, change the model name in the example to `stories260k` and the input to `Once upon a time`. This model continues the input. It has no chat template. Its prompt count includes the beginning-of-sequence token and the encoded text. It reports generated text tokens separately. The built-in probe remains available as `oi-tiny-1`.

A complete stream starts with an assistant role, sends text deltas and a finish record, then optional usage and `[DONE]`. Byte tokens may be combined to finish a UTF-8 character. A story interruption after the stream starts emits an error when possible and omits `[DONE]`. Discard partial results. Omit both `stream` and `stream_options` for a single JSON response. Use `GET /v1/models` with the same authentication to list available models.

* Use a JSON body of up to 8,192 bytes. Provide one to sixteen plain-text messages with `system`, `developer`, `assistant` or `user` roles, ending in a user message. Both models join the text with newlines, up to 512 UTF-8 bytes total. The built-in probe counts one input token. Stories260K must also fit its 512-position context.
* Choose `max_completion_tokens` or `max_tokens` from 1 through 64. The default is 12. Only greedy output is supported. Optional `temperature` must be `0` or `0.0` and `n` must be `1`.
* Unknown fields, duplicates and unsupported settings are refused. Samples pass through a local privacy filter. Use disposable text even on a local run. The filter cannot identify every secret.
* HTTP 400 means malformed input or an unsupported option. Check authentication and policy on 403. Reopen a stale form on 409. Check the worker or restore local execution on 503.

The browser uses a separate form grant. **Sign out** invalidates that grant across tabs. Stop the process with Control-C to end API access and destroy the session. A fresh launch issues a new key.

## Reproduce the checks

Run `scripts/gate_all.sh TARGET 5` after setting up the [build tools](../README.md#reproduce-the-checks). For separate bounded checks run `5-app`, `5-units`, `5-tray`, `5-web` and `5-split` in that order under the same build directory. Set `OI_STUDIO_QA_PORT` to an unused loopback port if you are reviewing Studio concurrently. Tests use disposable profiles. Linux tray checks use a private bus. The Mac test activates its own status item twice.

The native [proof source](../proofs/studio.evp) and [broken control](../proofs/studio-broken.evp) exercise the abstract guards. Executable comparisons, real requests and desktop tests check their implementation separately.

## Credits

Adapted from the [AIEN network page](https://www.aienos.com/network/) in [aienos.com](https://interplane.io/drakestapleton/aienos.com) at `b91763c8337b7d2d0e8437042d7334755846b643`. The Studio renderer projects the tesseract in seeded Omega and serves the original monochrome AienOS mark and the original `network-grain.webp` texture locally. The decorative orbits carry no traffic. The layer labels come from the current run.

AienOS website (aienos.com)
Copyright 2024-2026 Drake Stapleton and AIEN Contributors
Licensed under the Apache License, Version 2.0 with LLVM Exceptions. See [NOTICE](../NOTICE) for trademarks.
