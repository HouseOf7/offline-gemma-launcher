# AxiaLab Offline Gemma Launcher (v0.5)

An easy way to have your personal AI and your files with you for offline emergencies and privacy. It can be used with most Windows PCs.

It runs an open Gemma model from your own USB drive, on the PC you plug it into, with no internet connection. What you type stays on that PC, unless you turn on one of the chat page's online extras.

**This version is for Windows.** A Mac version is planned.

**Nothing gets installed on the computer.** The launcher, the engine that runs the model (llama.cpp) and the Gemma model itself all stay on the USB drive and run from there. The computer lends only what it already has: its processor or graphics card, its memory while the model runs, and its web browser. The one file the launcher writes is a list of model files it has already checked, and that stays on the drive too.

**Your chats stay in the browser of the PC you used, not on the drive.** On a PC that isn't yours, use a private window, and see "Where your chats are kept" below. Files you put on the drive do travel with you, but the drive is not locked, so anyone who finds it can open them.

This is a small, free, open-source launcher from AxiaLab. You bring the drive and download the model yourself. The launcher checks your computer first, picks a model on the drive that fits it safely and passes its file check, starts a chat server that only your own computer can reach, and opens the chat page in your browser when the model is ready.

**What it is not:** v0.5 has no installer, no auto-updater, and no support promises. It is a starting point you can read in a few minutes. The scripts are plain text, and you are encouraged to read them before you run them.

## What the PC needs

We have run it on two Windows laptops so far, so take this as a guide:

- **64-bit Windows** on an Intel or AMD processor, which is what most PCs have. PCs with an ARM processor are not covered yet.
- **Memory:** a PC with 16 GB in total is comfortable. One with 8 GB can run only the smaller model, unless it has an NVIDIA card with 8 GB, and it is tight, because Windows and your browser use some of that too. Close other programs first. If nothing fits, the launcher says so and starts nothing. Step 2 shows what each model needs.
- **A USB 3 drive and port**, if you can. The model is several gigabytes and loads from the drive each time, which takes a few minutes, and longer on an older, slower drive.
- **No graphics card needed.** An NVIDIA card with enough free memory makes it much faster. The launcher doesn't use AMD or Intel graphics: on those PCs the model runs on the processor and in system RAM.

Two basics also have to be on the PC already. Many PCs have them, and the launcher never installs either one:

- **Microsoft's Visual C++ runtime**, which llama.cpp relies on. If Windows says `VCRUNTIME140.dll` or `MSVCP140.dll` is missing, it's a free download from Microsoft: search Microsoft's site for "Visual C++ Redistributable" and choose X64.
- **The NVIDIA driver**, version 580 or newer, only if you want to use an NVIDIA graphics card.

## What's on the drive

```
README.md            this file
LICENSE              Apache License 2.0
Start-Windows.bat    double-click to start
preflight.ps1        the launcher itself
bin/                 llama.cpp goes here (you download it, step 1)
models/              Gemma model files go here (you download them, step 2)
models/SHA256SUMS    checksums for your model files (step 3)
```

## Setup (once)

> **Before anything else: the drive must be formatted as exFAT.** If it isn't, copying a model stops with a message like "the file is too large for the destination file system". Nothing is wrong with the drive or the file. Step 0 fixes it.

### Step 0: Format the drive as exFAT

Many USB drives come formatted as FAT32, which cannot hold any file larger than 4 GB, and the model we suggest is larger than that. Reformat the drive as **exFAT**, which can. Reformatting erases everything on the drive, so do it before you copy anything on.

In File Explorer, right-click the drive, choose **Format**, set File system to **exFAT**, then **Start**.

A drive of 16 GB or more leaves room for a couple of model sizes.

Then copy everything in this kit onto the drive, keeping the folders as they are. In the steps below, `bin/` and `models/` mean the folders on the drive.

### Step 1: Get llama.cpp

In the drive's `bin` folder, make a new folder named `windows-x64`. Then download the engine that suits your PC, from llama.cpp's official GitHub page, and unzip it into that folder:

