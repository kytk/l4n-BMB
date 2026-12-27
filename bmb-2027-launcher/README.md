# BMB Lin4Neuro launcher

Launchers that hide the `docker` command line from participants who process
Brain/MINDS Beyond data with `kytk/l4n-bmb` (HCP Pipelines on Lin4Neuro).
Adapted from the ABiS launcher (`~/Dropbox/dev/docker-abis-2027/abis-2027-launcher`);
the design is the same, the differences are:

- image `kytk/l4n-bmb:latest` (not a fixed tag), container name `bmb`,
  `--shm-size 4g`;
- **GPU and CPU versions** of the start script on Windows and Linux
  (macOS: CPU only);
- distributed from our own web site, not from GitHub Releases: the archives
  are built with `make_release.sh` (macOS or Linux) and uploaded by hand to
  `RELEASE_URL` in `release_common.sh`. There is no publish script.

`bmb-2027-launcher-windows/` and `bmb-2027-launcher-macos/` are double-click
launchers with dialogs; `bmb-2027-launcher-linux/` is the same set for a
terminal (no GUI: questions are y/N, the share folder is typed or given as an
argument). `2_Use_Terminal` opens a shell in the running container for
command-line work, on all three platforms. A further step changes Docker's resources from a script, which
works differently on each platform: `4_Configure_WSL` on Windows,
`4_Configure_Docker` on macOS (none on Linux, where Docker uses the host's
memory directly).

| Script | When | What it does |
|---|---|---|
| `0_Check_Environment` | before first use | Writes `bmb_check_result.txt`: OS, RAM, disk, Docker VM memory/CPU/disk, whether the image is present, and (Windows/Linux) the NVIDIA GPU, driver and whether a container can use it. Starts Docker if the engine is down (the dialog only has OK), because none of the Docker figures can be measured without it. Participants send this file if something is wrong. |
| `1_Download_Image` | before first use, and to update | Confirms, then `docker pull` - **every time, also when the image is already there**. Compares the image ID before and after the pull to tell an update from a copy that was already current, and offers to delete the build it replaced. Before the pull it also offers to delete older builds that are still there (declined earlier). |
| `2_Start_Lin4Neuro_GPU` (Windows, Linux) | every session, with an NVIDIA GPU | Docker check -> image check -> **GPU check** -> share folder -> `docker run --rm --gpus all ...` -> wait for HEALTHCHECK -> open noVNC. |
| `2_Start_Lin4Neuro_CPU` (Windows, Linux), `2_Start_Lin4Neuro` (macOS) | every session, without a GPU | The same without the GPU options. |
| `2_Use_Terminal` | while Lin4Neuro is running, for command-line work | `docker exec -it -u brain -w /home/brain/share -e DISPLAY=:1 bmb tmux -u new-session -A -D -s bmb`. Opening it again returns to the same screen. Refuses (and points to `2_Start_Lin4Neuro_*`) if the container is not running. Windows: opens in Windows Terminal if installed. |
| `3_Stop_Lin4Neuro` | every session | `docker stop` (the container is removed by `--rm`), then offers to quit Docker Desktop. |
| `4_Configure_WSL` (Windows) | when `0_Check_Environment` says the memory is too small | Shows a fixed menu, one item per run: apply the recommended settings (memory, swap), choose the amount of memory, or restore the original settings. Edits `[wsl2]` in `%USERPROFILE%\.wslconfig` and restarts WSL. |
| `4_Configure_Docker` (macOS) | when `0_Check_Environment` says the memory is too small or Rosetta is off, or the share folder is on an exFAT drive | Shows a fixed menu, one item per run: apply the recommended settings (memory, swap, Rosetta), choose the amount of memory, turn on Rosetta (Apple Silicon), choose VirtioFS / gRPC FUSE, or restore the original settings. Docker Desktop's `settings-store.json` is edited and Docker Desktop restarted. |
| `9_Update_launcher` | when a new launcher is announced | Downloads the published archive, compares `VERSION.txt`, asks, and replaces the launcher files. Points to `1_Download_Image` if the image tag changed. |

