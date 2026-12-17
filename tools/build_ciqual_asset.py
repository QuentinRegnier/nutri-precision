#!/usr/bin/env python3
"""Télécharge et convertit la table officielle ANSES Ciqual (XML via data.gouv.fr ou CSV local)
en asset JSON compact embarqué dans l'app Flutter.

Usage :
  python3 tools/build_ciqual_asset.py --download app/assets/ciqual_seed.json
  python3 tools/build_ciqual_asset.py mon_fichier.csv app/assets/ciqual_seed.json
"""
import csv
import io
import json
import sys
import urllib.request
import xml.etree.ElementTree as ET
import zipfile


def parse_float(val: str) -> float:
    s = (val or "").strip().lstrip("<").strip().replace(",", ".")
    if not s or s == "-" or s.lower() == "traces":
        return 0.0
    try:
        return max(0.0, float(s))
    except ValueError:
        return 0.0


def infer_yield(name: str) -> float:
    ln = name.lower()
    if any(k in ln for k in ("cuit", "bouilli", "rôti", "vapeur")):
        return 1.0
    if "pâte" in ln and "sec" in ln:
        return 2.3
    if "riz complet" in ln and "cru" in ln:
        return 2.5
    if "riz" in ln and "cru" in ln:
        return 2.8
    if any(k in ln for k in ("semoule", "couscous", "quinoa", "boulgour")):
        return 2.5
    if any(k in ln for k in ("lentille", "pois chiche", "haricot sec")):
        return 2.4
    if "pomme de terre" in ln:
        return 0.95
    if any(k in ln for k in ("bœuf", "boeuf", "poulet", "porc", "dinde", "veau")):
        return 0.75
    if any(k in ln for k in ("saumon", "cabillaud", "thon", "poisson", "colin")):
        return 0.80
    return 1.0

