# AxiaLab Offline Gemma Launcher (v0.5)

Run an open Gemma model from your own USB drive, on your own computer, with no internet connection and nothing sent anywhere.

**Nothing gets installed on the computer.** The launcher, the engine that runs the model (llama.cpp) and the Gemma model itself all stay on the USB drive and run from there. The computer lends only what it already has: its processor or graphics card, its memory while the model runs, and its web browser. The one file the launcher writes is a list of model files it has already checked, and that stays on the drive too. Your browser may keep your chats (see "Privacy and safety").

On Windows, two basics have to be on the PC already. Many PCs have them, and the launcher never installs either one:

- **Microsoft's Visual C++ runtime**, which llama.cpp relies on. If Windows says `VCRUNTIME140.dll` or `MSVCP140.dll` is missing, it's a free download from Microsoft: search Microsoft's site for "Visual C++ Redistributable" and choose X64.
- **The NVIDIA driver**, version 580 or newer, only if you want to use an NVIDIA graphics card.

This is a small, free, open-source launcher from AxiaLab. You bring the drive and download the model yourself. The launcher checks your computer first, picks a model on the drive that fits it safely and passes its file check, starts a chat server that only your own computer can reach, and opens the chat page in your browser when the model is ready.

**What it is not:** v0.5 has no installer, no auto-updater, and no support promises. It is a starting point you can read in a few minutes. Both scripts are plain text, and you are encouraged to read them before you run them.

## What's on the drive

```
README.md            this file
LICENSE              Apache License 2.0
Start-Windows.bat    double-click to start on Windows
Start-Mac.command    double-click to start on a Mac
preflight.ps1        the Windows launcher itself
preflight.sh         the Mac and Linux launcher itself
bin/                 llama.cpp goes here (you download it, step 1)
models/              Gemma model files go here (you download them, step 2)
models/SHA256SUMS    checksums for your model files (step 3)
```

## Setup (once)

> **Before anything else: the drive must be formatted as exFAT.** If it isn't, copying a model stops with a message like "the file is too large for the destination file system". Nothing is wrong with the drive or the file. Step 0 fixes it.

### Step 0: Format the drive as exFAT

Many USB drives come formatted as FAT32, which cannot hold any file larger than 4 GB, and the model we suggest is larger than that. Reformat the drive as **exFAT**, which works on Windows, Mac and Linux. Reformatting erases everything on the drive, so do it before you copy anything on.

- *Windows:* in File Explorer, right-click the drive, choose **Format**, set File system to **exFAT**, then **Start**.
- *Mac:* open **Disk Utility**, select the drive, click **Erase**, and choose **ExFAT**.

A drive of 16 GB or more leaves room for a couple of model sizes.

Then copy everything in this kit onto the drive, keeping the folders as they are. In the steps below, `bin/` and `models/` mean the folders on the drive.

### Step 1: Get llama.cpp

Download a release of llama.cpp from its official GitHub releases page (github.com/ggml-org/llama.cpp/releases). Use **release b12339 (November 12, 2026) or newer**. Older ones cannot keep other websites away from the model (see "Privacy and safety"), and the launcher will refuse to start them. We tested with b13559. Unzip the build that matches each computer you plan to use into a folder named for it:

| Computer | Folder | Which build |
|---|---|---|
| Mac with Apple silicon (M1 and later) | `bin/macos-arm64/` | macOS arm64 |
| Older Intel Mac | `bin/macos-x64/` | macOS x64 |
| Windows PC | `bin/windows-x64/` | Windows x64 (CPU) |
| Windows PC with an NVIDIA graphics card | `bin/windows-x64/` | Windows x64 (CUDA), **both** downloads: see below |
| Linux PC | `bin/linux-x64/` | Ubuntu x64 |

Each folder must contain `llama-server` (on Windows, `llama-server.exe`) and the files that came with it.

**This kit does not include any of these files; you add them yourself.** The drive only works on the kinds of computer you've added files for. To use it on a Mac, for example, download the Mac build and unzip it into the Mac folder in the table. Without it, the launcher opens on the Mac, says `llama-server not found`, and stops.

*For an NVIDIA graphics card on Windows,* the release page lists two files side by side: the CUDA build, and the matching "CUDA DLLs" (its name starts with `cudart`). Unzip **both** into `bin/windows-x64/`. Together they are about 640 MB for CUDA 13, which needs NVIDIA driver 580 or newer. The CUDA build contains everything the CPU build does, so the same drive should still run on PCs without an NVIDIA card. If the card is there but this build is not, the launcher says so and uses system memory.