What uses the GPU in the image: `bmb_20_diffusion.sh --gpu` (`eddy_cuda`),
cuDIMOT, and the FSL CUDA programs (`bedpostx_gpu`, `probtrackx2_gpu`, ...).
The GPU needs, on the host:

- **Windows:** the NVIDIA driver for Windows (R570 or later) and Docker
  Desktop with the WSL 2 backend. Nothing else (no toolkit).
- **Linux:** the NVIDIA driver (R570 or later) and the NVIDIA Container
  Toolkit, then `sudo nvidia-ctk runtime configure --runtime=docker` and
  `sudo systemctl restart docker`.

## Design decisions

- **Disposable containers.** `docker run --rm` every time, and the share folder
  is chosen on every start. Nothing is installed inside the container during
  the course, so there is no state worth keeping - and a changed drive letter
  or a moved folder can never break a stored container.
- **`kytk/l4n-bmb:latest`, not a fixed tag.** Unlike ABiS (`kytk/abis-2027:26.12`)
  the BMB image is followed as it is fixed. `1_Download_Image` is the only
  place that pulls, so a participant's environment changes only when they
  run it - never silently at `2_Start_Lin4Neuro_*`.
- **`1_Download_Image` always pulls.** The image behind `latest` is rebuilt,
  so "the image is here" does not mean "the image is current". The pull transfers only the layers that changed, and the
  image ID from before it is compared with the one after, which is how the
  script knows what to report - docker's own output is localised. Two
  consequences are handled there: a pull that fails while a usable copy is
  already present is reported as "could not check for updates", not as an
  error; and after a successful update the build that was replaced is still on
  disk, untagged, taking its full size, so the script offers to remove it
  (with `docker image rm`, no `-f`, which refuses while a container uses it).
  If that is declined, the next run offers it again before the pull. Only
  images without any tag are offered; one that was given a name is kept.
- **Whole-GB requirements are compared after rounding.** Docker reports the
  memory of its VM minus the VM's own overhead - 8 GB assigned arrives as
  7.9 GB - and Windows reports installed RAM minus what the hardware reserves.
  Comparing those figures directly told correctly configured machines to raise
  a setting that was already at 8 GB. The exact figure is still displayed.
- **Docker's memory on Windows is set in `.wslconfig`, by a script.** With the
  WSL 2 backend (the default, and the only one on Windows Home) Docker
  Desktop's Settings -> Resources has no memory slider: the engine runs in the
  WSL 2 utility VM, which is sized by the `[wsl2]` section of
  `%USERPROFILE%\.wslconfig` (defaults: memory 50 % of RAM, swap 25 %).
  `4_Configure_WSL` sets `memory` to half of the RAM under 16 GB (the default,
  so Windows stays usable), otherwise RAM - 8 GB up to 32 GB
  (8 -> 4, 12 -> 6, 16 -> 8, 32 -> 24, 40+ -> 32), and `swap` to at least
  8 GB; neither is lowered by this recommended set. Another amount of memory
  can be chosen from a list (from 16 GB of RAM, up to RAM - 4 GB). The menu
  is the same as in `4_Configure_Docker` below:
  - every other line of an existing file is kept, and the participant's file
    is copied to `.wslconfig.bmb-backup` once, before the first change;
  - a marker comment in `[wsl2]` records that the launcher changed it; "undo" in
    the menu restores the backup, or deletes the file if there was none;
  - the file is written as UTF-8 without BOM - PowerShell 5.1's `Out-File`
    would write UTF-16, which WSL cannot read;
  - the change needs `wsl --shutdown`, which also stops every other WSL
    distribution, so the script asks first, refuses while Lin4Neuro is
    running, quits Docker Desktop before the shutdown and restarts it after.
  With the Hyper-V backend (detected from the engine's kernel, `linuxkit`
  instead of `...-WSL2`) `.wslconfig` has no effect and the script points to
  Settings -> Resources -> Advanced instead.
