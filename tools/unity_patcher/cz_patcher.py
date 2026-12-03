"""Univerzalny instalator/odinstalator ceskych lokalizacii Unity hier.

Importuje JSON (UABEA export) a PNG z priecinka s datami do hernych suborov
(*.assets v <Hra>_Data a Addressables bundle v StreamingAssets).

  cz_patcher.exe version   --game "<herny priecinok>" --data "<data>"      (rychla kontrola verzie hry)
  cz_patcher.exe check     --game "<herny priecinok>" --data "<data>"      (overenie bez zapisu)
  cz_patcher.exe install   --game "<herny priecinok>" --data "<data>" --backup "<zaloha>"
  cz_patcher.exe uninstall --game "<herny priecinok>" --backup "<zaloha>"
  cz_patcher.exe selftest

data/manifest.json popisuje, co sa kam importuje (vyraba ho build_manifest.py).
Ak .assets nema typetree (typicke pre IL2CPP), struktura MonoBehaviourov sa
generuje z GameAssembly.dll + global-metadata.dat (IL2CPP) alebo z Managed/*.dll (Mono)
priamo z hry hraca.

Vystup: obycajne riadky = stav pre uzivatela, "@@P <0-100>" = priebeh.
Navratove kody: 0 OK, 2 nepodporovana verzia hry, 3 chyba suborov, 1 ina chyba.
"""
import argparse
import hashlib
import json
import os
import shutil
import sys
import tempfile
import threading
import time
import traceback

import UnityPy
from PIL import Image
from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator

DATA_DIR = ""   # nastavi set_data_dir() - napr. "Replaced_Data"
SA_DIR = ""


def set_data_dir(game, manifest=None):
    """<Hra>_Data: z manifestu, inak prvy priecinok *_Data s globalgamemanagers."""
    global DATA_DIR, SA_DIR
    name = (manifest or {}).get("data_dir", "")
    if not name:
        for n in sorted(os.listdir(game)):
            if n.endswith("_Data") and os.path.isfile(os.path.join(game, n, "globalgamemanagers")):
                name = n
                break
    if not name:
        raise FileNotFoundError("Ve slozce hry chybi <Hra>_Data s globalgamemanagers")
    DATA_DIR = name
    SA_DIR = os.path.join(DATA_DIR, "StreamingAssets", "aa", "StandaloneWindows64")
EXIT_VERSION = 2
EXIT_FILES = 3

try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass


def log(msg):
    print(msg, flush=True)


class Progress:
    """Riadky "@@P <0-100>" pre progres bar v instalatore.
    Medzi milnikmi pomaly "dobieha" k dalsiemu cielu (pri dlhom kroku bez
    vlastneho priebehu, napr. ulozenie 400 MB bundle, sa bar aj tak hybe)."""

    def __init__(self):
        self.value = 0.0
        self.target = 0.0
        self.shown = -1
        self.lock = threading.Lock()
        self.stop = False
        threading.Thread(target=self._tick, daemon=True).start()

    def _emit(self):
        v = int(self.value)
        if v != self.shown:
            self.shown = v
            print(f"@@P {v}", flush=True)

    def set(self, value, next_target=None):
        """Okamzite na value; potom pomaly smerom k next_target."""
        with self.lock:
            self.value = max(self.value, min(100.0, value))
            self.target = max(self.value, next_target if next_target is not None else self.value)
            self._emit()

    def _tick(self):
        while not self.stop:
            time.sleep(0.3)
            with self.lock:
                gap = self.target - self.value
                if gap > 0.5:
                    self.value += max(0.2, gap * 0.08)
                    self.value = min(self.value, self.target - 0.5)
                    self._emit()


PROGRESS = None


class VersionError(Exception):
    pass


# ------------------------------------------------------------------ typetree
class FixedGenerator(TypeTreeGenerator):
    """AssetStudio backend; m_Enabled (UInt8) potrebuje zarovnanie na 4 bajty,
    ktore generator pre IL2CPP vynechava."""

    def get_nodes(self, assembly, fullname):
        nodes = super().get_nodes(assembly, fullname)
        for n in nodes:
            if n.m_Level == 1 and n.m_Name == "m_Enabled":
                n.m_MetaFlag = (n.m_MetaFlag or 0) | 0x4000
        return nodes