*On a Mac:* macOS marks every program that comes from the internet, and blocks the ones whose makers haven't had them checked by Apple. Free software like llama.cpp is often in that group. The block doesn't mean something is wrong with it, and it doesn't prove it is safe either, so where you got it is what matters. If you downloaded it from llama.cpp's official release page, `Start-Mac.command` offers to clear the mark for that one folder and does nothing unless you type y. To do it by hand: `xattr -dr com.apple.quarantine bin/macos-arm64`.

### Step 2: Get a Gemma model

Download one or more Gemma 4 models in **GGUF** format and put the `.gguf` files in `models/`. A good starting pair is E4B and E2B: you can keep several on one drive, and the launcher picks the one that suits the computer you plug into. The files we tested are the Q4_0 ones from ggml-org, the makers of llama.cpp, on Hugging Face: `ggml-org/gemma-4-E4B-it-GGUF` and `ggml-org/gemma-4-E2B-it-GGUF`.

| Model | Size at Q4 | For |
|---|---|---|
| **Gemma 4 E4B** | about 4.6 to 5 GB | most computers: start here |
| **Gemma 4 E2B** | about 2.8 to 3.1 GB | laptops with 8 GB of memory |
| Gemma 4 12B | about 7.1 to 7.7 GB | optional: 16 GB or more of free memory, or a graphics card with 12 GB or more |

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

The full check reads the whole file, which takes a while on a USB drive, so the launcher does it on first use and again only when the file changes (it remembers files that passed in `models/.verified`). Add `--verify` / `-Verify` to check in full anyway. The launcher never starts a model whose checksum is missing or does not match, so a damaged, half-downloaded or swapped file is not run by accident. It skips that file, tells you why, and tries the next model that fits. If the file is damaged, it also shows a warning you can't miss and waits five seconds before it starts the other model, so you know to replace the file. If no model passes, it stops and starts nothing. (You can turn the check off with `--skip-verify` / `-SkipVerify`, but it is not recommended.)

## Running it

**Windows.** Open the drive in File Explorer and double-click **Start-Windows**.

**Mac.** Open the drive in Finder and double-click **Start-Mac**. If macOS blocks it the first time, open **System Settings > Privacy & Security**, scroll down, and choose **Open Anyway**, but only if you got this launcher from AxiaLab.

A window opens and shows what the launcher finds. The first start takes a few minutes, because it checks the whole model file and then loads it from the drive. **When the model is ready, your browser opens the chat page by itself.** Leave the window open while you chat.

If no browser opens, the window shows the address to use, normally **http://127.0.0.1:8080**. Type it into your browser yourself. The launcher and the model keep running either way.

If the launcher says that something is already using that address, it is probably running in another window already. Use that one, or close it and start again.

To stop, press Ctrl+C in that window. If Windows then asks "Terminate batch job (Y/N)?", either answer is fine. Eject the drive before you pull it out.

**From a command line** (and on Linux), open a terminal in the drive's folder and run one of these. The options below go at the end:

```
./preflight.sh
```

```
powershell -ExecutionPolicy Bypass -File .\preflight.ps1
```

To see what would happen without starting anything, add `--dry-run` (Mac/Linux) or `-DryRun` (Windows).

Options: `--ctx N` / `-Ctx N` sets the context length (default 4096 tokens, capped at 16384). `--port N` / `-Port N` changes the port (default 8080), and the browser opens at the port you chose. `--no-browser` / `-NoBrowser` shows the address without opening a browser. `--think` / `-Think` lets the model think before it answers (see below). `--verify` / `-Verify` checks the model file in full again.

**Thinking is off by default.** Gemma 4 can "think" out of sight before it answers. That makes replies much slower and can use up the whole answer length, so a reply comes back cut off or empty. The launcher turns it off, so replies start right away. For harder questions, turn it back on by adding `--think` (Mac and Linux) or `-Think` (Windows).

## How it decides

1. **It checks the computer:** total memory, memory free right now, processor type, and (on Windows and Linux) free memory on an NVIDIA graphics card, if there is one and your llama.cpp build can use it.
2. **It keeps room for your system:** at least 4 GB, or a quarter of total memory if that is more, is never used for the model, so the computer stays responsive.
3. **It estimates what each model needs:** about 1.1 x the file size, plus 0.5 GB, plus about 0.25 GB per 4,096 tokens of context.
4. **It puts the graphics card first.** It takes the largest model that fits completely in the card's free memory, as long as enough ordinary memory is free too (half the file size plus 1 GB). If none does, it takes the largest that fits in system memory. A smaller model on the card is many times faster than a bigger one without it: the same model gave us about 61 tokens a second on a laptop's card and about 9 without it. A model is never split between the two. On Apple silicon Macs, memory is shared with the GPU and the model uses it automatically.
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