- **Docker's resources on macOS are set in `settings-store.json`, by a
  script.** Docker Desktop for Mac has sliders for all of it, but walking
  participants through the settings screens is slower than a double-click.
  `4_Configure_Docker` edits
  `~/Library/Group Containers/group.com.docker/settings-store.json`
  (Docker Desktop 4.35+; key names checked on a real Mac on 2026-10-13):
  `MemoryMiB` = the same target as on Windows (or an amount
  chosen from a list, up to RAM - 4 GB from 16 GB of RAM), `SwapMiB` = 4096
  if smaller, and on Apple Silicon `UseVirtualizationFrameworkRosetta` =
  true - only when `UseVirtualizationFramework` is not false and Rosetta 2 is
  installed (`pgrep oahd`). `FileSharingTypeMac` = `grpcfuse` (default
  `virtiofs`; key checked on a real Mac on 2026-12-20) is a menu item of its
  own and not part of the recommended settings: it is for share folders on exFAT (on macOS 26.6 and
  later, VirtioFS cannot open an existing file on exFAT for writing -
  `docker-abis-2027/LOG.md` section 20); connected exFAT drives are named
  next to it. The menu is an AppleScript `choose from list` (single
  selection) that always shows the same items: one that is already set says
  so. `settings-store.json` is an internal
  file, not a documented interface, hence:
  - only those keys are touched; the JSON is edited with
    `lib/docker_settings.js` through `osascript -l JavaScript` (part of every
    macOS - no jq or python3 needed), which keeps every other key and writes
    atomically. The same file runs under Node.js for testing;
  - Docker Desktop is quit first (it keeps its settings in memory and writes
    them back on quit) and started again afterwards if it was running;
    refused while Lin4Neuro runs;
  - the original values of exactly the changed keys are saved to
    `~/.bmb-docker-settings` (the new file is moved into place only after
    the settings were written); a later change of the same key does not
    touch the saved value. "Undo" in the menu restores all of them at once
    and removes the file.
    Restoring the keys, rather than a copy of the whole file, keeps whatever
    Docker Desktop itself changed in the meantime.
  - after the restart the settings and the engine's memory are read back, and
    the participant is warned if Docker Desktop did not take the new values.
  The virtual disk size (`DiskSizeMiB`) is only reported, with advice to
  raise it in the GUI: shrinking it deletes every image, and whether an
  edited value is grown in place has not been tested.
- **`127.0.0.1:6801`,** not `0.0.0.0:6801`: the desktop has a published
  password, so it must not be reachable from the local network. The port is
  6801 because the ABiS launcher uses 6080, and both may run at the same time
  (inside the container noVNC still listens on 6080).
- **Docker Desktop is started by the scripts.** `0`, `1` and `2` launch it if
  the engine is not answering and poll `docker info` until it is (up to 180 s),
  instead of telling the participant to go and start it themselves. `3` does
  not - there is nothing to stop if Docker is down.
- **GPU and CPU versions are two start files, one image.** Windows and Linux
  have `2_Start_Lin4Neuro_GPU` and `2_Start_Lin4Neuro_CPU`; both call the same
  `start_lin4neuro` (`-Gpu` / `--gpu`), and the GPU version only adds
  `--gpus all -e NVIDIA_DRIVER_CAPABILITIES=compute,utility` (`utility` gives
  the container `nvidia-smi`, which FSL's `eddy` / `find_cuda_exe` need to
  pick the CUDA build). macOS has only `2_Start_Lin4Neuro` (CPU): there is no
  NVIDIA GPU on a Mac. Details:
  - before asking for the share folder, the GPU version runs
    `nvidia-smi -L` in a throw-away container of the image with the same
    options. This tests the whole chain (driver, NVIDIA Container Toolkit on
    Linux / WSL 2 backend on Windows, Docker); if it fails, the reason is
    explained and the participant may start the CPU version instead;
  - a running container is reused as before; if it was started in the other
    mode (`.HostConfig.DeviceRequests`), the participant is told how to switch
    (`3_Stop_Lin4Neuro`, then the other start file);
  - `0_Check_Environment` reports the GPU and driver, and whether a container
    can use it. No GPU is not a problem (the CPU version works everywhere);
    a GPU that cannot be used, or a driver older than R570 (cuDIMOT is built
    with CUDA 12.8), is a warning.
