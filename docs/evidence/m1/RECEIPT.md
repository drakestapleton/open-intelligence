# M1. Signed pools and local disclosure

On 2026-12-16 Codex tested clean implementation `296d473d4056d56dc56e753a57cac76acb591272` and the same Git archive on Spark. The source checksum file at that commit has SHA-256 `825af32b0b19e3c6551d94efc96456a2aa6ce8af0bb8ae5c14157e303726c9bd`. Only disposable identities and synthetic prompts were used.

## Reproduction

Run each `scripts/gate_all.sh TARGET` with a 60 second limit and 10 second kill grace. The macOS compiler was `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. Both Linux targets used `34d611ca0415eab1728d3234911d90e74af17ba9ab0c581d559f48274d7ca6d3`. The independent Omega compiler service matched both the pinned compiler and Arm Linux executable. All three test processes returned zero.

| Target | Execution | Bytes | Executable SHA-256 |
|---|---|---:|---|
| a64macos | PASS on Apple Silicon, ad hoc signed | 133232 | `71c422bff06d66ddd9a0ed4756f3e6445fda5819c745e5c2d87921ec51429393` |
| a64linux | PASS on Spark CPU, static ELF | 90880 | `c7d4e47e29a8d54c83484ee351d56a77456b07bf4e19a0228af277031c60ec34` |
| x86linux | PASS under qemu-x86_64, static ELF | 575417 | `81cef83149edbb261c5c3c1806ad79d4c6fb9f2ebd52f3ce75dc5bf3414d6173` |

The assembled sources in the same order hashed to `a4ecfce8a672cde89e654f74c3a0d3a22961207cad71a628cc966a8bc17e9cd1`, `6226c73a41bb4a64fb7c2cc2151986a2680ccc30e8b98a635f374c4b6d8fb70e`, and `87f030576c5b35c7da79be1db4920476b53b77f7a1a7cba94006958de23a5642`. The strict inspector returned CLEAN on the six assembled programs. The application scan still reported heuristic counters for register pressure, eager bounds and XOR guards. No unbounded loop, spill, cycle, register overflow, or syntax failure was reported.

## Observations

```text
RFC8032 verify=1 flipped=0 identity=0 sha256=ok
firewall consent=ok overflow=opt-in redactions=5 long-token=ok
OMPL01 epoch=3 active=2 revoked=1 coadmin=1 signature=61 rollback=74 unauthorized=61
oi-pool:// root endorsement=ok target mismatch=61 altered=61
OMPL01 prior authority, fork, root, skip, tombstone, roles, counts, length, epoch ceiling PASS
M1 CLI PASS joined=3 active=2 revoked=1 co-admin=1 rollback=74 revoked=65 public=opt-in torn=61
```

The CLI test runs each action in a fresh process. It compares the entire accepted epoch across active devices, damages one local record, and tests explicit opt-in, missing consent, and whole-prompt redaction. The pool starts with public overflow disabled.

`scripts/check_proof.sh native` verified `two_epoch_steps` and `safe_signing_length` with no axioms. The broken certificate returned 76. The native kernel SHA-256 was `0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8` and the verified certificate SHA-256 was `18c69c73a1f82c18665dcf0e820f24a1b640639bfcfc71079e39ce45d15c1d59`. Independent Lean checks accepted six abstract theorems in `proofs/Pool.lean`. Five used no axioms. The wire size bound used propext and Quot.sound. The deliberately broken private route failed. These results cover model properties. They do not establish cryptographic implementation correctness, disk rollback protection or instantaneous revocation on a disconnected device.

Lean audit from the source and the six `#print axioms` results

```text
sorry_count=0
native_decide_count=0
axioms=[propext, Quot.sound]
negative control PoolBroken.lean.fail rejected at line 4
```

Physical GPUs and remote inference were outside this gate. No hardware qualification or production privacy guarantee is implied.