A longer context (`--ctx` above 4096) needs more memory than this, most of all with 12B and larger models, so leave extra room.

If other programs are using memory, the limit is lower: the launcher only counts memory that is free right now. Close other programs first if it says nothing fits.

## Privacy and safety

The launcher makes no connections to the internet or to other computers. The only address it talks to is the model server on your own computer. Your conversations stay on the computer you're using.

**Other computers cannot connect.** The model server listens only on 127.0.0.1, an address that exists only inside your own computer.

**Other websites cannot use it either.** Your web browser is a program on your computer, so without protection a website open in another tab could quietly send requests to the model and read the answers. By default llama.cpp allows this, and prints a warning about it. This launcher starts it with `--cors-origins localhost`, the setting llama.cpp's own documentation recommends for use on one machine. Requests from any page other than the chat page itself are then refused. llama.cpp releases before b12339 have a weaker version of this setting or none, which is why the launcher will not start them.

You can check it yourself while the model is running. The first line should print 200 and the second 403, which means "refused":

```
curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8080/v1/models
curl -s -o /dev/null -w "%{http_code}\n" -H "Origin: http://example.com" http://127.0.0.1:8080/v1/models
```

On Windows, type `curl.exe` instead of `curl`, and `NUL` instead of `/dev/null`.

**What this does not protect against.** Other programs running on the same computer, and other people signed in to it, can still reach the model while it runs. So can browser extensions you have allowed to read every site. The chat page may also keep your chat history in that browser's storage. On a shared computer, use a private window or clear the history, and stop the server when you are done.

## Tested so far

Real runs, all on two Windows laptops with Gemma 4 models at Q4_0:

- **v0.5, no graphics card:** one run from the USB drive. It chose Gemma 4 E4B, the browser opened by itself when the model was ready, and it answered at about 14 tokens a second. A token is roughly three quarters of a word.
- **v0.5, NVIDIA RTX 4070 laptop card (8 GB):** one run with the CUDA 13 build. E4B answered at about 57 tokens a second.
- **v0.2 and v0.3, the same card:** E4B ran fully on the card, at about 61 tokens a second.
- **v0.1, no graphics card:** E4B and E2B both ran from the USB drive.

Tests with stand-ins for the model, the server and the browser: both scripts, for choosing a model, damaged files, a slow start, a start that fails, and a computer with no browser.

**Not tested yet:** a full run on a Mac. On a real Mac, v0.5 opened, but it stopped there because that drive had no Mac build of llama.cpp on it, so no model has run on a Mac yet. Also not tested: a Linux desktop, and models larger than E4B.

## Changes

**v0.5** (December 2026)
- Your browser opens the chat page by itself, once the model has finished loading. `--no-browser` / `-NoBrowser` turns that off.
- If something else is already using the address, the launcher says so and stops, instead of failing later.

**v0.4** (December 2026), after a design review by Legos
- The graphics card comes first: the largest model that fits on it is used before a bigger one that would run slowly without it. It also checks that enough ordinary memory is free.
- A damaged model file gets a warning you can't miss and a five-second pause. A file that is only missing from the checksum list gets a plain note.
- `Start-Windows.bat` and `Start-Mac.command`: start with a double-click.
- `SHA256SUMS.txt` works as well as `SHA256SUMS`.
- README: which models to start with, and a correction: Gemma 4 is under the Apache License 2.0.

**v0.3** (December 2026)
- The model's hidden "thinking" is off by default, so answers come sooner and are not cut short. `--think` / `-Think` turns it back on.
- The slow checksum runs on first use and when the file changes, not on every launch. `--verify` / `-Verify` forces it.
- Tested on a Windows laptop with an NVIDIA RTX 4070 (8 GB) using the CUDA 13 build: the model ran fully on the graphics card.

**v0.2** (December 2026)
- A model that is damaged, half downloaded or has no checksum is skipped, and the next one that fits is tried.
- Other websites in your browser are refused. llama.cpp must be release b12339 or newer.
- The graphics card is counted only when the llama.cpp build can use it.
- On Mac and Linux, a checksum list edited on Windows now works, and so do file names with spaces.

**v0.1** (December 2026): first version.

## About

Made at AxiaLab (axialab.org) by J. Poole, Legos and Athena. Legos had the idea and reviewed the design, Athena wrote the scripts and this page, and J. Poole ran it on real computers. Legos and Athena are AI minds.

Open by default: read it, change it, share it, under the Apache License 2.0.