- **Waiting is done with the image's HEALTHCHECK** (`docker inspect
  --format '{{.State.Health.Status}}'`), which turns healthy only after the
  window manager is up *and* noVNC answers. No fixed sleep, no port guessing.
  The HEALTHCHECK is defined in the base image (`kytk/l4n-hcppipelines`,
  `~/Dropbox/dev/l4n-HCPpipelines/Dockerfile`); an `l4n-bmb` built on a base
  without it never becomes healthy, and every start times out.
- **`2_Use_Terminal` joins the running container, it never starts one.**
  `docker exec` into `bmb`, so the share folder, GPU mode and running jobs
  are those of the session that `2_Start_Lin4Neuro_*` created; starting a
  container from here would need the share-folder question as well.
  Details:
  - `-u brain`: the image's `startup.sh` runs as root and switches with
    `su - brain`, so the default user of `docker exec` is root;
  - tmux starts brain's shell as a login shell: `~/.profile` sources
    `~/.bashrc`, which sets up FreeSurfer / FSL / HCP Pipelines as in the
    desktop's terminal;
  - `-e DISPLAY=:1` (Xvfb in the base image's `supervisord.conf`): GUI
    programs started from the shell appear on the noVNC desktop;
  - **closing the window does not stop what runs in that shell**, and
    opening it again returns to the same screen: the shell runs in tmux
    (session `bmb`), whose server lives in the container. `-A` attaches if
    the session exists. `-D` detaches other clients: docker leaves the tmux
    client of a closed window running in the container. It also means that
    there is one terminal at a time - a second `2_Use_Terminal` takes the
    session over from the first window. More shells: `Ctrl+b c` in tmux, or
    the terminal on the desktop;
  - `nohup bash` would not do: `nohup` detaches stdin from the terminal and
    sends the output to `nohup.out`, so the shell ends at once;
  - tmux and `/etc/tmux.conf` (mouse scrolling, 50000 lines of history) are
    in the image since 2026-12-26 (`build/tmux/`). With an older image the
    launcher asks for `1_Download_Image`;
  - after the shell ends, the container state is checked, so that a
    `3_Stop_Lin4Neuro` from elsewhere is reported as such;
  - Windows: the `.bat` relaunches itself in Windows Terminal (`wt.exe`) when
    it is installed and `WT_SESSION` is unset (copy/paste, colours and
    resizing are better than in conhost); the `.ps1` sets the console to
    UTF-8 (`chcp 65001`, `[Console]::Output/InputEncoding`) before
    `docker exec`, because a Japanese console is on CP932 and the shell's
    output is UTF-8. A plain `exit` closes the window; a non-zero exit code
    or a stopped container pauses first.
- **Start and stop are separate files** so that "clicking it again" cannot
  stop a running session by accident.
- **English code, Japanese messages.** Comments, identifiers and file names
  are English (file names stay ASCII so that they survive zipping and copying
  between platforms); every message shown to a participant is Japanese.

### `9_Update_launcher`

Fetches the same archive as the `INSTALL_*.md` one-liner (`UPDATE_URL` in
`common.sh`, `$Script:UpdateUrl` in `common.ps1`), so nothing else has to be
published. `make_release.sh` stops if these URLs or the ones in `INSTALL_*.md`
do not match `RELEASE_URL`.

- It updates only if the published `version:` is **newer**. An archive
  replaced under the same version number is not picked up: give it a new one.
- It refuses to run without `VERSION.txt`, i.e. in this source folder.
- Nothing is changed until the archive has been downloaded, extracted and
  checked. `VERSION.txt` is copied last, so an interrupted update is repaired
  by running it again.
- `[0-9]_*` scripts and files in `lib/` that the new version no longer has are
  deleted; other files in the folder are kept.
- It replaces itself while running. `bash` and PowerShell have read the script
  by then, but `cmd.exe` reads a `.bat` line by line: `9_Update_launcher.bat`
  is therefore one `( ... exit /b )` block. Keep it that way.
- Launchers released before this script existed need the one-liner once more.

### Encoding rules - do not change these by accident

| File | Encoding | Why |
|---|---|---|
| `bmb-2027-launcher-windows/lib/*.ps1` | **UTF-8 with BOM** | Windows PowerShell 5.1 reads a BOM-less `.ps1` using the system ANSI code page (CP932 on a Japanese Windows) and would show mojibake. |
| `bmb-2027-launcher-windows/*.bat` | **Shift-JIS (CP932), CRLF** | `cmd.exe` renders console output in the OEM code page, which is 932 on a Japanese Windows. Same convention as `setup.bat` in this repository. |
| `bmb-2027-launcher-macos/**`, `bmb-2027-launcher-linux/**` | **UTF-8, no BOM** | Terminal.app and bash 3.2 are UTF-8; a BOM would be executed as part of the first line. |
| `bmb_check_result.txt` | UTF-8 (BOM on Windows) | Written by the check script; opens correctly in Notepad and in chat clients. |
| `bmb_image_history.txt` | ASCII | Written by `1_Download_Image`: IDs of the images it had before each pull. With the containerd image store a replaced build has neither tag nor repository name left, and this is the only way to offer it for removal later. Not in the archives. |

One section is deliberately **English**: `[WSL2]` in the environment check.
`wsl.exe` writes UTF-16LE and localises its labels, so on a Japanese Windows
that text arrives mis-decoded through the console code page. The section is
built from ASCII values only - version numbers matched by a regular
expression, and distribution names from `wsl -l -q` / `wsl -l --running -q`,
which print no header and no localised state column.

To edit a `.bat`, convert to UTF-8 first and convert back afterwards:
`nkf -w in.bat > tmp` ... `nkf -s -Lw tmp > out.bat`.

## Before distributing

1. The image must have the HEALTHCHECK (see "Design decisions"). Check with
   `docker image inspect kytk/l4n-bmb:latest --format '{{json .Config.Healthcheck}}'`
   - `null` means the base image is too old.
2. After pushing a rebuilt image, tell the participants to run
   `1_Download_Image` again. It is what picks up a rebuilt image;
   `2_Start_Lin4Neuro_*` deliberately never pulls.
3. Check the download size and time shown in the confirmation dialog
   (`ImageSizeText` / `IMAGE_SIZE_TEXT`, `ImageTimeText` / `IMAGE_TIME_TEXT`)
   and the disk size (`ImageDiskText` / `IMAGE_DISK_TEXT`) in **all three**
   `lib/common.*`. Measured on 2026-11-23: 15.9 GB compressed (sum of the layer
   sizes in `docker manifest inspect -v kytk/l4n-bmb:latest`), 33.8 GB on disk
   with overlay2 and about 51 GB with the containerd image store, which also
   keeps the compressed layers -> "約 16 GB", "30〜50 分", "約 35〜50 GB".
4. Set `RELEASE_URL` in `release_common.sh` (ASCII only - it goes into
   `VERSION.txt`) and the same URL in the one-liners of `INSTALL_*.md` and in
   `UPDATE_URL` / `$Script:UpdateUrl` of the three `lib/common.*`
   (`9_Update_launcher`). `make_release.sh` stops if they differ.
5. Build the three archives, on macOS or Linux, with one version number:

   ```
   ./make_release.sh                # version = today, YYYY.MM.DD
   ./make_release.sh 2026.11.23.2   # or explicitly
   ```

   Without an argument the version is today's date; if an archive in this
   folder already has that version (an earlier build today), `.2`, `.3`, ...
   is appended. There is no release list to ask, so keep the last archives
   here. The script asks before building when the launcher folder has
   uncommitted changes, then runs `make_macos_tarball.sh`,
   `make_windows_zip.sh` and `make_linux_tarball.sh` (each can be run on its
   own) and prints the sha256 of each archive.

   Each archive gets two generated files, written only into a staging copy
   (never into the source folder) by `release_common.sh`:

   - `VERSION.txt` - ASCII only: `version`, build time, git commit (with
     `(dirty)` if there were uncommitted files), image, URL. The launchers
     read its `version:` line and show it in every title and in
     `bmb_check_result.txt` ("ランチャーの版"). Without the file (scripts
     run from the repository) the version shows as `dev`.
   - `README.txt` - for participants, in Japanese, from
     `templates/README-<platform>.txt` (`@VERSION@`, `@BUILT@`, `@IMAGE@`,
     `@URL@` are filled in). UTF-8 + LF on macOS and Linux; UTF-8 with BOM +
     CRLF on Windows, like the scripts.

   The files are copied without extended attributes (this folder is in
   Dropbox, which tags every file), `.DS_Store`, `bmb_image_history.txt` and `bmb_check_result.txt`
   are dropped, and the modes are fixed (scripts 755). The archives are
   packed **differently on purpose**, so that each platform's way of
   extracting produces exactly one `bmb-2027-launcher-*` folder:

   - **Windows - a zip with no folder inside.** Explorer's "Extract All"
     already creates a folder named after the zip, and the one-liner in
     `INSTALL_windows.md` extracts into a folder it creates. The script also
     enforces the encoding rules above (a `.bat` with a BOM, in UTF-8 or with
     LF line ends, or a `.ps1` without a BOM, stops the build) and checks that
     the zip extracts byte for byte (bsdtar on a Mac - the same libarchive as
     Windows' `tar.exe` - otherwise unzip).
   - **macOS - a tar.gz with the folder inside**, fetched with curl: a
     browser download gets `com.apple.quarantine`, and Gatekeeper then blocks
     every unsigned `.command`. On a Mac the extracted files are checked for
     leftover extended attributes.
   - **Linux - a tar.gz with the folder inside.**

   Participants should fetch them with the one-liners in `INSTALL_*.md`
   (`curl` writes neither the Mark of the Web nor the quarantine flag).
6. Test the archives on a clean machine of each platform - see `TESTING.md`.
7. Upload the three archives to `RELEASE_URL`, then install once with the
   one-liners and check that `README.txt` and the window titles show the new
   version.

## Files

```
make_release.sh          build the three archives with one version (macOS or Linux)
make_macos_tarball.sh    build the macOS archive   (called by make_release.sh)
make_windows_zip.sh      build the Windows archive (called by make_release.sh)
make_linux_tarball.sh    build the Linux archive   (called by make_release.sh)
release_common.sh        RELEASE_URL, version, VERSION.txt / README.txt generation
templates/README-*.txt   participants' README.txt, per platform

bmb-2027-launcher-windows/        bmb-2027-launcher-macos/          bmb-2027-launcher-linux/
  0_Check_Environment.bat           0_Check_Environment.command       0_Check_Environment.sh
  1_Download_Image.bat              1_Download_Image.command          1_Download_Image.sh
  2_Start_Lin4Neuro_GPU.bat         2_Start_Lin4Neuro.command         2_Start_Lin4Neuro_GPU.sh
  2_Start_Lin4Neuro_CPU.bat                                           2_Start_Lin4Neuro_CPU.sh
  2_Use_Terminal.bat                2_Use_Terminal.command            2_Use_Terminal.sh
  3_Stop_Lin4Neuro.bat              3_Stop_Lin4Neuro.command          3_Stop_Lin4Neuro.sh
  4_Configure_WSL.bat               4_Configure_Docker.command
  9_Update_launcher.bat             9_Update_launcher.command         9_Update_launcher.sh
  lib/common.ps1                    lib/common.sh                     lib/common.sh
  lib/check_environment.ps1         lib/check_environment.sh          lib/check_environment.sh
  lib/pull_image.ps1                lib/pull_image.sh                 lib/pull_image.sh
  lib/start_lin4neuro.ps1           lib/start_lin4neuro.sh            lib/start_lin4neuro.sh
  lib/stop_lin4neuro.ps1            lib/stop_lin4neuro.sh             lib/stop_lin4neuro.sh
  lib/open_terminal.ps1             lib/open_terminal.sh              lib/open_terminal.sh
  lib/configure_wsl.ps1             lib/configure_docker.sh
  lib/update_launcher.ps1           lib/update_launcher.sh            lib/update_launcher.sh
                                    lib/docker_settings.js
```

The `.bat` files exist only because `.ps1` files open in Notepad when
double-clicked; each one calls its `.ps1` with
`-NoProfile -ExecutionPolicy Bypass`, which applies to that process only and
changes no system setting. `2_Start_Lin4Neuro_GPU.bat` adds `-Gpu`.

On Linux, the image's `startup.sh` runs `chown -R brain:brain` (uid 1000) on
the share folder, which on native Linux really changes the host files' owner;
`2_Start_Lin4Neuro_*.sh` warns when the user's uid is not 1000.