def make_generator(game, unity_version):
    ga = os.path.join(game, "GameAssembly.dll")
    gen = FixedGenerator(unity_version, "AssetStudio")
    if os.path.isfile(ga):
        md = os.path.join(game, DATA_DIR, "il2cpp_data", "Metadata", "global-metadata.dat")
        with open(ga, "rb") as f1, open(md, "rb") as f2:
            gen.load_il2cpp(f1.read(), f2.read())
    else:
        gen.load_local_dll_folder(os.path.join(game, DATA_DIR, "Managed"))
    return gen


# ------------------------------------------------------------------ helpers
def unwrap_uabea(v):
    """UABEA JSON {"Array": [...]} -> list (format UnityPy)."""
    if isinstance(v, dict):
        if len(v) == 1 and "Array" in v:
            return [unwrap_uabea(x) for x in v["Array"]]
        return {k: unwrap_uabea(x) for k, x in v.items()}
    if isinstance(v, list):
        return [unwrap_uabea(x) for x in v]
    return v


def find_bundle_with_cab(game, cab):
    """Najde bundle, ktory obsahuje dany CAB. Subory sa otvaraju cez vlastny
    handle, ktory sa hned zatvori (Windows nedovoli prepisat otvoreny subor)."""
    sa = os.path.join(game, SA_DIR)
    if not os.path.isdir(sa):
        return None
    names = [n for n in sorted(os.listdir(sa)) if n.endswith(".bundle")]
    for i, name in enumerate(names):
        if PROGRESS:
            PROGRESS.set(10 + 10 * i / max(1, len(names)), 20)
        path = os.path.join(sa, name)
        found = False
        try:
            with open(path, "rb") as fh:
                env = UnityPy.load(fh)
                for f in env.files.values():
                    if cab in getattr(f, "files", {}):
                        found = True
                del env
        except Exception:
            continue
        if found:
            return path
    return None


def obj_name(obj):
    try:
        return obj.peek_name()
    except Exception:
        pass
    try:
        return obj.read(check_read=False).m_Name
    except Exception:
        return None


# ------------------------------------------------------------------ targets
def resolve_targets(game, manifest):
    """Vrati {absolutna cesta herneho suboru: [polozky]}; chybajuce CAB -> varovanie."""
    groups = {}
    for item in manifest["items"]:
        if "file" in item:
            path = os.path.join(game, DATA_DIR, item["file"])
            if not os.path.isfile(path):
                raise VersionError(f"Chybi soubor {item['file']}")
        else:
            path = find_bundle_with_cab(game, item["cab"])
            if not path:
                if item.get("optional", True):
                    log(f"VAROVANIE: {item['cab']} nebyl ve hre nalezen, preskakuji {item['src']}")
                    continue
                raise VersionError(f"Chybi bundle {item['cab']}")
        groups.setdefault(path, []).append(item)
    return groups


def open_env(game, path):
    """Cielovy subor sa nacita cely do pamate (ziadny otvoreny handle),
    aby ho bolo mozne na Windows na konci prepisat."""
    env = UnityPy.Environment()
    env.path = os.path.dirname(path)
    with open(path, "rb") as f:
        env.load_file(f.read(), name=path)
    if path.endswith(".assets"):
        ggm = os.path.join(game, DATA_DIR, "globalgamemanagers.assets")
        if os.path.abspath(ggm) != os.path.abspath(path):
            env.load_file(ggm)
    if path.endswith(".bundle"):
        sa = os.path.join(game, SA_DIR)
        mono = [n for n in os.listdir(sa) if "_monoscripts_" in n] if os.path.isdir(sa) else []
        for n in mono:
            env.load_file(os.path.join(game, SA_DIR, n))
    return env


def target_file(env, path, item):
    if "cab" in item:
        for f in env.files.values():
            if item["cab"] in getattr(f, "files", {}):
                return f.files[item["cab"]], f
    for k, f in env.files.items():
        if os.path.abspath(k) == os.path.abspath(path):
            return f, f
    raise RuntimeError(f"Subor {path} se nepodarilo otevrit")


