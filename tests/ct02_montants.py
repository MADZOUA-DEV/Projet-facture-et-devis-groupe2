from app.calculs import nombre_en_lettres

cas = [
    (0, "zéro"),
    (1, "un"),
    (19, "dix-neuf"),
    (21, "vingt et un"),
    (70, "soixante-dix"),
    (71, "soixante et onze"),
    (80, "quatre-vingts"),
    (81, "quatre-vingt-un"),
    (91, "quatre-vingt-onze"),
    (100, "cent"),
    (200, "deux cents"),
    (1000, "mille"),
    (200000, "deux cent mille"),
    (1000000, "un million"),
]

reussis = 0

for nombre, attendu in cas:
    obtenu = nombre_en_lettres(nombre)
    ok = obtenu == attendu

    if ok:
        reussis += 1

    verdict = "OK" if ok else "ECHEC"
    print(f"{verdict} | {nombre} | {obtenu}")

print(f"\nBilan : {reussis}/{len(cas)} réussis")

if reussis != len(cas):
    raise SystemExit(1)