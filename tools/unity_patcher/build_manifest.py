"""Pripravi data pre instalator z priecinka s exportmi (UABEA) jednej verzie hry.

  python build_manifest.py <priecinok> --out <_build/data> [--version "1.1.4.0 (1349)"]
                           [--data-dir Replaced_Data] [--title "Replaced - cestina"]

--version: verzia hry (PlayerSettings.bundleVersion), na ktoru cestina sedi; medzery sa ignoruju.
           Bez nej sa pouzije nazov priecinka.

Skopiruje JSON/PNG exporty (UABEA) do --out a vytvori manifest.json.
Nazvy suborov urcuju ciel:
  <meno>-<subor>.assets-<PathID>.json|png                    -> <Hra>_Data/<subor>.assets
  StreamingAssets/aa/StandaloneWindows64/<meno>-CAB-<hash>-<PathID>.json|png -> bundle s tym CAB
Priecinok _original a todo_* sa preskakuju.
"""
import argparse
import json
import os
import re
import shutil

RE_ASSETS = re.compile(r"^(?P<name>.+)-(?P<file>[^-]+\.assets)-(?P<pid>-?\d+)\.(?P<ext>json|png)$")
RE_CAB = re.compile(r"^(?P<name>.+)-(?P<cab>CAB-[0-9a-f]{32})-(?P<pid>-?\d+)\.(?P<ext>json|png)$")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("source")
    p.add_argument("--out", required=True)
    p.add_argument("--version")
    p.add_argument("--data-dir", default="")
    p.add_argument("--title", default="Cestina")
    a = p.parse_args()
    src_root = os.path.abspath(a.source)
    if a.version is None:
        a.version = os.path.basename(src_root.rstrip("/\\"))
    if os.path.exists(a.out):
        shutil.rmtree(a.out)
    os.makedirs(a.out)

    items = []
    for dirpath, dirnames, filenames in os.walk(src_root):
        dirnames[:] = [d for d in dirnames if not d.startswith("_")]
        for fn in sorted(filenames):
            if fn.startswith("todo"):
                continue
            # UABEA niekedy uklada ".jsonnew.json" / ".pngnew.png"
            clean = re.sub(r"\.(json|png)new\.\1$", r".\1", fn)
            m = RE_CAB.match(clean) or RE_ASSETS.match(clean)
            if not m:
                print(f"preskakujem {fn}")
                continue
            d = m.groupdict()
            rel_src = os.path.relpath(os.path.join(dirpath, fn), src_root)
            dst_name = f"{len(items):03d}_{clean}"
            shutil.copy2(os.path.join(dirpath, fn), os.path.join(a.out, dst_name))
            item = {
                "src": dst_name,
                "from": rel_src.replace(os.sep, "/"),
                "path_id": int(d["pid"]),
                "type": "Texture2D" if d["ext"] == "png" else "MonoBehaviour",
                "name": d["name"],
            }
            if "cab" in d and d.get("cab"):
                item["cab"] = d["cab"]
                item["optional"] = True
            else:
                item["file"] = d["file"]
            if d["ext"] == "json":
                with open(os.path.join(dirpath, fn), encoding="utf-8-sig") as f:
                    item["name"] = json.load(f).get("m_Name", d["name"])
            items.append(item)
    manifest = {"version": a.version, "data_dir": a.data_dir, "title": a.title, "items": items}
    with open(os.path.join(a.out, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1, ensure_ascii=False)
    for it in items:
        print(f"{it.get('file', it.get('cab'))}  {it['path_id']}  {it['type']}  {it['name']}")


if __name__ == "__main__":
    main()