def apply_group(game, path, items, data, gen, dry_run):
    env = open_env(game, path)
    env.typetree_generator = gen
    root = None
    for item in items:
        sf, root = target_file(env, path, item)
        obj = sf.objects.get(item["path_id"])
        if obj is None:
            raise VersionError(f"{os.path.basename(path)}: objekt {item["path_id"]} neexistuje")
        name = obj_name(obj)
        if item.get("name") and name != item["name"]:
            raise VersionError(
                f"{os.path.basename(path)}: objekt {item['path_id']} je '{name}', ocekavano '{item['name']}'")
        if obj.type.name != item["type"]:
            raise VersionError(f"{item['src']}: typ {obj.type.name}, ocekavan {item['type']}")
        if dry_run:
            continue
        src = os.path.join(data, item["src"])
        if item["type"] == "Texture2D":
            tex = obj.read()
            img = Image.open(src)
            img.load()
            tex.set_image(img, mipmap_count=max(1, int(getattr(tex, "m_MipCount", 1) or 1)))
            tex.save()
        else:
            with open(src, encoding="utf-8-sig") as f:
                tree = unwrap_uabea(json.load(f))
            obj.save_typetree(tree)
        log(f"  OK  {item['src']}")
    if dry_run:
        return
    out = root.save(packer="original") if path.endswith(".bundle") else root.save()
    tmp = path + ".cz_tmp"
    with open(tmp, "wb") as f:
        f.write(out)
    del env, root
    import gc
    gc.collect()
    try:
        for attempt in range(10):
            try:
                os.replace(tmp, path)
                break
            except PermissionError:
                if attempt == 9:
                    raise
                time.sleep(1)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


# ------------------------------------------------------------------ commands
def load_manifest(data):
    with open(os.path.join(data, "manifest.json"), encoding="utf-8") as f:
        return json.load(f)


def game_info(game):
    """(unity verzia, verzia hry z PlayerSettings.bundleVersion) - rychle, bez typetree z DLL."""
    with open(os.path.join(game, DATA_DIR, "globalgamemanagers"), "rb") as f:
        env = UnityPy.load(f.read())
    unity = next(iter(env.files.values())).unity_version
    version = ""
    for o in env.objects:
        if o.type.name == "PlayerSettings":
            try:
                version = o.parse_as_dict(check_read=False).get("bundleVersion", "")
            except Exception:
                pass
            break
    return unity, version


def norm_version(v):
    return "".join(str(v).split()).lower()


def check_version(game, manifest):
    unity, version = game_info(game)
    want = manifest.get("version", "")
    log(f"Verze hry: {version or '?'}  (cestina pro: {want})")
    if version and want and norm_version(version) != norm_version(want):
        raise VersionError(f"nainstalovana verze hry je {version}, cestina je pro {want}")
    return unity


def check_game(game):
    p = os.path.join(DATA_DIR, "globalgamemanagers")
    if not os.path.exists(os.path.join(game, p)):
        raise FileNotFoundError(f"Ve slozce hry chybi {p}")


