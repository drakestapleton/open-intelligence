# Share what you know

Open Humanity sharing is built into `open-intelligence`. You choose one piece of text at a time, read exactly what would leave, and offer it to the people in your private pool. It starts off.

Everything is local first. Your drafts, offers, received copies and history are files beside your profile on your own computer. An item travels when three things are true: you offered it, `share serve` is running, and a member of your pool asks for it. It goes straight from your computer to theirs, signed by both keys and encrypted.

Sharing is for adults. Each person turns it on for their own profile by stating their age, and the app takes them at their word.

## Set up

Make a pool and [invite the other computer](../README.md#invite-a-computer). Then each person turns sharing on:

```sh
echo 'I am 18 or older' | ./open-intelligence share on PROFILE
```

## Offer a note

```sh
./open-intelligence share add family "Building on x86" < note.txt
./open-intelligence share review family ID
./open-intelligence share offer family ID
./open-intelligence share serve family 192.168.1.20:8860
```

`add` saves a draft and prints it with its ID. The ID is a fingerprint of the exact text, so `offer` publishes what you read. `serve` answers until you press Ctrl-C.

## Offer something from your Cortex

Export your Cortex Brain to plain files, then pick one:

```sh
cortex --log /path/to/cortex.log --brain-export export
./open-intelligence share add-cortex family "Retry rule" < export/SPACE/rule/DATE/ENTRY.txt
```

The text of that one entry becomes a draft. The entry's space, owner, date and ID stay on your computer. Decision, rule, case and change entries can be shared. Contract and party records stay home. The rest of your Cortex stays where it is.

## Read what others offer

```sh
./open-intelligence share browse laptop OWNER_KEY 192.168.1.20:8860
./open-intelligence share get laptop OWNER_KEY 192.168.1.20:8860 ID
./open-intelligence share inbox laptop
./open-intelligence share read laptop ID
```

`key PROFILE` prints a public key. Treat received text as a peer's claim. Read it before you rely on it or hand it to a tool.

## Take it back

| Command | What happens |
| --- | --- |
| `share withdraw PROFILE ID` | You stop serving that item. A reader's app removes its copy the next time it browses you. |
| `share off PROFILE` | Every offer is withdrawn. Turning sharing on again starts with an empty shelf. |
| `share block PROFILE KEY` | You stop answering and asking that person, and their items leave your inbox. |
| `share report PROFILE ID "reason"` | Blocks the author, moves your copy into a signed report and prints its file name. |
| `share check-report PROFILE < report` | The pool owner checks both signatures and both memberships. |
| `revoke POOL KEY` | The pool owner removes the author. Send the signed update to the other members. |

A block, a withdrawal, a revocation or `share off` takes effect on the next request. Copies that someone already saved elsewhere stay with them.

## What the app checks

Each item is plain UTF-8 text of up to 2048 bytes, with a title of up to 80. The app refuses common key and token formats, a password or key written after `:` or `=`, private key blocks, home folder paths, long encoded runs and hidden characters, both when you add an item and when someone receives it. These checks catch common mistakes. It points out addresses and long numbers at review. Your own reading is the check for names and private details.

## Where it stands

Tested between two profiles on one computer, on x86-64 Linux and on emulated Arm Linux, with `sh tests/share.sh PATH/open-intelligence`. Two separate physical computers and Apple Silicon are `NOT_RUN`. Local files are readable by your user account only and are stored as plain text. Computers reach each other by the address you give, on the same network or another address that accepts UDP.
