# Open Intelligence

Run a five-layer Llama model on this computer. You can give a layer to a second computer later. This alpha uses a small story model so you can check every score yourself. It can repeat words or produce nonsense. Keep sensitive material out of the test.

## Try it

Extract the archive in your own private folder. Open a terminal inside the extracted folder. Check the files, then start Studio.

```sh
shasum -a 256 -c CHECKSUMS.txt
./open-intelligence studio --stories model
```

On Linux you can use `sha256sum -c CHECKSUMS.txt`. On Apple Silicon this build has an ad hoc signature and has no Apple notarization. Follow your Mac's software policy if it blocks the executable.

1. Open [Studio](http://127.0.0.1:18180/). Enter the first line from the terminal as the session key. Keep it private. It grants control of Studio until the process exits.
2. Leave “Once upon a time” in the box and click **Write**. The opening appears in italics. **Continue** submits the combined text again when it fits.
3. Try **Pools** when you have another computer ready. To close Studio, press Control-C in the terminal.

The model files are already here. The default run needs no internet connection. Keep the executable in the same working directory when reopening profiles. Store your keys and signed updates privately. Never upload the folder after creating a pool.

## Try the same model in the terminal

```sh
./open-intelligence stories verify model
printf 'Once upon a time' | ./open-intelligence stories run model 44
```

The terminal prints the continuation and a short report. The second command uses all five layers here. For an independent score comparison, a smaller worker download or a split between two computers, follow the [model guide](https://github.com/drakestapleton/open-intelligence/blob/v0.2.0-alpha/docs/STORIES.md).

## Share what you know

Offer a note, or one entry from your Cortex, to the people in your private pool. Everything stays on your computer until you offer it. Sharing starts off and is for adults. Run `./open-intelligence help` for the commands, or read [Share knowledge](https://github.com/drakestapleton/open-intelligence/blob/v0.2.0-alpha/docs/SHARING.md).

## Which executable to use

Use `open-intelligence` on every platform. Arm versions run the tile compiler's NEON kernel. The x86 version runs the scalar reference. No standard build opens a GPU.

The Arc kit also includes `open-intelligence-opencl` and the compiled SPIR-V programs. Physical Intel Arc B580, B60 and AMD RDNA4 tests are marked `NOT_RUN`. The separate GB10 kit is `BLOCKED_HARDWARE` on the tested Spark and needs a compatible, authorized driver environment. Read the [device test](https://github.com/drakestapleton/open-intelligence/blob/v0.2.0-alpha/docs/STORIES.md#device-test) before running an optional executable.

## Credits

Drake Stapleton and AIEN contributors. See `LICENSE` and `NOTICE`. The [Stories260K weights and tokenizer](https://huggingface.co/karpathy/tinyllamas/tree/0bd21da7698eaf29a0d7de3992de8a46ef624add/stories260K) are by Andrej Karpathy, distributed under MIT. This package rearranges the weights into six SafeTensors files. See `LICENSE-TINYLLAMAS` and `model.lock`.
