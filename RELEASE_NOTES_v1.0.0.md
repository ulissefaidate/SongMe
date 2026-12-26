# Canto v1.0.0 — first release 🎤

A singing coach for your PC: sing along with a song, see **in real time where you go out of tune**, follow the lyrics
karaoke-style, and get a verdict at the end — **should you sing higher or lower?**

> 🤖 **AI-assisted project:** built with Claude (Anthropic) under my direction — I provided the idea, requirements and
> design decisions, and tested and debugged it on real hardware.

## Highlights

- 🎯 Pitch comparison with the original singer, frame by frame, octave differences ignored
- 📝 Lyrics word by word: the current word stays in the centre and fills with blue as you sing it
- 🎼 Key transposition (−12 … +12 semitones) with a suggested key after each session
- 🔎 Navigable graph of the whole performance, plus a PNG report
- 📚 Library of recent songs, one click to reload
- 🎹 Exercise mode for vocalises (with or without backing), note names instead of lyrics
- 🖥️ Works with an NVIDIA GPU (fast) or on CPU only (slower preparation)

## Download

| File | For whom |
|---|---|
| **`Canto-Setup.exe`** | **Windows users who just want to use Canto.** Small installer: it downloads everything it needs (Python, PyTorch, libraries) on the first run. Needs internet; 10–40 minutes the first time. |
| `canto-app-v1.0.0.zip` | The Canto code only. Used by the installer for updates, or for a manual installation (see `INSTALL.md`). You normally do not need it. |

SHA-256 of `canto-app-v1.0.0.zip`: `660ce6264bc7776040fee6fa32ecef30337f2a85768a69ccd619b55340beae08`

## Install (Windows)

1. Download **`Canto-Setup.exe`** and run it.
2. Windows may show *"Windows protected your PC"* because the installer is not digitally signed:
   click **More info → Run anyway**.
3. Wait for the console window to finish all 6 steps, then start **Canto** from the Start menu.
4. Updates: when a new version is published, Canto offers to update at startup. Your songs are never touched.

Other systems or manual installation: see [INSTALL.md](INSTALL.md).

## Known limitations

- It judges **pitch**, not rhythm.
- If the separation leaves traces of instruments or backing vocals, that part of the melody can be wrong.
- Audio from streaming services cannot be captured; use files you are allowed to use.
- The app interface is in Italian.
- The Windows installer was written without access to a Windows test machine: please report any problem by opening an issue
  and attaching `%LOCALAPPDATA%\Canto\data\install.log`.

## Not included

Songs, separated tracks and lyrics are never distributed with Canto: every user prepares their own files.

---

**Full changelog:** see [CHANGELOG.md](CHANGELOG.md).