def download_and_parse_xml() -> list[dict]:
    api_url = "https://zenodo.org/api/records/4770600"
    print("Récupération des métadonnées Ciqual depuis Zenodo...")
    req = urllib.request.Request(api_url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        record = json.loads(resp.read().decode("utf-8"))

    files = record.get("files", [])

    def fetch_bytes(url: str) -> bytes:
        r = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(r, timeout=60) as resp:
            return resp.read()

    def parse_xml_bytes(data: bytes) -> ET.Element:
        for enc in ("windows-1252", "utf-8"):
            try:
                return ET.fromstring(data.decode(enc))
            except Exception:
                continue
        return ET.fromstring(data)

    # Cas 1 : une archive ZIP contenant les XML
    zip_entry = next((f for f in files if f.get("key", "").lower().endswith(".zip")), None)
    if zip_entry:
        zip_url = zip_entry["links"]["self"]
        print(f"Téléchargement de {zip_entry['key']} ...")
        zf = zipfile.ZipFile(io.BytesIO(fetch_bytes(zip_url)))
        names = zf.namelist()
        alim_xml = parse_xml_bytes(zf.read(next(n for n in names if "alim_" in n.lower() and n.lower().endswith(".xml"))))
        const_xml = parse_xml_bytes(zf.read(next(n for n in names if "const_" in n.lower() and n.lower().endswith(".xml"))))
        compo_xml = parse_xml_bytes(zf.read(next(n for n in names if "compo_" in n.lower() and n.lower().endswith(".xml"))))
    else:
        # Cas 2 : les fichiers XML individuels directement sur Zenodo
        def load_xml(prefix: str) -> ET.Element:
            entry = next(f for f in files if prefix in f.get("key", "").lower() and f.get("key", "").lower().endswith(".xml"))
            print(f"Téléchargement de {entry['key']} ...")
            return parse_xml_bytes(fetch_bytes(entry["links"]["self"]))

        alim_xml = load_xml("alim_")
        const_xml = load_xml("const_")
        compo_xml = load_xml("compo_")

    # 1. Mapping des constituants
    const_map: dict[str, str] = {}
    for el in const_xml.findall(".//CONST"):
        code = (el.findtext("const_code") or "").strip()
        nom = (el.findtext("const_nom_fr") or "").lower().strip()
        if "règlement ue" in nom and "kcal" in nom:
            const_map[code] = "kcal"
        elif "protéines, n x 6.25" in nom:
            const_map[code] = "proteins"
        elif nom.startswith("glucides"):
            const_map[code] = "carbs"
        elif nom.startswith("sucres"):
            const_map[code] = "sugars"
        elif nom.startswith("lipides"):
            const_map[code] = "fats"
        elif "ag saturés" in nom:
            const_map[code] = "saturated_fats"
        elif "fibres alimentaires" in nom:
            const_map[code] = "fibers"
        elif "sel chlorure de sodium" in nom:
            const_map[code] = "salt"

    # 2. Aliments
    foods: dict[str, dict] = {}
    for el in alim_xml.findall(".//ALIM"):
        code = (el.findtext("alim_code") or "").strip()
        name = (el.findtext("alim_nom_fr") or "").strip()
        if not code or not name:
            continue
        foods[code] = {
            "id": f"ciqual-{code}",
            "name": name,
            "brand": "Ciqual (ANSES)",
            "source": "ciqual",
            "kcal": 0.0,
            "proteins": 0.0,
            "carbs": 0.0,
            "sugars": 0.0,
            "fats": 0.0,
            "saturated_fats": 0.0,
            "fibers": 0.0,
            "salt": 0.0,
            "default_yield_factor": infer_yield(name),
        }

    # 3. Compositions
    for el in compo_xml.findall(".//COMPO"):
        alim_code = (el.findtext("alim_code") or "").strip()
        const_code = (el.findtext("const_code") or "").strip()
        field = const_map.get(const_code)
        if field and alim_code in foods:
            foods[alim_code][field] = parse_float(el.findtext("teneur") or "")

    return list(foods.values())

def parse_local_csv(in_path: str) -> list[dict]:
    items = []
    with open(in_path, "r", encoding="utf-8-sig", errors="replace") as f:
        sample = f.read(4096)
        f.seek(0)
        first_line = sample.splitlines()[0] if sample else ""
        delimiter = ";" if first_line.count(";") >= first_line.count(",") else ","

        reader = csv.reader(f, delimiter=delimiter)
        headers = [h.lower().strip() for h in next(reader)]

        def find_col(pred, label: str, required: bool = True):
            for idx, h in enumerate(headers):
                if pred(h):
                    return idx
            if required:
                print("En-têtes trouvés dans le CSV :", headers)
                raise KeyError(f"Colonne Ciqual introuvable : {label}")
            return None

        c_code = find_col(lambda h: "alim_code" in h or h in ("code", "id"), "code", required=False)
        c_name = find_col(lambda h: "alim_nom_fr" in h or "nom" in h or "aliment" in h, "nom")
        c_kcal = find_col(lambda h: "kcal" in h or "energie" in h or "énergie" in h, "kcal")
        c_prot = find_col(lambda h: "protéine" in h or "proteine" in h, "protéines")
        c_carb = find_col(lambda h: "glucide" in h, "glucides")
        c_sug = find_col(lambda h: "sucre" in h, "sucres", required=False)
        c_fat = find_col(lambda h: "lipide" in h, "lipides")
        c_sat = find_col(lambda h: "saturé" in h or "sature" in h, "ag saturés", required=False)
        c_fib = find_col(lambda h: "fibre" in h, "fibres", required=False)
        c_salt = find_col(lambda h: "sel" in h or "sodium" in h, "sel", required=False)

        def val(row, idx):
            return parse_float(row[idx]) if (idx is not None and idx < len(row)) else 0.0

        for i, row in enumerate(reader):
            if c_name >= len(row):
                continue
            name = row[c_name].strip()
            if not name:
                continue
            code = row[c_code].strip() if (c_code is not None and c_code < len(row) and row[c_code].strip()) else str(i + 1)
            items.append({
                "id": f"ciqual-{code}",
                "name": name,
                "brand": "Ciqual (ANSES)",
                "source": "ciqual",
                "kcal": val(row, c_kcal),
                "proteins": val(row, c_prot),
                "carbs": val(row, c_carb),
                "sugars": val(row, c_sug),
                "fats": val(row, c_fat),
                "saturated_fats": val(row, c_sat),
                "fibers": val(row, c_fib),
                "salt": val(row, c_salt),
                "default_yield_factor": infer_yield(name),
            })
    return items

def main() -> None:
    if len(sys.argv) < 3:
        print("Usage: build_ciqual_asset.py <--download | input.csv> <output.json>")
        sys.exit(1)

    src, out_path = sys.argv[1], sys.argv[2]
    items = download_and_parse_xml() if src == "--download" else parse_local_csv(src)

    with open(out_path, "w", encoding="utf-8") as out:
        json.dump(items, out, ensure_ascii=False, separators=(",", ":"))
    print(f"Exporté {len(items)} aliments Ciqual vers {out_path}")


if __name__ == "__main__":
    main()
