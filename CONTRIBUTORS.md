# Contributors

Drake Stapleton defined the project, the product decisions, the contributor protections and the role of the Omega tile compiler. He chose the AIEN network page and its tesseract for Studio, and set the contributor battery cutoff at 20%.

The cryptographic modules under `src/vendor/net` come from the Omega Droid Net contributors. The firewall under `src/vendor/humanity` comes from the Omega Open Humanity contributors. Source revisions are in [omc.lock](omc.lock). Original file notices apply. Local adaptations split a SHA-512 expression for the pinned compiler's register budget and align firewall scan bounds with the accepted input size.

The compiler, chip data, NVRM and OpenCL interfaces, simulators, math routines and proof primitives derive from the Omega and Evidentia projects. The work also draws on Telepathy, ResIR, Zero-IP, SI-2, Bazinga, Omega Halo, Omega Droid Net, Omega Mesh, Omega Watt, Omega Exit and the seeded NG AArch64 compiler. The original authors retain credit for those projects and the upstream validation corpus. [The pipeline guide](docs/PIPELINE.md), the [transport guide](docs/TRANSPORT.md) and [Studio credits](docs/STUDIO.md#credits) identify sources and local changes.

Andrej Karpathy published [TinyLlamas](https://huggingface.co/karpathy/tinyllamas), trained on TinyStories, and the independent [llama2.c](https://github.com/karpathy/llama2.c) reference decoder. See [the upstream license](LICENSE-TINYLLAMAS). The release contains the rearranged weights and tokenizer. The reference implementation is used outside the product for comparison.

Work in this repository is signed: Atlas, at the direction of Drake Stapleton.
