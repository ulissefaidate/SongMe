# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/) and the project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-04

First public release.

### Added
- Voice and backing separation (Demucs) and melody extraction (CREPE) for any song.
- Live karaoke window: reference melody, your voice coloured by error (green / yellow / red),
  lyrics word by word with the current word fixed in the centre and filled with blue while sung.
- Lyrics synchronisation from an `.lrc` file (words spread over the time actually sung) or a plain `.txt` (WhisperX).
- Verdict at the end of each session: sing higher or lower, share of in-tune frames, hardest words.
- Navigable graph of the whole performance (pan and zoom) and a PNG report.
- Key transposition from −12 to +12 semitones, with a suggested key after each session.
- Library of recently practised songs, one click to reload.
- Exercise modes for vocalises: voice + backing, or no backing; note names are shown instead of lyrics.
- Command-line tools (`prep`, `sing`, `compare`).
- Windows web installer (`Canto-Setup.exe`) with GPU/CPU detection, update from GitHub releases and repair.
- Documentation: `README.md`, step-by-step `INSTALL.md`, maintainer guide `installer/MAINTAINER.md`.

### Known limitations
- Judges pitch only, not rhythm.
- Needs a clean vocal reference: songs with heavy backing vocals may give a wrong melody.
- Audio from streaming services cannot be captured.
