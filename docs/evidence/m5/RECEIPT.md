# M5. Studio on two computers

Codex tested clean Git archives of `197d838f0de745edc6f3ba6d2782386765973dfe` on 2026-12-17 UTC. Both hosts verified `SHA256SUMS.txt` with digest `bfb7344b7d09fe5305ba6635b217e16fe30cd3e3e5e201f4f152951ac00f40fa`. This receipt describes the source commit above. The subsequent documentation commit updates the source list.

## Reproduction

Use the [M4 environment](../m4/RECEIPT.md#build-and-replay) with the [compiler pins](../../../omc.lock). In one build directory per target, run `scripts/gate_all.sh TARGET STAGE` with stages `1`, `2`, `3-units`, `3-transport`, `3-private`, `4-host`, `4-units`, `4-earn`, `4-fraud`, `4-yield`, `4-race`, `4-chips`, `5-app`, `5-units`, `5-tray`, `5-web` and `5-split`. Include `3-stock` after `3-private` on x86. All these stages exited 0. On Apple Silicon the automated HTTP checks used `OI_STUDIO_QA_PORT=18181` to keep the review session on 18180 separate. Linux used the default port. Only the local test rigs used substitute sensor inputs.

| Target | Execution | Bytes | Executable SHA-256 |
|---|---|---:|---|
| `a64macos` | Apple Silicon, ad hoc signature | 822736 | `861870bc0d69f07802f1dee5430a823974ff3aa54dbc5d918bb358d7e3e72230` |
| `a64linux` | Spark Grace CPU, static | 781204 | `142cc7126185068ed7378d2c7fc2bb16f4114d060051c69ab9fbb89984dd8966` |
| `x86linux` | QEMU on Spark, static | 1254778 | `c90204f83771c2b936f176ef6eb5c361a1dfb14bb093084545e22aa71348281d` |

The assembled sources in order had SHA-256 `04c00c4b995a88d50c8afbb9b7f6a3aee475a7b4b45da83c09cf93f52be8987c`, `bf9929f9dd4b1c37a71ad92d8884b3413d3bbb0dd69e8281d0cc711ca1e6b221` and `c156ffabf03b7d4d37ad546eb315b985cb1ccc3cf4c06096fd10608741d2634d`. The Apple compiler was `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. The seeded Linux compiler was `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`. The x86 compact compiler was `11e3f2ee36e08c833eeae7c7ddcf0e53e1f5c87990a408c24db4d4b0b136b334`. Both Linux builds had no interpreter or dynamic segment. The stock x86 control was 4137754 bytes and matched the compact executable on the five [differential cases](../../../scripts/routes.sh).

The pinned Omega MCP compiler checked the assembled Arm Linux unit. The request omitted standalone notes, blank lines and leading spaces to fit the input bound. Direct compilation of the unmodified assembly and the shortened source produced identical bytes before the network binding, SHA-256 `0b4d1a15ef972b2a011b96131f175d389d0c39655286bb2acb0ccc3e3d9a7c00`. The MCP result matched that digest and the compiler pin.

## What the checks establish

The [Studio guide](../../STUDIO.md) describes the test run, the API and the limits of the browser path. The built-in `oi-tiny-1` model has synthetic weights. The checks establish placement, arithmetic and control flow for this probe. They do not measure language quality.

* The application and each ordered subset passed `omega-inspector scan --strict`. The scanner counts at most 256 functions at once. The subset checks covered 861 Mac functions and 875 Linux functions.
* The [Studio proof](../../../proofs/studio.evp) has 12 theorems about request admission, advancing a position and applying a click to the displayed profile and hold state. The native Evidentia OMEV02 kernel replayed 28 declarations without axioms. Root `cf01a9711ac9dbb30d09c1be2638794fc2dc7802a1d78bc98b2023e5c1d9b82f`. The false proof returned 76 and a corrupt copy returned 74. These predicates assume accurate inputs. The graph cannot establish the behavior of the parser, OS callbacks or sensors.
* For a fixed vector the [score test](../../../tests/studio_score.om) changed each of 1,024 bits in the 32 binary32 scores. The output guard rejected every change, including a change outside the winning score. The negative control on a non-winning lane returned 61.
* A Mac status item received two AppKit actions. The first created a local hold and the second released it. The Linux StatusNotifier tests registered an item on a private session bus, read its properties and exercised activation. This did not involve a Linux desktop shell.
* The [HTTP checks](../../../tests/studio.sh) exercised real loopback requests, both reply formats, a role chunk, 12 single-token deltas, completion, usage and the terminal event. Output lengths 1, 12 and 32 round-tripped through the browser. Negative cases included ambiguous framing, unsupported options, a disallowed origin, an expired browser grant, a changed profile, duplicate placement and sensitive sample text.
* Pool creation, membership, invitations, four policy changes, pause, resume and revocation used disposable profiles. The [split test](../../../tests/studio_split.sh) changed placement in another tab and got 409 for the stale form. A missing worker returned 503. A metered pool refused the direct unpaid route. One signed contribution appeared with one credit and one replay. Truncating a copy hid balances and restoring it reproduced the original page.
* A second Activity check opened a copy of the M4 journal. The two earners had two and one available credits after four settlements. The CLI and Studio agreed. An incomplete eighth record hid the balances. The restored page matched after removing the per-session form grants.

## Browser and artwork

The AIEN scene test checked 16 vertices, 32 edges, four axes and 96 projected frames including loop closure and viewport bounds. The AienOS brand checker reported zero failures and zero warnings on the served assets and test pages. The static audit found no external references. On a fresh Chrome load, the sign-in page initiated four subrequests, all on IPv4 loopback. They fetched `/tokens.css`, `/studio.css`, `/aienos-mark-white.svg` and `/stone.webp`. Chrome's own background requests were excluded by initiator. The startup key did not appear in the form or result page.

The owner and worker display used the local execution mode and the worker's authenticated declaration. The simulated Xe2 SPIR-V path was labeled as simulation. Exact output on this input cannot identify the processor physically used by a remote operator.

## Physical split

The requester was the Mac with tile 0. It ran layers 0, 1 and 3. The Spark worker authenticated with its enrolled key at epoch 2 and ran layer 2 using tile 1 in host mode. Both computers used the generated NEON kernels. Traffic stayed on the private LAN. Use [the two-machine instructions](../../STUDIO.md#give-a-worker-one-layer) with a fresh worker for each request.

The browser test logged in with a disposable session on port 18184, parsed the issued form grant and placement, then submitted `Hello` for 12 tokens. The API test used a separate process and sent the same text through `POST /v1/chat/completions` with `stream` true. Both recorded `local/0-1 peer/2 local/3` with starting token 24. The worker log in each case covered positions 0 through 11. The first remote stage round trip took 11,774,333 ns for the form and 11,564,208 ns for the API. These are single observations. The page reported 105 ms for the run. The API returned its terminal event.

```text
t9 t13 t18 t13 t24 t9 t13 t24 t9 t13 t24 t9
```

The same line with one trailing LF had SHA-256 `5d6e591d94e4ac9615bec1e92cb491d0085d83b0cc0c68831b3af30095e9d217` for both replies. The independent scalar comparison covered 32 scores at each of 12 positions before emission.

## A worker stops during a request

For each of two 64-position requests the operator test issued `pause node` on Spark after observing position 4. The browser kept a seven-token prefix and warned about the interruption. It showed no exactness badge for a completed run. The worker reported position 7, reason 6 and exit 76. Its local yield took 49,745 ns. The API kept a six-token prefix and reported `interrupted` with neither a completion marker nor `[DONE]`. That worker yielded at position 6 after 70,417 ns. The controls verified both prefixes against the reference and resumed the worker. These are worker-local intervals. Tokens already in flight can arrive after the pause command.

An earlier development rehearsal at `518648c` hit the Mac GPU load guard twice. It passed in isolation once the load subsided. The final transport check with the real monitor enabled passed. No GPU computation is inferred from a sensor reading.

## Scope and acceptance

The 17 Mac, 17 Grace and 18 emulated x86 stage runs passed. Drake accepted the automated evidence in place of the hands-on Studio check on 2026-12-17 UTC. Manual UI verification by Drake remains `NOT_RUN`. The Mac and Spark Grace CPUs ran the physical split. The Pi was offline. Physical Intel Arc and AMD execution are `NOT_RUN`. The GB10 was unavailable for this test. This milestone used the deterministic four-layer probe. Real model weights belong to M6.
