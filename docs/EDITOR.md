# Use Open Intelligence in an editor

`open-intelligence acp` lets an editor talk to the local story model through the [Agent Client Protocol](https://agentclientprotocol.com). Type an opening in the editor's agent panel and the model continues it. The model runs on your computer and this command opens no network connection.

This is the same tiny model that Studio uses. It writes children's stories. It cannot answer questions, read your project or change files.

## Set it up in Zed

Open Agent Settings, choose **External Agents**, then **Add Custom Agent**. Zed opens your settings file. Use the full paths of the program and the `model` folder from the download.

```json
{
  "agent_servers": {
    "Open Intelligence": {
      "type": "custom",
      "command": "/full/path/open-intelligence",
      "args": ["acp", "/full/path/model"],
      "env": {}
    }
  }
}
```

Start a new thread with Open Intelligence and send `Once upon a time`. Add a number from 1 through 512 after the model folder to change how many tokens it may write. The default is 128.

Other editors that support version 1 of the protocol use the same command. We tested the command with scripted messages. A run inside an editor is `NOT_RUN`.

## What to expect

* Each message starts a new story. The model does not see earlier messages.
* A message can be up to 512 bytes. A longer message gets an explanation and nothing is cut off without notice. The opening and the new text together must also fit the model's 512 positions.
* The [local privacy filter](STUDIO.md) checks each message first. It refuses text that looks like a key, a token or a private path. A linked file arrives as its name and address, so a link into your home folder is refused too. The filter cannot identify every secret.
* **Stop** ends the story within about one token.
* Images, audio and pasted file contents are refused. The model reads only text.

## Check it

`tests/acp.sh PROGRAM MODEL_FOLDER` compares editor turns with the same openings in the terminal and tests cancellation, privacy and length limits. `scripts/gate_all.sh TARGET 6-acp` runs it on a fresh build. The message handling comes from [omega-mv](https://github.com/drakestapleton/omega-mv) `protocol/acp/acp.om`, where its own test sends damaged and hostile messages.
