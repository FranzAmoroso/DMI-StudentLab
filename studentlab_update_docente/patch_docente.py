#!/usr/bin/env python3
"""StudentLab · Area docente: gli import puntano al nome corretto del file.

Uso: python3 patch_docente.py <cartella fe> <cartella di uscita>
Tutti i file in lib/ che importano «teachear_area_page.dart» (nome sbagliato)
vengono scritti in <uscita> con «teacher_area_page.dart». Idempotente.
"""
import os
import sys

FE, OUT = sys.argv[1], sys.argv[2]
OLD, NEW = 'teachear_area_page.dart', 'teacher_area_page.dart'

for base, _, files in os.walk(os.path.join(FE, 'lib')):
    for name in files:
        if not name.endswith('.dart') or name == OLD:
            continue
        path = os.path.join(base, name)
        with open(path, encoding='utf-8', newline='') as f:
            t = f.read()
        if OLD not in t:
            continue
        rel = os.path.relpath(path, FE)
        out = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with open(out, 'w', encoding='utf-8', newline='') as f:
            f.write(t.replace(OLD, NEW))
        print(rel)
