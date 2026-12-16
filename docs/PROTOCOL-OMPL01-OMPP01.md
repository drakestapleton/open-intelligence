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

The pipeline activation format is reserved as `OMPP01-STAGE-V1`. Its required bindings are the model, session, token position, layer interval, tensor layout, compiled Omega certificate, and exact activation bytes. A digest alone cannot authenticate a peer. The stage implementation and independent checks follow in the next milestone.
