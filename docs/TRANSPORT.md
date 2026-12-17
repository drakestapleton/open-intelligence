# Running a pool across machines

Use disposable keys in a private directory. The examples send synthetic data only. The coordinator executes layers 0, 1 and 3 of the built-in model. The contributor loads layer 2. The coordinator also loads the reference shard for independent replay. Each input position produces 128 bytes of little-endian FP32 logits on standard output. Progress goes to standard error.

For a trained Llama split use the [Stories commands](STORIES.md#hand-off-layer-2). They use the same signed membership and protected routes. Each interval has its own worker and cache. A warm standby follows every input position from the beginning.

## Two computers on a LAN

Install a native build on each machine. Use the [invitation example](../README.md#invite-a-computer) with separate profiles on each machine. The owner profile here is `family`, the contributor profile is `laptop`. Set `OWNER` and `WORKER` to the two public keys returned by `key PROFILE`. Set `ENDPOINT` to the contributor's actual IPv4 address and UDP port, for example `192.168.1.20:8850`. Use a trusted channel to exchange these values.

On the contributor, run one worker for one request.

```sh
./open-intelligence worker laptop "$OWNER" "$ENDPOINT"
```

On the owner, discover the named worker and run 12 steps from token 3.

```sh
./open-intelligence discover family "$WORKER" "$ENDPOINT"
./open-intelligence mesh family "$WORKER" "$ENDPOINT" 12 3 >split
./open-intelligence logits builtin 12 3 --reference >local
cmp local split
```

The two directions need UDP connectivity. For a fixed pair append the client endpoint to `worker` and append `--bind CLIENT_IP:PORT` to `mesh`. The peer can send its own reachability probe. Discovery is directed. Nothing is broadcast, and no pool member is found by scanning addresses. The profile adapts Telepathy's UDP and 96-byte frame convention. Memory-access commands are unavailable.

Start a fresh worker for each subsequent request. `tunnel` omits discovery. `auto` times four local layer executions, four independent replays and the encrypted OPEN round trip before sending a token. The cost test adapts the SI-2 mesh router and memo profitability rule. It compares local time to the round trip plus replay with a 25 percent margin, rounding each sample up to microseconds. Missing or implausible measurements keep the job local. This is a screening heuristic. Queue delay, remote computation and a larger activation can make an accepted route slower. A small fixture will usually stay local. Use `mesh` to request a split explicitly.

For a hot standby, start a second contributor with its own key. Add `SECOND_KEY SECOND_ENDPOINT` after `12 3`. The second worker runs the same prefix so its KV state is already current. The client compares the two vectors and independently replays layer 2. A timeout can promote the second participant. An authenticated mismatch aborts. The timeout for a normal stage is 480 ms and the promotion limit is 1,500 ms. `mesh-paced` deliberately adds a delay for the dropout test. It is excluded from throughput measurements.

## Rendezvous and relay

Use an operator-controlled broker with its own identity. Give it only the client and worker public keys. Distribute its public key and reachable endpoint out of band. Set `LOCAL` on each participant to its own nonzero bind address and port.

```sh
# Broker
./open-intelligence broker rendezvous "$OWNER" "$WORKER" "$BROKER_EP"
# Worker
./open-intelligence worker laptop "$OWNER" "$LOCAL" --via "$BROKER_KEY" "$BROKER_EP"
# Coordinator
./open-intelligence wan family "$WORKER" "$BROKER_EP" 12 3 --via "$BROKER_KEY" "$LOCAL" >result
```

Each participant signs a challenge and echoes its observed endpoint from the same socket. The broker pins both identities, both endpoints and one random pair ticket. It can introduce the endpoints for simultaneous UDP sends. If the authenticated direct probe times out, the client tries the relay with the same peer. Only the broker can specify `--relay-only`. This is a private inference profile (0x81) using the OMBG slot layout. It does not redefine the Genesis registry entry, implement a general STUN service or promise traversal of arbitrary NATs.

The broker forwards at most 1,024 inner records per side. `--capture` is an explicit test option that writes forwarded packets with two-byte length prefixes. Treat captures as private. The broker sees endpoints, public handshake keys, packet sizes and timing. The acceptance test regenerates the token sequence, activations and logits independently, searches every offset and injects a clear vector to test the detector. An absence of those patterns in a capture is a bounded observation.

## Optional private route

The owner can change the default policy from 36 to 52 with `policy family 52`. Distribute the signed update to every participant. This enables the onion requirement while preserving the other default bits. Preserve any other chosen flags when editing a nondefault pool. Ordinary direct, discovery and broker commands refuse this mode. To switch back, distribute another signed epoch. Public overflow remains a separate consent decision.

Use four distinct active members in the same pool. The two relays and the worker must have contributor roles. Each runs `onion-card PROFILE` once to export a signed Ed25519 and X25519 public key pair. Bind each card to the intended participant by comparing the first 64 hex characters with its enrolled public key. Exchange only public cards, keys and endpoints. Use a fixed route from the coordinator through A and B to the worker, with the reverse order for replies.

```sh
# Relay A
./open-intelligence onion-hop a "$A_EP" "$CLIENT_EP" "$OWNER" "$B_EP" "$B_KEY" 60
# Relay B
./open-intelligence onion-hop b "$B_EP" "$A_EP" "$A_KEY" "$WORKER_EP" "$WORKER" 60
# Worker
./open-intelligence onion-worker laptop "$OWNER" "$WORKER_EP" "$B_EP" "$B_CARD" "$A_CARD" "$OWNER_CARD"
# Coordinator
./open-intelligence onion family "$WORKER" "$CLIENT_EP" "$A_EP" "$A_CARD" "$B_CARD" "$WORKER_CARD" 12 3 >result
```

One process serves one circuit. Each relay only forwards between the two pinned neighbors, checks the authenticated next destination and retains a 64-entry replay window. Handshakes use two numbered fragments, a digest and the signed 1,400-byte OMZ1 client and server records. The adapter derives keys from ML-KEM-768 and X25519, checks the transcript and peer identity and uses separate directional traffic material. Every subsequent stage record travels inside a fresh three-hop cell. The private path allows 10 seconds for the hybrid exchange and 4.5 seconds per record. Automatic standby promotion applies to the direct and broker routes.

The relays still see their adjacent endpoints and timing. Reusing infrastructure or running both relays on one host reduces separation. An authorized worker sees the layer input in memory. No route proves secrecy from that worker. Signing uses the existing variable-time Omega implementation. No independent cryptographic audit, anonymity guarantee, post-quantum identity claim or protection from a compromised host is implied.

## What authorizes the work

A worker validates its local OMPL01 chain, the participant roles and the route chosen locally. The bit intersection is adapted from ResIR's `cg_verify_budgets` and `cg_verify_edge_caps`. Administration alone grants no compute right. The client and worker sign fresh OMTN01 hellos, authenticate the transcript, bind the encrypted OPEN to the digest of the entire signed manifest and exchange a fresh request ID and the selected Tile certificate digest. Different heads fail closed. Unmetered test sessions refuse pools that require accounting.

AEAD records use separate keys per direction and a bounded sequence number. Retries reuse the exact inner ciphertext. A worker may resend a saved reply to an exact duplicate. It cannot advance twice. Changed or malformed packets cannot advance the position. Any new local epoch slot, including a torn write, ends the grant. Participants must deliver updates to the other hosts. An offline node cannot learn of a revocation until it receives it. Reconnection validates the new history. KV arrays are request-local and cleared at reset. No prompt, activation or KV cache is sent to a shared memo store.

`pool-seal PROFILE` writes a 104-byte checkpoint signed by the owner. Its body is the little-endian eight-byte epoch and SHA-256 of the complete signed manifest, followed by the detached signature under the domain `Open Intelligence OMPL01 checkpoint v1`. `verify-seal PROFILE` reads it on standard input, verifies against the locally pinned owner and requires an exact current head. Sharing it reveals the epoch and a linkable digest. There is no automatic import or fallback to a remote root.

A private [Bazinga](https://interplane.io/drakestapleton/bazinga) side store can carry these checkpoints. Pin the genesis first and verify the store and the checkpoint separately. Divergence requires a decision by the operator. A log grant cannot add a pool participant, change policy, create credits or settle a spend. `tests/checkpoint.sh` accepts `BAZINGA=/absolute/path/to/checkout` with a native `bin/zinga`. It uses disposable roots and the upstream test OMRC fixture only for the isolated transport test. A real admission needs its own applicable evidence.

## Source and verification

[omc.lock](../omc.lock) names the upstream commits. `compiler/network.om` binds a hash-pinned socket slot in a seeded executable. The pinned [x86 patch](../compiler/x86-call.patch) compacts ordinary Linux calls. It reads arguments directly from the caller's frame into the 18 outgoing slots, preserving aliases and both words of each slice. It checks 416 bytes before moving the stack pointer, including the 144-byte argument area, return address, saved frame pointer and 256-byte base frame. The callee checks additional spill space. Short displacements and zero-extending 32-bit immediates save code space where the value fits. The build verifies the original, the patched source and the self-rebuilt compiler. `OI_X86_EMITTER=stock` selects the original for differential checks. All compiler changes stay within this repository.

The Zero-IP adapter retains the SHA-3, ML-KEM and SHA-256 units, divides long handshake and routing functions into smaller seeded units, binds the existing in-process signing, entropy and key agreement functions, and narrows the accepted cell types and lengths. The five selected NIST examples and the test driver are from the pinned Omega `om/tls/test/mlkem` tree. See the [NIST notice](../tests/vectors/NIST.NOTICE). The ChaCha and X25519 implementations come from Omega Droid Net.

Run `scripts/gate_all.sh TARGET`. For bounded CPU windows run `1`, `2`, `3-units`, `3-transport`, `3-private` and, on x86 Linux, `3-stock` as separate second arguments in the same build directory. Supply `EV` for independent native proof replay. The transport graph proves rejection of an absent guard, single advancement for a duplicate and substitutivity of an independently checked standby under a deterministic continuation. The executable tests cover how `nrReceive`, `ncCurrent`, `nrStage` and `nrRouted` establish those premises. The graph does not prove the runtime, cryptography, network delivery or timing.
