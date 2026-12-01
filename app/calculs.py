"""Règles de calcul du cahier des charges (au franc près) et montant en lettres.

Ce fichier ne dépend ni de la base de données ni de FastAPI : il ne contient que
des fonctions de calcul, faciles à tester.

Règles (cahier des charges, section 8) :
- fourniture      : montant(ligne) = quantité x prix unitaire
- main-d'oeuvre   : montant(ligne) = jours x personnes x prix journalier
- ST(section)     : somme des montants de ses lignes
- HT brut         : somme des sous-totaux des sections
- remise          : arrondi(HT brut x taux / 100), ou montant saisi
- HT net          : HT brut - remise
- TVA             : arrondi(HT net x taux de TVA / 100), 0 si exonéré
- TTC             : HT net + TVA
- Reste à payer   : TTC - somme des règlements

Arrondi : à l'unité (le FCFA n'a pas de subdivision), la demi-unité étant
arrondie vers le haut (half-up), appliqué une seule fois par grandeur.
"""
from decimal import ROUND_HALF_UP, Decimal
from typing import List, Optional

UNITE = Decimal("1")
CENT = Decimal("100")


# --------------------------------------------------------------------------
# Calculs
# --------------------------------------------------------------------------
def arrondir(valeur: Decimal) -> Decimal:
    """Arrondi à l'unité, demi-unité vers le haut."""
    return valeur.quantize(UNITE, rounding=ROUND_HALF_UP)


def est_main_oeuvre(nature_article: Optional[str]) -> bool:
    """Une nature contenant « main » (main_oeuvre, main-d'oeuvre...) = main-d'oeuvre."""
    return nature_article is not None and "main" in nature_article.lower()


def montant_ligne(
    nature_article: Optional[str],
    quantite: Decimal,
    nb_jours: Optional[int],
    nb_personnes: Optional[int],
    prix_unitaire: Decimal,
) -> Decimal:
    if est_main_oeuvre(nature_article):
        return arrondir(Decimal(nb_jours or 0) * Decimal(nb_personnes or 0) * prix_unitaire)
    return arrondir(quantite * prix_unitaire)


def calculer_totaux(
    sous_totaux: List[Decimal],
    taux_remise: Optional[Decimal],
    montant_remise: Optional[Decimal],
    exonere: bool,
    taux_tva: Decimal,
) -> dict:
    ht_brut = sum(sous_totaux, Decimal("0"))
    if montant_remise:
        remise = arrondir(montant_remise)
    elif taux_remise:
        remise = arrondir(ht_brut * taux_remise / CENT)
    else:
        remise = Decimal("0")
    ht_net = ht_brut - remise
    taux = Decimal("0") if exonere else taux_tva
    tva = arrondir(ht_net * taux / CENT)
    return {
        "total_lignes_ht": ht_brut,
        "remise": remise,
        "total_ht_net": ht_net,
        "taux_tva": taux,
        "montant_tva": tva,
        "total_ttc": ht_net + tva,
    }


# --------------------------------------------------------------------------
# Montant en lettres (orthographe française traditionnelle)
# --------------------------------------------------------------------------
_PETITS = [
    "zéro", "un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf",
    "dix", "onze", "douze", "treize", "quatorze", "quinze", "seize",
    "dix-sept", "dix-huit", "dix-neuf",
]
_DIZAINES = {2: "vingt", 3: "trente", 4: "quarante", 5: "cinquante", 6: "soixante"}


def _moins_de_100(n: int, accord: bool) -> str:
    """1 à 99. « quatre-vingts » prend son s seulement s'il termine le nombre."""
    if n < 20:
        return _PETITS[n]
    dizaine, unite = divmod(n, 10)
    if dizaine in _DIZAINES:
        base = _DIZAINES[dizaine]
        if unite == 0:
            return base
        if unite == 1:
            return base + " et un"
        return base + "-" + _PETITS[unite]
    if dizaine == 7:
        if unite == 1:
            return "soixante et onze"
        return "soixante-" + _PETITS[10 + unite]
    if dizaine == 8:
        if unite == 0:
            return "quatre-vingts" if accord else "quatre-vingt"
        return "quatre-vingt-" + _PETITS[unite]
    return "quatre-vingt-" + _PETITS[10 + unite]  # 90 à 99


def _moins_de_1000(n: int, accord: bool) -> str:
    """1 à 999. « cents » prend son s seulement s'il termine le nombre."""
    centaines, reste = divmod(n, 100)
    morceaux = []
    if centaines:
        mot = "cent" if centaines == 1 else _PETITS[centaines] + " cent"
        if reste == 0 and accord and centaines > 1:
            mot += "s"
        morceaux.append(mot)
    if reste:
        morceaux.append(_moins_de_100(reste, accord))
    return " ".join(morceaux)


def nombre_en_lettres(n: int) -> str:
    if n == 0:
        return "zéro"
    if n < 0:
        return "moins " + nombre_en_lettres(-n)
    milliards, reste = divmod(n, 10 ** 9)
    millions, reste = divmod(reste, 10 ** 6)
    milliers, unites = divmod(reste, 1000)
    morceaux = []
    if milliards:
        morceaux.append(
            _moins_de_1000(milliards, True) + (" milliards" if milliards > 1 else " milliard")
        )
    if millions:
        morceaux.append(
            _moins_de_1000(millions, True) + (" millions" if millions > 1 else " million")
        )
    if milliers:
        # « mille » est invariable ; vingt et cent n'y prennent pas de s
        morceaux.append("mille" if milliers == 1 else _moins_de_1000(milliers, False) + " mille")
    if unites:
        morceaux.append(_moins_de_1000(unites, True))
    return " ".join(morceaux)


def montant_en_lettres(montant: Decimal) -> str:
    """Ex. 894375 -> « huit cent quatre-vingt-quatorze mille trois cent soixante-quinze francs CFA »."""
    return nombre_en_lettres(int(arrondir(Decimal(montant)))) + " francs CFA"
