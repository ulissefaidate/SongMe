#!/usr/bin/env python3
"""Canto launcher: what the Start-menu / desktop shortcut runs (with the private pythonw.exe).

1. prepares the environment (PATH with ffmpeg, working folder = data\\ so that "canto_data" lives there);
2. checks GitHub for a newer RELEASE and offers to update (only the code, a few KB);
3. starts the Canto window.

Updates never touch the data folder. If anything goes wrong during an update, the installed
version keeps working. Messages are shown with native Windows message boxes (no Qt needed here:
only one QApplication can exist per process and the app creates its own).
"""
import ctypes
import hashlib
import json
import os
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
import traceback
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
APP, APP_NEW, APP_BAK = ROOT / "app", ROOT / "app.new", ROOT / "app.bak"
DATA, ENV, STATE = ROOT / "data", ROOT / "env", ROOT / "state.json"
PY = ENV / "python" / "python.exe"
TITLE = "Canto"


def box(text, yes_no=False, error=False):
    """Native Windows message box. Returns True when the user answered Yes."""
    flags = (0x04 | 0x20) if yes_no else (0x10 if error else 0x40)      # YESNO+question / error / info
    return ctypes.windll.user32.MessageBoxW(0, text, TITLE, flags) == 6  # 6 = IDYES


def load_state():
    try:
        return json.loads(STATE.read_text(encoding="utf-8-sig"))      # PowerShell writes a BOM
    except Exception:
        return {}


def save_state(st):
    STATE.write_text(json.dumps(st, indent=2), encoding="utf-8")


def vtuple(v):
    """'v1.2.3' -> (1, 2, 3), to compare versions."""
    return tuple(int(x) for x in re.findall(r"\d+", v)[:3]) or (0,)


def deps_hash(folder):
    """SHA-256 of requirements.txt + constraints.txt: tells us if the libraries must be updated."""
    data = (folder / "requirements.txt").read_bytes() + (folder / "constraints.txt").read_bytes()
    return hashlib.sha256(data).hexdigest()


def torch_pin(folder):
    m = re.search(r"^torch==(.+)$", (folder / "constraints.txt").read_text(encoding="utf-8"), re.M)
    return m.group(1).strip() if m else ""


def latest_release(repo):
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/releases/latest",
                                 headers={"User-Agent": "CantoLauncher", "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=4) as r:
        return json.load(r)


def maybe_update(st):
    """Offer and apply an update. Any failure leaves the installed version untouched."""
    repo = st.get("repo")
    if not repo:
        return
    try:
        rel = latest_release(repo)
    except Exception:
        return                                       # offline or rate-limited: just start the installed version
    new_tag, cur = rel.get("tag_name", ""), st.get("version", "0")
    if vtuple(new_tag) <= vtuple(cur):
        return
    notes = (rel.get("body") or "").strip()[:600]
    if not box(f"E' disponibile Canto {new_tag} (hai la {cur}).\n\n{notes}\n\nAggiorno ora?", yes_no=True):
        return
    asset = next((a for a in rel.get("assets", []) if a["name"].startswith("canto-app-") and a["name"].endswith(".zip")), None)
    if not asset:
        box("La release non contiene il pacchetto di aggiornamento: resto sulla versione attuale.", error=True)
        return
    tmp = Path(tempfile.mkdtemp(prefix="canto-update-"))
    try:
        zip_path = tmp / asset["name"]
        urllib.request.urlretrieve(asset["browser_download_url"], zip_path)
        shutil.rmtree(APP_NEW, ignore_errors=True)
        with zipfile.ZipFile(zip_path) as z:
            z.extractall(APP_NEW)
        if not (APP_NEW / "canto_gui.py").exists():
            raise RuntimeError("pacchetto non valido")
        if torch_pin(APP_NEW) != st.get("torch"):    # a new PyTorch needs the full installer (GPU/CPU choice)
            box("Questa versione richiede di reinstallare i componenti.\n"
                "Scarica di nuovo Canto-Setup.exe dalla pagina delle release e avvialo.", error=True)
            return
        new_hash = deps_hash(APP_NEW)
        if new_hash != st.get("deps_hash"):          # libraries changed: install them (visible window)
            box("Questo aggiornamento installa anche nuove librerie.\nSi aprira' una finestra: attendi che si chiuda da sola.")
            subprocess.check_call([str(PY), "-m", "pip", "install", "-r", str(APP_NEW / "requirements.txt"),
                                   "-c", str(APP_NEW / "constraints.txt")], creationflags=subprocess.CREATE_NEW_CONSOLE)
        shutil.rmtree(APP_BAK, ignore_errors=True)   # swap folders; the old one is kept until the end
        APP.rename(APP_BAK)
        APP_NEW.rename(APP)
        shutil.rmtree(APP_BAK, ignore_errors=True)
        st.update(version=new_tag.lstrip("v"), deps_hash=new_hash)
        save_state(st)
        box(f"Canto e' stato aggiornato alla versione {new_tag}.")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
        shutil.rmtree(APP_NEW, ignore_errors=True)
        if not APP.exists() and APP_BAK.exists():    # failed in the middle of the swap: restore
            APP_BAK.rename(APP)


def main():
    DATA.mkdir(exist_ok=True)
    log = open(DATA / "launcher.log", "a", encoding="utf-8", buffering=1)
    if sys.stdout is None:                           # pythonw has no console: print() and tqdm need a target
        sys.stdout = log
    if sys.stderr is None:
        sys.stderr = log
    os.environ["PATH"] = str(ENV / "bin") + os.pathsep + os.environ.get("PATH", "")   # ffmpeg
    os.chdir(DATA)                                   # canto.py keeps its cache in ./canto_data
    if not (APP / "canto_gui.py").exists():
        box("Installazione incompleta. Avvia di nuovo Canto-Setup.exe per ripararla.", error=True)
        return
    try:
        maybe_update(load_state())
    except Exception:
        traceback.print_exc(file=log)
        box(f"Aggiornamento non riuscito: uso la versione installata.\nDettagli in {DATA / 'launcher.log'}", error=True)
    sys.path.insert(0, str(APP))
    try:
        runpy.run_path(str(APP / "canto_gui.py"), run_name="__main__")
    except Exception:
        traceback.print_exc(file=log)
        box(f"Canto si e' fermato per un errore.\nDettagli in {DATA / 'launcher.log'}", error=True)


if __name__ == "__main__":
    main()
