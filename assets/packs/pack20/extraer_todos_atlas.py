# extraer_todos_atlas.py
import os
import sys
import math
from PIL import Image
import xml.etree.ElementTree as ET

# ======================
# Config predeterminada
# ======================
OUTPUT_BASE = "output"   # carpeta donde se guardará todo

def to_pair(s: str):
    a, b = s.replace(" ", "").split(",")
    return int(a), int(b)

def safe_open_atlas(atlas_path, cache):
    """Abre una imagen atlas con cache para no reabrirla muchas veces."""
    atlas_path = os.path.normpath(atlas_path)
    if atlas_path in cache:
        return cache[atlas_path]
    if not os.path.exists(atlas_path):
        return None
    try:
        img = Image.open(atlas_path)
        cache[atlas_path] = img
        return img
    except Exception:
        return None

def ensure_dir(path: str):
    os.makedirs(path, exist_ok=True)

def extract_from_xml(xml_path: str, out_base: str, atlas_cache: dict):
    """
    Procesa un XML: encuentra nodos <texture file="..."> y extrae todos los <t> con id/s/p
    Hacer match con PNG/atlas en la misma carpeta del XML (rutas relativas respetadas).
    """
    xml_dir = os.path.dirname(xml_path)
    try:
        root = ET.parse(xml_path).getroot()
    except Exception as e:
        print(f"[XML-ERROR] {xml_path} -> {e}")
        return (0, 0)

    count_ok = 0
    count_fail = 0

    # Todos los <texture> en cualquier nivel
    tex_nodes = root.findall(".//texture")
    if not tex_nodes:
        return (0, 0)

    for tex in tex_nodes:
        file_attr = tex.attrib.get("file")
        if not file_attr:
            continue

        # Ruta del atlas: relativa al XML
        atlas_path = os.path.normpath(os.path.join(xml_dir, file_attr))
        atlas_img = safe_open_atlas(atlas_path, atlas_cache)
        if atlas_img is None:
            print(f"[WARN] Atlas no encontrado o no abrible: {atlas_path}")
            # sigue con otras <texture>
            continue

        W, H = atlas_img.size
        atlas_name = os.path.splitext(os.path.basename(file_attr))[0]  # e.g., atlas_19.4
        out_dir = os.path.join(out_base, atlas_name)
        ensure_dir(out_dir)

        # Puede haber <t> directos o anidados
        for t in tex.findall(".//t"):
            try:
                id_ = t.attrib["id"]                       # string (lo guardamos como viene)
                w, h = to_pair(t.attrib["s"])
                x, y = to_pair(t.attrib["p"])
                # offset "o" intencionalmente ignorado (se usa en motores para anclaje, no para recorte)

                # Validación de bordes
                if x < 0 or y < 0 or x + w > W or y + h > H:
                    print(f"[WARN] {os.path.basename(xml_path)} :: {atlas_name} :: id={id_} región fuera de límites p={x,y} s={w,h} atlas={W,H}")
                    count_fail += 1
                    continue

                sub = atlas_img.crop((x, y, x + w, y + h))
                # Evitar colisiones: nombre = <id>.png dentro de carpeta del atlas
                out_path = os.path.join(out_dir, f"{id_}.png")

                # Si ya existe, no sobrescribir ciegamente: opcionalmente puedes versionar
                if os.path.exists(out_path):
                    # Descomenta si quieres versionar colisiones:
                    # base, ext = os.path.splitext(out_path)
                    # k = 1
                    # while os.path.exists(f"{base}_{k}{ext}"):
                    #     k += 1
                    # out_path = f"{base}_{k}{ext}"
                    pass

                sub.save(out_path)
                count_ok += 1
            except KeyError as e:
                print(f"[ERROR] Falta atributo en <t> del XML {xml_path}: {e}")
                count_fail += 1
            except Exception as e:
                print(f"[ERROR] id={t.attrib.get('id', '?')} en {xml_path}: {e}")
                count_fail += 1

    return (count_ok, count_fail)

def walk_and_extract(root_dir: str, out_base: str):
    """
    Recorre recursivamente root_dir, procesa todos los .xml que encuentre.
    """
    total_ok = 0
    total_fail = 0
    total_xml = 0

    ensure_dir(out_base)
    atlas_cache = {}  # cache de PIL Images por ruta absoluta

    for dirpath, _, filenames in os.walk(root_dir):
        for fname in filenames:
            if not fname.lower().endswith(".xml"):
                continue
            xml_path = os.path.join(dirpath, fname)
            total_xml += 1
            ok, fail = extract_from_xml(xml_path, out_base, atlas_cache)
            total_ok += ok
            total_fail += fail

    # Cerrar imágenes abiertas en cache
    for img in atlas_cache.values():
        try:
            img.close()
        except Exception:
            pass

    print("\n========== RESUMEN ==========")
    print(f"XML procesados : {total_xml}")
    print(f"Sprites OK     : {total_ok}")
    print(f"Sprites fallidos: {total_fail}")
    print(f"Salida          : {os.path.abspath(out_base)}")
    print("=============================")

def main():
    # Uso:
    #   python extraer_todos_atlas.py               -> procesa la carpeta actual
    #   python extraer_todos_atlas.py <carpeta>     -> procesa esa carpeta
    #   python extraer_todos_atlas.py <carpeta> <output>
    if len(sys.argv) >= 2:
        root_dir = sys.argv[1]
    else:
        root_dir = "."

    if len(sys.argv) >= 3:
        out_base = sys.argv[2]
    else:
        out_base = OUTPUT_BASE

    print(f"Escaneando: {os.path.abspath(root_dir)}")
    walk_and_extract(root_dir, out_base)

if __name__ == "__main__":
    main()