def cmd_install(a, dry_run=False):
    global PROGRESS
    manifest = load_manifest(a.data)
    set_data_dir(a.game, manifest)
    check_game(a.game)
    log(f"{manifest.get('title', 'Cestina')} {manifest.get('version', '')} -> {a.game}")
    PROGRESS = Progress()
    PROGRESS.set(1, 3)

    # 0) rychla kontrola verzie hry (pred vsetkym ostatnym)
    unity = check_version(a.game, manifest)
    if a.command == "version":
        PROGRESS.set(100)
        return
    PROGRESS.set(3, 10)
    log("Nacitavam strukturu hry (GameAssembly.dll)...")
    gen = make_generator(a.game, unity)
    PROGRESS.set(10, 20)
    log("Hledam soubory hry...")
    groups = resolve_targets(a.game, manifest)

    # 1) overit vsetko, nic nezapisovat
    PROGRESS.set(20, 25)
    for path, items in groups.items():
        apply_group(a.game, path, items, a.data, gen, dry_run=True)
    log("Verze hry overena.")
    PROGRESS.set(25)
    if dry_run:
        PROGRESS.set(100)
        return

    sizes = {p: max(1, os.path.getsize(p)) for p in groups}
    total = sum(sizes.values())

    # 2) zaloha originalov  (25 -> 40 %)
    #    backup.json: {relativna cesta: SHA1 nami upraveneho suboru}
    #    Ak ma subor v hre presne tento SHA1, je to nasa uprava -> zaloha zostava (je to original).
    #    Inak (prva instalacia alebo hru medzitym aktualizovali) -> zalohujeme aktualny subor.
    os.makedirs(a.backup, exist_ok=True)
    index_path = os.path.join(a.backup, "backup.json")
    index = {}
    if os.path.exists(index_path):
        with open(index_path, encoding="utf-8") as f:
            index = json.load(f)
    log("Zalohuji puvodni soubory...")
    done = 0
    for path in groups:
        rel = os.path.relpath(path, a.game)
        dst = os.path.join(a.backup, rel)
        PROGRESS.set(25 + 15 * done / total, 25 + 15 * (done + sizes[path]) / total)
        done += sizes[path]
        if rel in index and os.path.exists(dst) and sha1(path) == index[rel]:
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(path, dst)
        index[rel] = ""
    save_index(a.backup, index)
    log("Zaloha originalu hotova.")

    # 3) import  (40 -> 99 %)
    done = 0
    for path, items in groups.items():
        rel = os.path.relpath(path, a.game)
        PROGRESS.set(40 + 59 * done / total, 40 + 59 * (done + sizes[path]) / total)
        done += sizes[path]
        log(f"Importuji: {rel}")
        apply_group(a.game, path, items, a.data, gen, dry_run=False)
        index[rel] = sha1(path)
        save_index(a.backup, index)
    PROGRESS.set(100)
    log("Hotovo.")


def sha1(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def save_index(backup, index):
    with open(os.path.join(backup, "backup.json"), "w", encoding="utf-8") as f:
        json.dump(index, f, indent=1)
    # pre odinstalator (Inno Setup): riadky "relativna cesta|sha1"
    with open(os.path.join(backup, "restore.txt"), "w", encoding="utf-8", newline="\r\n") as f:
        for rel, digest in index.items():
            f.write(f"{rel}|{digest}\n")


def cmd_uninstall(a):
    index_path = os.path.join(a.backup, "backup.json")
    if not os.path.exists(index_path):
        log("Zaloha nenalezena, neni co obnovit.")
        return
    with open(index_path, encoding="utf-8") as f:
        index = json.load(f)
    for rel, digest in index.items():
        src = os.path.join(a.backup, rel)
        dst = os.path.join(a.game, rel)
        if not os.path.exists(src):
            continue
        if digest and os.path.exists(dst) and sha1(dst) != digest:
            log(f"Preskoceno (hra byla mezitim aktualizovana): {rel}")
            continue
        shutil.copy2(src, dst)
        log(f"Obnoveno: {rel}")
    shutil.rmtree(a.backup, ignore_errors=True)
    log("Hotovo.")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("command", choices=["install", "uninstall", "check", "version", "selftest"])
    p.add_argument("--game", default=".")
    p.add_argument("--data", default=os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), "data"))
    p.add_argument("--backup")
    a = p.parse_args()
    a.game = os.path.abspath(a.game)
    if a.backup is None:
        a.backup = os.path.join(a.game, "_CZ_backup")
    try:
        if a.command == "selftest":
            # pre CI: overi, ze sa v zabalenom exe nacitaju nativne kniznice
            FixedGenerator("6000.0.63f1", "AssetStudio")
            img = Image.new("RGBA", (8, 8), (255, 0, 0, 255))
            import etcpak  # noqa: F401  (DXT kompresia textur)
            etcpak.compress_bc3(img.tobytes(), 8, 8)
            log("selftest OK")
            return 0
        if a.command == "install":
            cmd_install(a)
        elif a.command in ("check", "version"):
            cmd_install(a, dry_run=True)
        else:
            cmd_uninstall(a)
    except VersionError as e:
        log(f"CHYBA VERZE: {e}")
        return EXIT_VERSION
    except (FileNotFoundError, PermissionError) as e:
        log(f"CHYBA SOUBORU: {e}")
        return EXIT_FILES
    except Exception:
        traceback.print_exc()
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
