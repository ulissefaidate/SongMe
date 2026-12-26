# Maintainer guide — installer and releases

This guide is for **you** (the maintainer). Your friends only need `Canto-Setup.exe`.

## How the pieces fit together

```
Canto-Setup.exe  (built from installer/Canto.iss, a few hundred KB)
   │  copies bootstrap.ps1 + launcher.py, then runs bootstrap.ps1 in a visible console
   ▼
bootstrap.ps1  →  private Python 3.11  →  latest GitHub release (canto-app-*.zip)  →  ffmpeg
                  →  PyTorch (GPU if an NVIDIA driver with CUDA ≥ 12.6 is found, otherwise CPU)
                  →  libraries (PyTorch locked by constraints.txt)  →  optional WhisperX
```

Installed layout (`%LOCALAPPDATA%\Canto`):

| Folder / file | Content | Touched by updates? |
|---|---|---|
| `app\` | `canto.py`, `canto_gui.py`, requirements… | **Replaced** |
| `env\python`, `env\bin` | private Python, ffmpeg, all libraries | Only if the libraries change |
| `data\` | `canto_data` (prepared songs), reports, logs | **Never** |
| `launcher.py` | what the shortcut runs; checks for updates | Only by re-running the installer |
| `state.json` | installed version, PyTorch flavour, hash of the requirements | Updated by the launcher |

## One-time setup

1. Install **Inno Setup 6** (<https://jrsoftware.org/isinfo.php>).
2. Open `installer/Canto.iss`; check that `#define Repo` is `owner/repository` of **your** GitHub repo
   (change it if you rename the repository).
3. Press **Compile** (or run `ISCC.exe installer\Canto.iss`). The result is `installer\Output\Canto-Setup.exe`.

You only rebuild the installer if you change `bootstrap.ps1`, `launcher.py` or `Canto.iss`.

## Publishing a new version (every time)

1. Work and test in your development folder: `python canto_gui.py`.
2. Update the **`VERSION`** file (e.g. `1.0.1`) and add an entry to **`CHANGELOG.md`**.
3. Commit and push:
   ```
   git add .
   git commit -m "Release 1.0.1"
   git push
   git tag v1.0.1
   git push --tags
   ```
4. Build the update package from the repository root:
   ```
   python installer/make_release.py
   ```
   It creates `dist/canto-app-v1.0.1.zip` and prints its SHA-256.
5. On GitHub: **Releases → Draft a new release** → choose the tag `v1.0.1` → paste the release notes
   (start from `RELEASE_NOTES_v1.0.0.md`) → attach **`dist/canto-app-v1.0.1.zip`**
   (and `Canto-Setup.exe` for the first release, or when the installer changed) → **Publish release**.
6. Done. At their next launch, your friends see *"Canto 1.0.1 is available — update now?"*.

Rules the installer relies on:

- The update package name must be `canto-app-*.zip` and there must be **exactly one** in the release.
- Only the release marked **Latest** is used; drafts and pre-releases are ignored.
- The version of the release is its **tag** (`v1.0.1`); an update is offered only if it is higher than the installed one.

## When the update changes the libraries

| What you changed | What happens on your friends' PCs |
|---|---|
| Only `canto.py` / `canto_gui.py` | The code is replaced in a few seconds |
| `requirements.txt` | The launcher opens a console and runs `pip install` before swapping the code |
| **`constraints.txt` (the PyTorch version)** | The launcher refuses to update and asks them to run the new `Canto-Setup.exe` (the GPU/CPU choice must be redone). **Say it in the release notes and attach a new installer.** |

## Test before sending anything to friends

I could not run the installer on Windows while writing it, so the **first test is yours**. Use a clean machine:
**Windows Sandbox** (Windows Pro/Enterprise: *Turn Windows features on or off → Windows Sandbox*) or a VirtualBox VM.

Checklist:

- [ ] `Canto-Setup.exe` opens (Windows SmartScreen warns about unsigned apps: *More info → Run anyway*).
- [ ] The console runs steps 1/6 … 6/6 and ends with *Installazione completata*.
- [ ] On a PC **with** an NVIDIA card the log says `modalita': cu128` (or `cu126`) and `GPU: True`; without one, `cpu` and `GPU: False`.
- [ ] The Start-menu shortcut opens the Canto window (no black console).
- [ ] Prepare a short song; sing; the final graph appears.
- [ ] **Update test:** publish a release `v1.0.1-test`… or simply `v1.0.1`, restart Canto, accept the update, check the new version runs and `data\canto_data` is intact.
- [ ] **Repair test:** delete `env\bin\ffmpeg.exe`, run `Canto-Setup.exe` again: only ffmpeg is downloaded.
- [ ] **Uninstall:** it asks whether to delete the `data` folder.

## Files and logs (for support)

| File | When to look at it |
|---|---|
| `%LOCALAPPDATA%\Canto\data\install.log` | The installation failed or stopped |
| `%LOCALAPPDATA%\Canto\data\launcher.log` | Canto closes by itself, or an update failed |

## Known limits

- **Internet is required** at install time (about 1–2 GB with CPU PyTorch, 3–5 GB with GPU PyTorch: rough estimates).
- Anti-virus programs sometimes flag unsigned installers. Code signing costs money and is not needed for friends.
- GitHub allows 60 anonymous API requests per hour per IP address: enough for normal use.
- Songs are never included or shared: every user prepares their own files.