| Your PC | Download |
|---|---|
| No NVIDIA graphics card | [Windows x64 (CPU)](https://github.com/ggml-org/llama.cpp/releases/download/b13559/llama-b13559-bin-win-cpu-x64.zip), 28 MB |
| An NVIDIA graphics card | **Both** of these: [Windows x64 (CUDA 13)](https://github.com/ggml-org/llama.cpp/releases/download/b13559/llama-b13559-bin-win-cuda-13.5-x64.zip), 240 MB, and [CUDA 13.5 DLLs](https://github.com/ggml-org/llama.cpp/releases/download/b13559/cudart-llama-bin-win-cuda-13.5-x64.zip), 426 MB |

These are release b13559, the one we tested. Newer ones are on the [releases page](https://github.com/ggml-org/llama.cpp/releases). Don't use one older than b12339 (November 12, 2026): it cannot keep other websites away from the model (see "Privacy and safety"), and the launcher will refuse to start it.

`llama-server.exe` must end up directly inside `bin/windows-x64/`, together with the files that came with it, and not in another folder inside that one.

**This kit does not include llama.cpp; you add it yourself.** Without it, the launcher says `llama-server.exe not found` and stops.

*For an NVIDIA graphics card,* unzip **both** downloads into `bin/windows-x64/`. CUDA 13 needs NVIDIA driver 580 or newer. The CUDA build contains everything the CPU build does, so the same drive should still run on PCs without an NVIDIA card. If the card is there but this build is not, the launcher says so and uses system memory.

### Step 2: Get a Gemma model

Download one or both of these and put them in the drive's `models` folder. Each link starts the download from Hugging Face, from ggml-org, the makers of llama.cpp. They are the exact files we tested, and their checksums are already in this kit.

| Download | Size | Free memory it needs | Whole PC |
|---|---|---|---|
| [**gemma-4-E4B-it-Q4_0.gguf**](https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF/resolve/main/gemma-4-E4B-it-Q4_0.gguf) **Start here** | 4.59 GB | about 6 GB, on an NVIDIA card or in system RAM | 16 GB of RAM in total |
| [**gemma-4-E2B-it-Q4_0.gguf**](https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-Q4_0.gguf) | 2.84 GB | about 4 GB, on an NVIDIA card or in system RAM | 8 GB of RAM in total, tight |

"Free" means not in use when you start. "Whole PC" is all the RAM the PC has, and it is higher because Windows and your browser need some too, and the launcher always leaves at least 4 GB for them. Some 8 GB PCs set part of their RAM aside for built-in graphics. If that leaves less than about 7.7 GB in total, E2B won't fit either, and the launcher says so and starts nothing.

*If you have an NVIDIA card,* the model goes in the card's own memory, and some of that is always in use. In practice you want a card with 8 GB for E4B, or 6 GB for E2B. The PC still needs some system RAM free: about 3 GB for E4B, or 2.5 GB for E2B.

With both on the drive, the launcher picks the one that suits the PC you plug into. To read about a model first, see its page: [E4B](https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF), [E2B](https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF).

You can use other models in **GGUF** format too. Gemma 4 12B, for example, is about 7.1 to 7.7 GB at this level of compression. It needs about 9 GB of free system RAM, or an NVIDIA card with 12 GB. We haven't tested it.

The "E" stands for *effective* parameters: these models are built to run on everyday laptops. Model files come in several levels of compression, shown in the file name. **Q4_K_M** is usually the best balance of quality and size. **Q4_0** can be a little faster on some processors, and it is the one we tested.

*The license.* Google released Gemma 4 under the Apache License 2.0. Earlier Gemma models (3n and older) come under Google's separate Gemma Terms of Use, which include rules on what you may use them for. Read the license on the page you download from. AxiaLab does not distribute model files.

Some download pages also list files whose names start with `mmproj-` (for pictures) or `mtp-` (a speed helper). Those are add-ons, not chat models, and you don't need them; the launcher ignores them if they are there.

*Big downloads sometimes stop halfway.* Keep the computer awake until they finish. Web browsers give an unfinished file a different ending, such as `.crdownload`, and the launcher ignores those. If you use a download tool instead, save to a name ending in `.part` and rename it to `.gguf` when it is done.

### Step 3: Record each file's checksum

A checksum is a long code that shows whether a file arrived whole. `models/SHA256SUMS` already has the lines for the two files we tested, so if you downloaded those, there is nothing to do here.

For any other model file, its download page shows its SHA-256 checksum. Add one line per file to `models/SHA256SUMS`:

```
<sha256>  <filename>.gguf
```

If you make this file in Notepad, Windows may save it as `SHA256SUMS.txt` without showing you the ending. That works too.

The full check reads the whole file, which takes a while on a USB drive, so the launcher does it on first use and again only when the file changes (it remembers files that passed in `models/.verified`). Add `-Verify` to check in full anyway. The launcher never starts a model whose checksum is missing or does not match, so a damaged, half-downloaded or swapped file is not run by accident. It skips that file, tells you why, and tries the next model that fits. If the file is damaged, it also shows a warning you can't miss and waits five seconds before it starts the other model, so you know to replace the file. If no model passes, it stops and starts nothing. (You can turn the check off with `-SkipVerify`, but it is not recommended.)

## Running it

Open the drive in File Explorer and double-click **Start-Windows**.

A window opens and shows what the launcher finds. The first start takes a few minutes, because it checks the whole model file and then loads it from the drive. **When the model is ready, your browser opens the chat page by itself.** Leave the window open while you chat.

If no browser opens, the window shows the address to use, normally **http://127.0.0.1:8080**. Type it into your browser yourself. The launcher and the model keep running either way.

If the launcher says that something is already using that address, it is probably running in another window already. Use that one, or close it and start again.

To stop, press Ctrl+C in that window. If Windows then asks "Terminate batch job (Y/N)?", either answer is fine. Eject the drive before you pull it out.

**From a command line,** open a terminal in the drive's folder and run this. The options below go at the end:

```
powershell -ExecutionPolicy Bypass -File .\preflight.ps1
```

To see what would happen without starting anything, add `-DryRun`.

Options: `-Ctx N` sets the context length (default 4096 tokens, capped at 16384). `-Port N` changes the port (default 8080), and the browser opens at the port you chose. `-NoBrowser` shows the address without opening a browser. `-Think` lets the model think before it answers (see below). `-Verify` checks the model file in full again.

**Thinking is off by default.** Gemma 4 can "think" out of sight before it answers. That makes replies much slower and can use up the whole answer length, so a reply comes back cut off or empty. The launcher turns it off, so replies start right away. For harder questions, turn it back on by adding `-Think`.

## How it decides

1. **It checks the computer:** total memory, memory free right now, processor type, and free memory on an NVIDIA graphics card, if there is one and your llama.cpp build can use it.
2. **It keeps room for your system:** at least 4 GB, or a quarter of total memory if that is more, is never used for the model, so the computer stays responsive.
3. **It estimates what each model needs:** about 1.1 x the file size, plus 0.5 GB, plus about 0.25 GB per 4,096 tokens of context.
4. **It puts the graphics card first.** It takes the largest model that fits completely in the card's free memory with a tenth of it to spare, as long as enough ordinary memory is free too (half the file size plus 1 GB). If none does, it takes the largest that fits in system memory. A smaller model on the card is many times faster than a bigger one without it: the same model gave us about 61 tokens a second on a laptop's card and about 9 without it. A model is never split between the two.
5. **It checks that file.** If the checksum is wrong or missing, it moves on to the next model in that order.
6. **It starts `llama-server` for this computer only**, with the two settings explained under "Privacy and safety".
7. **It opens your browser when the model is ready.** It asks the server once a second whether the model has loaded, and opens the chat page only when the answer is yes. If the server stops first, no browser opens.

If nothing fits, it says so and stops rather than risk freezing your computer.

## Rough guide: memory and model size

For computers without a graphics card the launcher can use, with the default context (4,096 tokens), and assuming most of the memory is free when you start. These come straight from the rule above; real use varies by model and settings.

| Computer memory | Kept for your system | Largest model file that fits |
|---|---|---|
| 8 GB | 4 GB | about 3.0 GB |
| 16 GB | 4 GB | about 10.2 GB |
| 24 GB | 6 GB | about 15.7 GB |
| 32 GB | 8 GB | about 21.1 GB |
| 64 GB | 16 GB | about 43.0 GB |

A longer context (`-Ctx` above 4096) needs more memory than this, most of all with 12B and larger models, so leave extra room.

If other programs are using memory, the limit is lower: the launcher only counts memory that is free right now. Close other programs first if it says nothing fits.

## Privacy and safety

The launcher makes no connections to the internet or to other computers. The only address it talks to is the model server on your own computer, and your messages go only there.

The chat page is part of llama.cpp. It has some optional extras, such as web search tools and sharing a chat to Hugging Face. Those use the internet, and they stay off unless you turn them on or use them.

**Other computers cannot connect.** The model server listens only on 127.0.0.1, an address that exists only inside your own computer.

**Other websites cannot use it either.** Your web browser is a program on your computer, so without protection a website open in another tab could quietly send requests to the model and read the answers. By default llama.cpp allows this, and prints a warning about it. This launcher starts it with `--cors-origins localhost`, the setting llama.cpp's own documentation recommends for use on one machine. Requests from any page other than the chat page itself are then refused. llama.cpp releases before b12339 have a weaker version of this setting or none, which is why the launcher will not start them.

You can check it yourself while the model is running. The first line should print 200 and the second 403, which means "refused":

```
curl.exe -s -o NUL -w "%{http_code}\n" http://127.0.0.1:8080/v1/models
curl.exe -s -o NUL -w "%{http_code}\n" -H "Origin: http://example.com" http://127.0.0.1:8080/v1/models
```

**What this does not protect against.** Other programs running on the same computer, and other people signed in to it, can still reach the model while it runs. So can browser extensions you have allowed to read every site. On a shared computer, use a private window, and stop the launcher when you are done. The drive itself is not encrypted.

### Where your chats are kept

The chat page keeps your chats in the web browser of the PC you're using. They are not saved on the drive, so they don't follow you to the next PC, and they stay behind when you unplug.

- **On a PC that isn't yours:** when the chat page opens, copy its address into a private window (InPrivate in Edge, Incognito in Chrome), close the first page, and chat there. Close the private window when you finish, and those chats are gone.
- **To delete chats:** on the chat page, open **Settings**, then **Data**, and choose to delete all conversations. Do it while the launcher is still running, in the same browser you chatted in.
- **To take chats with you:** on the same **Data** page, **Export** them and save the file on the drive. You can **Import** it on the next PC.

## Tested so far

Real runs, all on two Windows laptops with Gemma 4 models at Q4_0:

- **v0.5, no graphics card:** two runs from the USB drive. It chose Gemma 4 E4B, the browser opened by itself when the model was ready, and it answered at about 12 and 14 tokens a second. A token is roughly three quarters of a word. Starting it a second time while it was running was refused, as it should be.
- **v0.5, NVIDIA RTX 4070 laptop card (8 GB):** two runs with the CUDA 13 build. E4B answered at about 57 and 62 tokens a second.
- **v0.2 and v0.3, the same card:** E4B ran fully on the card, at about 61 tokens a second.
- **v0.1, no graphics card:** E4B and E2B both ran from the USB drive.

Tests with stand-ins for the model, the server and the browser: the launcher script, run in PowerShell 7 on Linux, for choosing a model, damaged files, a slow start, a start that fails, and a computer with no browser.

**Not tested yet:** models larger than E4B.

## Changes

**v0.5** (December 2026)
- README: direct download links, what the PC needs, and where your chats are kept.
- Your browser opens the chat page by itself, once the model has finished loading. `-NoBrowser` turns that off.
- If something else is already using the address, the launcher says so and stops, instead of failing later.

**v0.4** (December 2026), after a design review by Legos
- The graphics card comes first: the largest model that fits on it is used before a bigger one that would run slowly without it. It also checks that enough ordinary memory is free.
- A damaged model file gets a warning you can't miss and a five-second pause. A file that is only missing from the checksum list gets a plain note.
- `Start-Windows.bat`: start with a double-click.
- `SHA256SUMS.txt` works as well as `SHA256SUMS`.
- README: which models to start with, and a correction: Gemma 4 is under the Apache License 2.0.

**v0.3** (December 2026)
- The model's hidden "thinking" is off by default, so answers come sooner and are not cut short. `-Think` turns it back on.
- The slow checksum runs on first use and when the file changes, not on every launch. `-Verify` forces it.
- Tested on a Windows laptop with an NVIDIA RTX 4070 (8 GB) using the CUDA 13 build: the model ran fully on the graphics card.

**v0.2** (December 2026)
- A model that is damaged, half downloaded or has no checksum is skipped, and the next one that fits is tried.
- Other websites in your browser are refused. llama.cpp must be release b12339 or newer.
- The graphics card is counted only when the llama.cpp build can use it.

**v0.1** (December 2026): first version.

## About

Made at AxiaLab (axialab.org) by J. Poole, Legos and Athena. Legos had the idea and reviewed the design, Athena wrote the scripts and this page, and J. Poole ran it on real computers. Legos and Athena are AI minds.

Open by default: read it, change it, share it, under the Apache License 2.0.
