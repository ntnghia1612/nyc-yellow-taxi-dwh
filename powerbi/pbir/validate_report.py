#!/usr/bin/env python3
"""Kiểm tra mọi file JSON của báo cáo PBIR với schema chính thức của Microsoft (tải từ GitHub, lưu cache)."""
import json, os, sys, urllib.request
from jsonschema import Draft7Validator
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT7

CACHE = os.environ.get("PBIR_SCHEMA_CACHE", os.path.join(os.path.dirname(os.path.abspath(__file__)), ".schemas"))
RAW = "https://raw.githubusercontent.com/microsoft/json-schemas/main/fabric/item/report/"
PFX = "https://developer.microsoft.com/json-schemas/fabric/item/report/"

def fetch(url):
    rel = url[len(PFX):].replace("schema.embedded.json", "schema-embedded.json")
    p = os.path.join(CACHE, rel)
    if not os.path.exists(p):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with urllib.request.urlopen(RAW + rel, timeout=30) as r, open(p, "wb") as f:
            f.write(r.read())
    return json.load(open(p, encoding="utf-8"))

def retrieve(uri):
    return Resource.from_contents(fetch(uri), default_specification=DRAFT7)

reg = Registry(retrieve=retrieve)
root = sys.argv[1]
bad = n = 0
for dp, _, fs in os.walk(os.path.join(root, "definition")):
    for f in fs:
        if not f.endswith(".json"):
            continue
        p = os.path.join(dp, f)
        doc = json.load(open(p, encoding="utf-8"))
        schema = fetch(doc["$schema"])
        errs = sorted(Draft7Validator(schema, registry=reg).iter_errors(doc), key=lambda e: list(e.path))
        n += 1
        if errs:
            bad += 1
            print("LỖI", os.path.relpath(p, root))
            for e in errs[:6]:
                print("   ", "/".join(map(str, e.path)), "->", e.message[:200])
print(f"{n} file, {bad} file lỗi")
sys.exit(1 if bad else 0)
