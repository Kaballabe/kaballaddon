#!/usr/bin/env python3
"""Hace el zip para repartir: Kaballaddon-X.Y.Z.zip con el instalador en la raíz y la carpeta AddOns.

Uso:  python3 tools/empaquetar.py [carpeta_de_salida]      (por defecto: dist/)
      python3 tools/empaquetar.py --notas                  (imprime las novedades de la versión
                                                            actual del núcleo, para la release)
"""
import os
import re
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def core_version():
    with open(os.path.join(ROOT, "AddOns", "Kaballaddon", "Core.lua"), encoding="utf-8") as f:
        return re.search(r'K\.VERSION\s*=\s*"([^"]+)"', f.read()).group(1)


LUA_STR = r'"((?:[^"\\]|\\.)*)"'
KIND = {"N": "Nuevo", "M": "Mejora", "A": "Arreglo"}


def notes():
    """Novedades (es/en) de la primera entrada del changelog del núcleo, en Markdown."""
    with open(os.path.join(ROOT, "AddOns", "Kaballaddon", "Changelog.lua"), encoding="utf-8") as f:
        text = f.read()
    starts = [m.start() for m in re.finditer(r'\bv\s*=\s*"', text)]
    block = text[starts[0]:starts[1] if len(starts) > 1 else len(text)]
    es, en = [], []
    for m in re.finditer(r'\{\s*"([NMA])"\s*,\s*' + LUA_STR + r'\s*,\s*' + LUA_STR, block):
        kind, a, b = m.group(1), m.group(2).replace('\\"', '"'), m.group(3).replace('\\"', '"')
        es.append(f"- **{KIND[kind]}:** {a}")
        en.append(f"- {b}")
    v = core_version()
    return "\n".join([
        f"## Kaballaddon {v}", "",
        *es, "",
        "**Instalar:** descarga `Kaballaddon-%s.zip` (abajo, en *Assets*), descomprímelo entero y haz "
        "doble clic en `Instalar.bat`. Después cierra el juego del todo y vuelve a abrirlo." % v, "",
        "<details><summary>English</summary>", "",
        *en, "",
        "Download `Kaballaddon-%s.zip`, extract it and double-click `Instalar.bat`." % v,
        "</details>",
    ])


def build(out_dir):
    v = core_version()
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, f"Kaballaddon-{v}.zip")
    n = 0
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        inst = os.path.join(ROOT, "instalador")
        for name in sorted(os.listdir(inst)):
            z.write(os.path.join(inst, name), name)
            n += 1
        base = os.path.join(ROOT, "AddOns")
        for dp, dirs, names in os.walk(base):
            dirs.sort()
            for name in sorted(names):
                p = os.path.join(dp, name)
                z.write(p, os.path.join("AddOns", os.path.relpath(p, base)).replace(os.sep, "/"))
                n += 1
    print(f"{out} ({n} archivos, {os.path.getsize(out) / 1e6:.2f} MB)")
    return out


if __name__ == "__main__":
    if "--notas" in sys.argv:
        print(notes())
    else:
        build(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "dist"))
