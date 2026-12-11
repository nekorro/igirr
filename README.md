# igirr

Inspired by [Retrarr](https://github.com/whill121980/retrarr), igirr is a lightweight Bash alternative that runs on MiSTer with the tools already on the system. No Python or extra packages to install.

Browse Archive.org game collections and download the games you pick. igirr’s main feature is **DAT filtering**: open a `.dat` file to show only the games on that list. Use a [ready-made filter](filters/) or make your own with [Igir](https://igir.io/) on your computer.

## Install with MiSTer Downloader

1. Save [`downloader_igirr.ini`](https://raw.githubusercontent.com/nekorro/igirr/main/install/downloader_igirr.ini) to the root of your MiSTer SD card (`/media/fat/`).
2. Run **Scripts → Update** or **Update All**.
3. Open **Scripts → igirr**.

Keep the `.ini` file on the card to get igirr updates the next time you run Downloader.

## Install by hand

1. Unzip the [download](https://github.com/nekorro/igirr/archive/refs/heads/main.zip). Rename the extracted `igirr-main` folder to `igirr` and copy it into `Scripts` on your SD card.
2. Copy `Scripts/igirr/install/igirr.sh` up to `Scripts/igirr.sh`. Then open **Scripts → igirr**.

To update a manual install, copy the new files over the old ones. Leave `Scripts/.config/igirr/` alone so you keep your settings.

If you installed this project under its previous name (`igirrr`), replace `downloader_igirrr.ini` with `downloader_igirr.ini` before running Update. Existing settings are reused if the new settings folder does not exist.

## Pick some games

Open a system under **Consoles** or **Computers**. Use **Search** to find a game, Space to mark it, and **Download** when you’re ready. The selection count includes games hidden by search or a DAT filter. Use **Search** or **Download** to save fresh marks before pressing **Filter**. **Select/Clear all** selects every matching game if nothing is marked, or clears the entire selection otherwise. The download screen shows batch progress, how much of the current file has arrived, and its download speed. To change where games go, highlight the system and choose **Target folder**.

If a collection asks you to sign in, go to **Settings → Archive.org credentials**. igirr remembers your session, not your password. Sign in again when it expires, or use **Forget Archive.org session** to remove it. The saved session is on the SD card, so forget it before sharing the card.

## Use a DAT filter

- **Use a ready-made filter.** Open a system, press **Filter**, and pick its `.dat` from `Scripts/igirr/filters/` (for example, `NES.dat`). These filters aim for one version per game, preferring USA, then World, Japan, and Europe.
- **Make your own.** Use a tool like [Igir](https://igir.io/) on your computer to prepare a DAT with the versions you want. Copy the file to your MiSTer and open it with **Filter** the same way. You don't need Igir on the MiSTer.
