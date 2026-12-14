#!/usr/bin/env python3
"""Comprobaciones de Kaballaddon antes de juntar cambios o publicar una versión.

Uso:  python3 tools/comprobar.py            (todas las comprobaciones)
      python3 tools/comprobar.py --version  (solo imprime la versión del núcleo)

Comprueba:
  1. Cada archivo que carga un .toc existe (con las mismas mayúsculas).
  2. Ningún .lua tiene errores de sintaxis de Lua 5.1 (usa luac5.1/luac/texlua si hay alguno).
  3. La versión del .toc, la constante del código y la primera entrada de las novedades coinciden
     en cada módulo.
  4. Las fechas de las novedades tienen el formato AAAA-MM-DD.
  5. LEEME.txt del instalador habla de la versión actual del núcleo y de cada módulo.
  6. Los scripts del instalador (.bat/.ps1) tienen fin de línea CRLF, y los .ps1, BOM UTF-8.
Sale con código 1 si algo falla.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDONS = os.path.join(ROOT, "AddOns")
INSTALADOR = os.path.join(ROOT, "instalador")

# carpeta -> (archivo con la constante de versión, nombre de la constante,
#             archivo con las novedades, nombre que sale en LEEME.txt)
MODULES = {
    "Kaballaddon": ("Core.lua", "K.VERSION", "Changelog.lua", "KABALLADDON"),
    "Kaballaddon_Oficios": ("Core.lua", "ns.VERSION", "Module.lua", "Plan de Oficios"),
    "Kaballaddon_Encargos": ("Core.lua", "ns.VERSION", "Module.lua", "Plan de Encargos"),
    "Kaballaddon_Vuelo": ("Core.lua", "ns.VERSION", "Module.lua", "Plan de Vuelo"),
    "PlanDeMisiones": ("Core.lua", "ns.VERSION", "Kaballaddon.lua", "Plan de Misiones"),
    "PlanDeMazmorra": ("Mazmorra.lua", "ns.DUNGEON_VERSION", "Kaballaddon.lua", "Plan de Mazmorra"),
    "PlanDeEquipo": ("Equipo.lua", "ns.EQUIPO_VERSION", "Kaballaddon.lua", "Plan de Equipo"),
}
# Carpetas que no son módulos con versión propia (PlanDeOficios solo migra datos antiguos).
NO_VERSION = {"PlanDeOficios"}

errors = []
warnings = []


def err(msg):
    errors.append(msg)


def read(path):
    with open(path, encoding="utf-8-sig") as f:
        return f.read()


def toc_files(folder):
    """Devuelve (versión, [archivos]) del .toc de la carpeta."""
    toc = os.path.join(ADDONS, folder, folder + ".toc")
    if not os.path.isfile(toc):
        err(f"{folder}: falta {folder}.toc")
        return None, []
    version, files = None, []
    for line in read(toc).splitlines():
        line = line.strip()
        if not line:
            continue
        if line.startswith("##"):
            m = re.match(r"##\s*Version\s*:\s*(\S+)", line)
            if m:
                version = m.group(1)
            continue
        if line.startswith("#"):
            continue
        files.append(line.replace("\\", "/"))
    return version, files


def exists_exact(path):
    """Como os.path.isfile, pero exige las mismas mayúsculas en cada tramo."""
    rel = os.path.relpath(path, ROOT)
    cur = ROOT
    for part in rel.split(os.sep):
        try:
            if part not in os.listdir(cur):
                return False
        except (FileNotFoundError, NotADirectoryError):
            return False
        cur = os.path.join(cur, part)
    return os.path.isfile(cur)


def check_tocs():
    folders = sorted(d for d in os.listdir(ADDONS) if os.path.isdir(os.path.join(ADDONS, d)))
    for folder in folders:
        _, files = toc_files(folder)
        for f in files:
            p = os.path.join(ADDONS, folder, *f.split("/"))
            if not exists_exact(p):
                err(f"{folder}.toc carga '{f}', pero no existe (o cambian las mayúsculas)")
        lua_on_disk = {
            os.path.relpath(os.path.join(dp, n), os.path.join(ADDONS, folder)).replace(os.sep, "/")
            for dp, _, names in os.walk(os.path.join(ADDONS, folder))
            for n in names if n.endswith(".lua")
        }
        loaded = {f for f in files if f.endswith(".lua")}
        for orphan in sorted(lua_on_disk - loaded):
            warnings.append(f"{folder}/{orphan} no lo carga el .toc (¿falta añadirlo?)")
    return folders


def find_luac():
    for name in ("luac5.1", "luac51", "luac"):
        p = shutil.which(name)
        if p:
            return [p, "-p"], name
    if shutil.which("texlua"):
        return None, "texlua"
    return None, None


def check_syntax():
    cmd, name = find_luac()
    if name is None:
        warnings.append("No hay luac ni texlua: no se ha comprobado la sintaxis de Lua")
        return
    luas = [os.path.join(dp, n) for dp, _, names in os.walk(ADDONS) for n in names if n.endswith(".lua")]
    if cmd:
        for f in sorted(luas):
            r = subprocess.run(cmd + [f], capture_output=True, text=True)
            if r.returncode != 0:
                err("Sintaxis: " + (r.stderr or r.stdout).strip().replace(ROOT + os.sep, ""))
    else:  # texlua (Lua 5.3): sirve para encontrar la mayoría de errores
        with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as t:
            t.write("for _, f in ipairs(arg) do local ok, e = loadfile(f) "
                    "if not ok then io.stderr:write(e, '\\n') end end\n")
        r = subprocess.run(["texlua", t.name] + sorted(luas), capture_output=True, text=True)
        os.unlink(t.name)
        for line in r.stderr.strip().splitlines():
            err("Sintaxis: " + line.replace(ROOT + os.sep, ""))
        warnings.append("Sintaxis comprobada con texlua (Lua 5.3); en GitHub se usa luac5.1, como el juego")


def first_changelog(text):
    m = re.search(r"changelog\s*=\s*\{", text)
    if not m:
        return None, None
    m2 = re.search(r'v\s*=\s*"([^"]+)"\s*,\s*d\s*=\s*"([^"]*)"', text[m.end():])
    return (m2.group(1), m2.group(2)) if m2 else (None, None)


def check_versions():
    versions = {}
    for folder, (vfile, const, cfile, _) in MODULES.items():
        if not os.path.isdir(os.path.join(ADDONS, folder)):
            err(f"Falta la carpeta AddOns/{folder}")
            continue
        toc_v, _ = toc_files(folder)
        code = read(os.path.join(ADDONS, folder, vfile))
        m = re.search(re.escape(const) + r'\s*=\s*"([^"]+)"', code)
        code_v = m.group(1) if m else None
        cl_v, cl_d = first_changelog(read(os.path.join(ADDONS, folder, cfile)))
        if not toc_v:
            err(f"{folder}.toc no tiene '## Version'")
        if not code_v:
            err(f"{folder}/{vfile}: no encuentro {const} = \"x.y.z\"")
        if not cl_v:
            err(f"{folder}/{cfile}: no encuentro las novedades (changelog)")
        if toc_v and code_v and toc_v != code_v:
            err(f"{folder}: el .toc dice {toc_v} y {const} dice {code_v}")
        if toc_v and cl_v and toc_v != cl_v:
            err(f"{folder}: el .toc dice {toc_v} pero la primera novedad es de {cl_v} "
                f"(añade la entrada de la versión nueva arriba del todo)")
        if cl_d and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", cl_d):
            err(f"{folder}/{cfile}: la fecha '{cl_d}' de la novedad {cl_v} debe ser AAAA-MM-DD")
        for v in (toc_v, code_v):
            if v and not re.fullmatch(r"\d+\.\d+\.\d+", v):
                err(f"{folder}: la versión '{v}' debe ser X.Y.Z")
        versions[folder] = toc_v
    return versions


def check_leeme(versions):
    path = os.path.join(INSTALADOR, "LEEME.txt")
    if not os.path.isfile(path):
        err("Falta instalador/LEEME.txt")
        return
    text = read(path)
    for folder, (_, _, _, label) in MODULES.items():
        v = versions.get(folder)
        if v and f"{label} {v}" not in text:
            warnings.append(f"LEEME.txt no menciona '{label} {v}' (actualízalo al publicar)")


def check_installer():
    for name in sorted(os.listdir(INSTALADOR)):
        p = os.path.join(INSTALADOR, name)
        if not name.lower().endswith((".bat", ".ps1")):
            continue
        data = open(p, "rb").read()
        lf = data.count(b"\n")
        crlf = data.count(b"\r\n")
        if lf != crlf:
            err(f"instalador/{name}: tiene finales de línea LF; deben ser CRLF (Windows)")
        if name.lower().endswith(".ps1") and not data.startswith(b"\xef\xbb\xbf"):
            err(f"instalador/{name}: debe guardarse en UTF-8 con BOM (si no, PowerShell rompe las tildes)")


def check_stat_units():
    """Cada stat de Plan de Misiones dice su unidad y cada clave del juego cómo pasarla a esa unidad.
    Sin esto, un «0,5% de crítico» que el juego da como 7 contaba como 7% (y la pieza valía 14 veces más)."""
    path = os.path.join(ADDONS, "PlanDeMisiones", "Data.lua")
    if not os.path.exists(path):
        return
    text = read(path)
    m = re.search(r"D\.STATS\s*=\s*\{(.*?)\n\}", text, re.S)
    u = re.search(r"D\.MOD_UNITS\s*=\s*\{(.*?)\n\}", text, re.S)
    if not m or not u:
        err("PlanDeMisiones/Data.lua: faltan D.STATS o D.MOD_UNITS (unidades de cada stat)")
        return
    known = set(re.findall(r"\b([A-Z][A-Z0-9_]+)\s*=", u.group(1)))
    for line in m.group(1).splitlines():
        k = re.search(r'key\s*=\s*"(\w+)"', line)
        if not k:
            continue
        if not re.search(r'unit\s*=\s*"(point|pct|armor|dps)"', line):
            err(f"PlanDeMisiones/Data.lua: el stat {k.group(1)} no dice su unidad (unit = point | pct | armor | dps)")
        if not re.search(r'pick\s*=\s*"(max|sum)"', line):
            err(f"PlanDeMisiones/Data.lua: el stat {k.group(1)} no dice si sus claves se suman o son la misma (pick = max | sum)")
        for mod in re.findall(r'"([A-Z][A-Z0-9_]+)"', line.split("mods", 1)[-1]):
            if mod not in known:
                err(f"PlanDeMisiones/Data.lua: {mod} (stat {k.group(1)}) no está en D.MOD_UNITS: di cómo se pasa a su unidad")


def main():
    if "--version" in sys.argv:
        print(re.search(r'K\.VERSION\s*=\s*"([^"]+)"', read(os.path.join(ADDONS, "Kaballaddon", "Core.lua"))).group(1))
        return 0
    folders = check_tocs()
    unknown = [f for f in folders if f not in MODULES and f not in NO_VERSION]
    for f in unknown:
        warnings.append(f"AddOns/{f} es nuevo: añádelo a MODULES en tools/comprobar.py, al instalador y al desinstalador")
    check_syntax()
    versions = check_versions()
    check_leeme(versions)
    check_installer()
    check_stat_units()

    print("Versiones:")
    for folder in MODULES:
        print(f"  {folder:<22} {versions.get(folder) or '?'}")
    for w in warnings:
        print("AVISO:", w)
    for e in errors:
        print("ERROR:", e)
    if errors:
        print(f"\n{len(errors)} error(es). Arréglalos antes de juntar los cambios.")
        return 1
    print("\nTodo bien.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
