# Pool membership and stage transport

All integers are unsigned little-endian. Keys and digests are raw bytes. Byte counts are exact. Unknown bits, truncation, trailing bytes, noncanonical ordering, and duplicate keys within a list are errors. The registry identifies the membership protocol as `OMPL01-POOL-V1`. Its six-byte wire prefix is included in every signed message.

## OMPL01

| Field in order | Bytes | Validation |
|---|---:|---|
| Magic | 6 | ASCII OMPL01 |
| Epoch | 8 | Genesis 1, then exactly one step at a time, no wrap |
| Pool identity | 32 | Root Ed25519 public key, fixed after joining |
| Policy | 8 | Known bits only, firewall required |
| Co-admins | 2 + 32 per entry | Count followed by at most eight active member keys |
| Members | 2 + 40 per entry | Count followed by public key and eight-byte role |
| Revocations | 2 + 32 per entry | Count followed by every revoked key |
| Parent | 32 | Zero at genesis, then SHA-256 of the complete prior record including its signature |
| Issuer | 32 | Root or co-admin from the accepted parent |
| Signature | 64 | Ed25519 over all preceding bytes including the issuer |

A record occupies 188 to 65,536 bytes. The parser checks counts and lengths before indexing the arrays. Each list is sorted by increasing unsigned key bytes. The root is implicit and cannot occur in a list. Revocations are cumulative and disjoint from membership. Removing a member requires recording the key as revoked. A co-admin cannot change the co-admin list or pool policy. This check always uses the prior list, so adding a key to the packet being signed cannot give it authority.

Roles 0, 1, and 2 mean client, idle contributor, and always ready. Enrollment role 3 adds a co-admin, defaulting a new member to client. A role permits work subject to local consent. It cannot turn on a device.

Policy bits 0 and 6 together encode membership. Neither set means invitation, bit 0 means approval, bit 6 means open, and both set is invalid. All changes still require a valid signed update. Bit 1 enables metering, bit 2 requests spot checks, bit 3 allows public overflow, bit 4 requires onion routing, and bit 5 enables the mandatory firewall. The default value is 36. These bits express requirements. A peer that cannot honor a requirement must refuse the route.

## Invitation and updates

An invitation is ASCII `oi-pool://` followed by lowercase hex of the recipient public key, a root signature, and the exact signed record. The root signs the literal URI prefix followed by the raw recipient key and SHA-256 of the record. The signature pins a complete snapshot even if a delegate issued that record. Only the named member can accept it using the corresponding local identity. The command line accepts one final line feed.

The owner and recipient must compare the pool identity over a trusted channel. A first invite establishes a checkpoint. It cannot prove that a later checkpoint does not exist. An offline participant learns about revocation only when a newer authenticated record arrives. A root or a delegate can sign competing siblings. A device accepts one successor, rejects the other, and never resolves a fork by silently skipping epochs. This is a single-writer protocol with explicit coordination between writers.

Store profiles in a private directory. The program creates a raw 32-byte seed and sequential records with exclusive creation and owner-only permissions. It verifies from the first slot at startup and rejects an incomplete record. Local deletion of the tail, substitution of the entire directory, physical compromise, and concurrent tampering by the same OS user are outside the trust model. Back up the directory securely. The imported Ed25519 implementation is variable-time. Its side-channel behavior has not been audited.

## Public data boundary

Before public tokenization, check explicit local opt-in, fresh consent, overflow permission for custom pools, and the mandatory filter. Refuse empty or overlong text, known secret formats, personal paths, and requests for authority. Recheck percent-decoded and zero-width-stripped forms until stable. On refusal, withhold the entire prompt. The preview accepts up to 512 bytes and sends no network traffic. Pattern screening cannot detect every private fact, identifier, or encoding. Peers processing activations may infer information about the prompt.

Malformed records or bad trust return 61. Policy refusals return 65. Replayed, stale, or skipped epochs return 74. Missing profiles return 66 and storage failures return 73. No accepted update may overwrite a prior slot.

## OMPP01

The receiver constructs the expected 100-byte header from the local job. It does not choose a shape, certificate, range or model from an incoming frame. The first request on a fresh local worker establishes its 16-byte session. The two private streams determine direction.

| Offset | Bytes | Meaning |
|---:|---:|---|
| 0 | 6 | ASCII `OMPP01` |
| 6 | 16 | Opaque session ID |
| 22 | 4 | Zero-based next token position |
| 26 | 32 | SHA-256 of the pinned model identity |
| 58 | 2 | First layer |
| 60 | 2 | Exclusive limit, strictly greater than first |
| 62 | 2 | 1 for binary32, 2 for bfloat16 or 3 for binary16 |
| 64 | 4 | Width in elements from 1 through 8192 |
| 68 | 32 | SHA-256 of the expected worker's raw OM3C01 bytes |
| 100 | width × element size | Finite activation values, little endian |
| After values | 32 | SHA-256 of ASCII `OMPP01-STAGE-V1`, the complete header and the exact activation bytes, concatenated without separators |

Covering the whole header binds the model, type, shape and certificate as well as placement and position. Use round-to-nearest, ties-to-even for the narrow encodings. Refuse a conversion that produces an infinity or NaN. The reference pipeline uses binary32 throughout and each message is 196 bytes. Validate exact length, digest and fixed fields before deciding whether to return 77 for a position mismatch. Other invalid frames return 61. A failed decode leaves the output unchanged.

For the four-layer model the identifier hashes the ASCII architecture string in `src/pipeline/tiny.om`, the 32 raw bytes of the tile semantic ID and four raw file digests in layer order. A file digest covers the SafeTensors header and payload. A worker loads only the half-open interval it was assigned. It accepts one sequential stream, advances the layer counters only on a successful computation and discards the session on an error. It cannot authenticate a second peer over a shared pipe.

A digest alone cannot authenticate the sender. Anyone who changes a tensor can also hash it. For the four-layer local pipeline with `--audit`, the coordinator compares every returned bit to a separate scalar execution with its own cache. A different certificate always fails the local contract. A remote worker could copy a known certificate, so neither a certificate nor a successful numerical audit proves physical execution.

### Trained story sessions

[Stories260K](STORIES.md) uses the same header. Its identity hashes the exact ASCII dialect string in [channel.om](../src/llama/channel.om) followed by the 64 lowercase hex characters for the checkpoint digest and then the 64 for the tokenizer digest. Both are pinned in [model.lock](../model.lock). The format is binary32, the width is 64 and the maximum exclusive layer limit is 5. The inner frame occupies 388 bytes. An OMTN01 data record occupies 428 bytes before any outer relay framing.

The negotiated session and worker certificate must match. The record sequence is the position plus one. The worker checks the interval, counters and cache state locally. A byte-identical retransmission of the last accepted datagram can receive the cached protected response. The requester's optional audit computes an independent local activation for each remote interval and compares all 64 words. A valid envelope alone carries no assertion of correct computation. The [transport](TRANSPORT.md) still requires local authorization and the same accepted epoch.
