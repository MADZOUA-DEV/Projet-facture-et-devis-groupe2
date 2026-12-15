"""Génération des PDF de devis et de factures (mise en page du modèle SELG2).

Ce fichier ne dépend ni de la base de données ni de FastAPI : il reçoit des
dictionnaires déjà préparés et renvoie le PDF sous forme d'octets.
"""
import io
import re
from datetime import date, timedelta
from decimal import Decimal
from pathlib import Path
from typing import Optional

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.utils import ImageReader, simpleSplit
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas as pdfcanvas
from reportlab.platypus import (
    BaseDocTemplate, Flowable, Frame, KeepTogether, NextPageTemplate,
    PageTemplate, Paragraph, Spacer, Table, TableStyle,
)

from app.calculs import montant_en_lettres

# --- Palette du modèle ----------------------------------------------------
FOND = colors.HexColor("#EEF1FA")
ORANGE = colors.HexColor("#E8821E")
MARINE = colors.HexColor("#16286B")
TITRE = colors.HexColor("#1B2A6E")
GRIS = colors.HexColor("#555555")
GRIS_CLAIR = colors.HexColor("#9A9A9A")

LARGEUR, HAUTEUR = A4
MARGE = 42.52                       # 15 mm sur les quatre côtés
LARGEUR_UTILE = LARGEUR - 2 * MARGE  # 510,2 pt
HAUT_ENTETE = 106.2                 # hauteur du bandeau d'en-tête (1re page)
BAS_CORPS = MARGE + 38              # le pied de page occupe l'espace au-dessus de la marge basse
RACINE_PROJET = Path(__file__).resolve().parent.parent
NBSP = "\u00a0"

# --- Polices intégrées au PDF (Liberation Sans, licence libre, mêmes dimensions qu'Arial).
# Si les fichiers de static/polices/ sont absents, on retombe sur Helvetica (non intégrée).
def _enregistrer_polices():
    dossier = RACINE_PROJET / "static" / "polices"
    fichiers = {
        "LiberationSans": "LiberationSans-Regular.ttf",
        "LiberationSans-Bold": "LiberationSans-Bold.ttf",
        "LiberationSans-Italic": "LiberationSans-Italic.ttf",
        "LiberationSans-BoldItalic": "LiberationSans-BoldItalic.ttf",
    }
    try:
        for nom, fichier in fichiers.items():
            pdfmetrics.registerFont(TTFont(nom, str(dossier / fichier)))
        pdfmetrics.registerFontFamily(
            "LiberationSans", normal="LiberationSans", bold="LiberationSans-Bold",
            italic="LiberationSans-Italic", boldItalic="LiberationSans-BoldItalic",
        )
        return "LiberationSans", "LiberationSans-Bold", "LiberationSans-Italic"
    except Exception:
        return "Helvetica", "Helvetica-Bold", "Helvetica-Oblique"


FONT, FONT_B, FONT_I = _enregistrer_polices()


# --------------------------------------------------------------------------
# Utilitaires de format
# --------------------------------------------------------------------------
def _montant(valeur) -> str:
    """894375 -> '894 375' (espace insécable)."""
    return f"{int(Decimal(valeur)):,}".replace(",", NBSP)


def _nombre(valeur) -> str:
    """2.000 -> '2' ; 2.5 -> '2,5'."""
    texte = format(Decimal(valeur).normalize(), "f")
    if "." in texte:
        texte = texte.rstrip("0").rstrip(".")
    return texte.replace(".", ",")


def _date(valeur) -> str:
    return valeur.strftime("%d/%m/%Y") if valeur else ""


def _echapper(texte) -> str:
    """Protège les caractères spéciaux dans les Paragraph (balises XML)."""
    texte = str(texte).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return texte.replace("²", "<super>2</super>").replace("³", "<super>3</super>")


def _chemin_image(chemin: Optional[str]) -> Optional[str]:
    """Retrouve un fichier image (chemin absolu ou relatif au projet)."""
    if not chemin:
        return None
    for candidat in (Path(chemin), RACINE_PROJET / chemin):
        if candidat.is_file():
            return str(candidat)
    return None


def _lignes(texte: Optional[str]) -> list:
    return [l.strip() for l in (texte or "").splitlines() if l.strip()]


# --------------------------------------------------------------------------
# Styles
# --------------------------------------------------------------------------
def _style(nom, **options) -> ParagraphStyle:
    base = dict(fontName=FONT, fontSize=8.5, leading=11, textColor=colors.black)
    base.update(options)
    return ParagraphStyle(nom, **base)


S_TITRE = _style("titre", fontName=FONT_B, fontSize=26, leading=30,
                 textColor=TITRE, leftIndent=4)
S_ETIQUETTE = _style("etiquette", fontName=FONT_B, fontSize=10, leading=12)
S_DATE = _style("date", fontName=FONT_I, fontSize=8.5, textColor=GRIS, leftIndent=4)
S_CASE_TITRE = _style("case_titre", fontName=FONT_B, fontSize=8.5, leading=11,
                      spaceAfter=3)
S_CASE = _style("case", fontSize=8, leading=11.5, textColor=GRIS)
S_ENTETE = _style("entete", fontName=FONT_B, fontSize=9, textColor=colors.white,
                  alignment=1)
S_COLONNE = _style("colonne", fontName=FONT_B, fontSize=8.5, alignment=1)
S_CELLULE = _style("cellule", fontSize=8.5, leading=10.5)
S_CENTRE = _style("centre", fontSize=8.5, leading=10.5, alignment=1)
S_DROITE = _style("droite", fontSize=8.5, leading=10.5, alignment=2)
S_SECTION = _style("section", fontName=FONT_B, fontSize=8.5, textColor=TITRE)
S_ST = _style("st", fontName=FONT_I, fontSize=8.5, alignment=2)
S_ST_VAL = _style("st_val", fontName=FONT_B, fontSize=8.5, alignment=2)
S_TOT_LIBELLE = _style("tot_libelle", fontSize=9, alignment=2)
S_TOT_LIBELLE_G = _style("tot_libelle_g", fontName=FONT_B, fontSize=9, alignment=2)
S_TOT_VALEUR = _style("tot_valeur", fontSize=9, alignment=2)
S_TOT_VALEUR_G = _style("tot_valeur_g", fontName=FONT_B, fontSize=9, alignment=2)
S_ARRETE = _style("arrete", fontName=FONT_B, fontSize=8.5, leading=11)
S_LETTRES = _style("lettres", fontSize=9, leading=12)
S_CONDITIONS = _style("conditions", fontName=FONT_I, fontSize=8, leading=11,
                      textColor=GRIS)
S_DIRECTION = _style("direction", fontName=FONT_B, fontSize=9, alignment=1)


# --------------------------------------------------------------------------
# Signature et cachet (images superposées)
# --------------------------------------------------------------------------
class SignatureCachet(Flowable):
    """« La Direction » : signature posée sur le cachet."""

    def __init__(self, chemin_signature, chemin_cachet):
        super().__init__()
        self.signature = chemin_signature
        self.cachet = chemin_cachet
        self.width = 120
        self.height = 78
        self.hAlign = "RIGHT"

    def draw(self):
        c = self.canv
        if self.cachet:
            c.drawImage(self.cachet, 28, 0, width=62, height=62,
                        mask="auto", preserveAspectRatio=True)
        if self.signature:
            c.drawImage(self.signature, 0, 26, width=94, height=52,
                        mask="auto", preserveAspectRatio=True)


# --------------------------------------------------------------------------
# Dessin de la page (en-tête, pied de page, filigrane)
# --------------------------------------------------------------------------
def _dessiner_entete(c, entreprise, logo):
    haut = HAUTEUR - MARGE
    bas = haut - HAUT_ENTETE
    c.setFillColor(FOND)
    c.rect(MARGE, bas, LARGEUR_UTILE, HAUT_ENTETE, stroke=0, fill=1)
    c.setFillColor(ORANGE)
    c.rect(MARGE, bas, 5, HAUT_ENTETE, stroke=0, fill=1)

    x = MARGE + 16
    c.setFillColor(MARINE)
    c.setFont(FONT_B, 15)
    c.drawString(x, haut - 19.7, entreprise.get("raison_sociale", ""))

    lignes = _lignes(entreprise.get("coordonnees"))
    identifiants = []
    if entreprise.get("niu"):
        identifiants.append(f"NUI : {entreprise['niu']}")
    if entreprise.get("rccm"):
        identifiants.append(f"RCCM : {entreprise['rccm']}")
    if identifiants:
        lignes.append("   |   ".join(identifiants))

    y = haut - 32.7
    for rang, ligne in enumerate(lignes):
        if rang == 0:  # 1re ligne : slogan, en italique
            c.setFont(FONT_I, 8.5)
            c.setFillColor(GRIS)
        else:
            c.setFont(FONT, 8.5)
            c.setFillColor(colors.black)
        c.drawString(x, y, ligne)
        y -= 12.3

    if logo:
        c.drawImage(logo, LARGEUR - MARGE - 118, bas + 4, width=114, height=98,
                    mask="auto", preserveAspectRatio=True, anchor="e")


def _dessiner_pied(c, entreprise):
    """Pied de page placé au-dessus de la marge basse de 15 mm."""
    c.setStrokeColor(ORANGE)
    c.setLineWidth(1.3)
    c.line(MARGE, MARGE + 30, LARGEUR - MARGE, MARGE + 30)
    morceaux = [entreprise.get("raison_sociale", "")] + _lignes(entreprise.get("coordonnees"))[1:]
    if entreprise.get("niu"):
        morceaux.append(f"NUI : {entreprise['niu']}")
    texte = " – ".join(m for m in morceaux if m)
    c.setFont(FONT, 7.2)
    c.setFillColor(GRIS)
    y = MARGE + 19
    for ligne in simpleSplit(texte, FONT, 7.2, LARGEUR_UTILE - 40)[:2]:
        c.drawCentredString(LARGEUR / 2, y, ligne)
        y -= 8.5


class _ToileNumerotee(pdfcanvas.Canvas):
    """Ajoute « Page x / y » sur chaque page (le total n'est connu qu'à la fin)."""

    def __init__(self, *args, **kwargs):
        kwargs.setdefault("initialFontName", FONT)   # évite la police Helvetica non intégrée
        super().__init__(*args, **kwargs)
        self._etats = []

    def showPage(self):
        self._etats.append(dict(self.__dict__))
        self._startPage()

    def save(self):
        total = len(self._etats)
        for etat in self._etats:
            self.__dict__.update(etat)
            self.setFont(FONT, 7.5)
            self.setFillColor(GRIS)
            self.drawRightString(LARGEUR - MARGE, MARGE, f"Page {self._pageNumber} / {total}")
            super().showPage()
        super().save()


def _dessiner_filigrane(c):
    c.saveState()
    c.setFillColor(colors.Color(0.88, 0.88, 0.88))
    c.setFont(FONT_B, 90)
    c.translate(LARGEUR / 2, HAUTEUR / 2)
    c.rotate(45)
    c.drawCentredString(0, 0, "BROUILLON")
    c.restoreState()


# --------------------------------------------------------------------------
# Construction du document
# --------------------------------------------------------------------------
def _case_texte(titre, lignes):
    contenu = [Paragraph(_echapper(titre), S_CASE_TITRE)]
    contenu += [Paragraph(_echapper(l), S_CASE) for l in lignes if l]
    return contenu


def _bloc_titre(type_document, doc):
    titre = {"facture": "Facture", "avoir": "Avoir"}.get(type_document, "Devis")
    etiquette = "Envoyée le :" if type_document == "facture" else "Émis le :"
    if doc.get("date_emission"):
        date_txt = Paragraph(_date(doc["date_emission"]), S_DATE)
    else:
        date_txt = Paragraph("Brouillon", S_DATE)
    t = Table(
        [[Paragraph(titre, S_TITRE), Paragraph(etiquette, S_ETIQUETTE), date_txt]],
        colWidths=[LARGEUR_UTILE - 215, 72, 143],
    )
    t.setStyle(TableStyle([
        ("VALIGN", (0, 0), (-1, -1), "BOTTOM"),
        ("LEFTPADDING", (0, 0), (-1, -1), 0),
        ("RIGHTPADDING", (0, 0), (-1, -1), 0),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
        ("TOPPADDING", (0, 0), (-1, -1), 0),
        ("LINEBELOW", (2, 0), (2, 0), 0.8, TITRE),
    ]))
    return t


def _bloc_infos(type_document, doc, entreprise, client, adresse):
    est_facture = type_document == "facture"
    est_avoir = type_document == "avoir"

    # --- Facture pour / Devis pour / Avoir pour
    nom = client.get("nom_client", "")
    if (client.get("type_client") or "").lower() in ("morale",) or (client.get("type_client") or "").lower().startswith("entre"):
        lignes_client = [f"Entreprise : {nom}"]
    else:
        lignes_client = [f"Nom : {nom}"]
    if adresse.get("boite_postale"):
        lignes_client.append(f"Adresse postale : B.P {adresse['boite_postale']}")
    postal = ", ".join(p for p in (adresse.get("rue"), adresse.get("quartier"),
                                   adresse.get("ville")) if p)
    if postal:
        lignes_client.append(f"Adresse : {postal}")
    if client.get("niu_client"):
        lignes_client.append(f"NIU : {client['niu_client']}")
    if client.get("telephone"):
        lignes_client.append(f"Tél : {client['telephone']}")

    # --- Payable à
    bp = re.search(r"B\.?\s?P\.?\s*:?\s*\d+", entreprise.get("coordonnees") or "")
    projet = doc["sections"][0]["titre_section"] if doc.get("sections") else ""
    lignes_payable = [f"Nom : {entreprise.get('raison_sociale', '')}"]
    if bp:
        lignes_payable.append("Adresse postale : " + re.sub(r"\s+", " ", bp.group(0)))
    if est_avoir:
        lignes_payable.append(f"Motif : {doc.get('motif_avoir') or ''}")
    else:
        lignes_payable.append(f"Projet : {projet}")

    # --- Numéro et échéance
    if est_avoir:
        etiquette_num, etiquette_date = "N° d'avoir :", "Facture annulée :"
        valeur_date = doc.get("numero_facture") or ""
    elif est_facture:
        etiquette_num, etiquette_date = "N° de facture :", "Date d'échéance :"
        valeur_date = _date(doc.get("date_echeance"))
    else:
        etiquette_num, etiquette_date = "N° de devis :", "Valable jusqu'au :"
        duree = doc.get("duree_validite_jours")
        if doc.get("date_emission") and duree:
            valeur_date = _date(doc["date_emission"] + timedelta(days=duree))
        else:
            valeur_date = f"{duree} jours" if duree else ""

    donnees = [
        [_case_texte({"facture": "Facture pour :", "avoir": "Avoir pour :"}.get(type_document, "Devis pour :"), lignes_client),
         _case_texte("Payable à :" if est_facture else "Émetteur :", lignes_payable),
         _case_texte(etiquette_num, [doc.get("numero") or "Brouillon"])],
        ["", "", _case_texte(etiquette_date, [valeur_date])],
    ]
    largeurs = [LARGEUR_UTILE * 0.356, LARGEUR_UTILE * 0.362, LARGEUR_UTILE * 0.282]
    t = Table(donnees, colWidths=largeurs, rowHeights=[None, None])
    t.setStyle(TableStyle([
        ("SPAN", (0, 0), (0, 1)),
        ("SPAN", (1, 0), (1, 1)),
        ("BOX", (0, 0), (-1, -1), 0.8, colors.black),
        ("LINEAFTER", (0, 0), (0, 1), 0.8, colors.black),
        ("LINEAFTER", (1, 0), (1, 1), 0.8, colors.black),
        ("LINEBELOW", (2, 0), (2, 0), 0.8, colors.black),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 6),
        ("RIGHTPADDING", (0, 0), (-1, -1), 6),
        ("TOPPADDING", (0, 0), (-1, -1), 6),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 8),
    ]))
    return t


def _qte_et_prix(ligne):
    """Texte de la colonne Qté : quantité, ou « 3 j × 5 p » pour la main-d'œuvre."""
    if ligne.get("type_ligne") == "main_oeuvre":
        return f"{ligne.get('nb_jours') or 0} j × {ligne.get('nb_personnes') or 0} p"
    return _nombre(ligne["quantite"])


def _tableau_recapitulatif(doc):
    largeurs = [28, 212, 58, 38, 80, LARGEUR_UTILE - 416]
    lignes = [
        [Paragraph("RÉCAPITULATIF", S_ENTETE), "", "", "", "", ""],
        [Paragraph(t, S_COLONNE) for t in ("N°", "Désignation", "Qté", "Unité", "Prix unitaire", "Prix total")],
    ]
    style = [
        ("SPAN", (0, 0), (-1, 0)),
        ("BACKGROUND", (0, 0), (-1, 0), MARINE),
        ("BACKGROUND", (0, 1), (-1, 1), FOND),
        ("GRID", (0, 1), (-1, -1), 0.5, GRIS_CLAIR),
        ("BOX", (0, 0), (-1, -1), 0.8, colors.black),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
        ("LEFTPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 6),
    ]
    plusieurs_sections = len(doc["sections"]) > 1
    numero = 0
    for section in doc["sections"]:
        if plusieurs_sections:
            rang = len(lignes)
            lignes.append([Paragraph(_echapper(section["titre_section"]), S_SECTION), "", "", "", "", ""])
            style += [("SPAN", (0, rang), (-1, rang)), ("BACKGROUND", (0, rang), (-1, rang), FOND)]
        for ligne in section["lignes"]:
            numero += 1
            lignes.append([
                Paragraph(str(numero), S_CENTRE),
                Paragraph(_echapper(ligne["libelle_ligne"]), S_CELLULE),
                Paragraph(_echapper(_qte_et_prix(ligne)), S_CENTRE),
                Paragraph(_echapper(ligne.get("unite") or ""), S_CENTRE),
                Paragraph(_montant(ligne["pu_applique_ht"]), S_DROITE),
                Paragraph(_montant(ligne["total_ligne_ht"]), S_DROITE),
            ])
        if plusieurs_sections:
            rang = len(lignes)
            lignes.append([
                Paragraph(f"Sous-total : {_echapper(section['titre_section'])}", S_ST),
                "", "", "", "", Paragraph(_montant(section["sous_total_ht"]), S_ST_VAL),
            ])
            style.append(("SPAN", (0, rang), (4, rang)))
    t = Table(lignes, colWidths=largeurs, repeatRows=2)
    t.setStyle(TableStyle(style))
    return t


def _tableau_totaux(doc):
    def valeur(n):
        return Paragraph(f"{_montant(n)}{NBSP}XAF", S_TOT_VALEUR)

    lignes = [[Paragraph("Sous-total", S_TOT_LIBELLE_G), valeur(doc["total_lignes_ht"])]]
    if doc["remise"] > 0:
        if doc.get("taux_remise"):
            texte = f"Remise ({_nombre(doc['taux_remise'])} %)"
        else:
            texte = "Remise"
        lignes.append([Paragraph(texte, S_TOT_LIBELLE), valeur(doc["remise"])])
        lignes.append([Paragraph("Total HT net", S_TOT_LIBELLE_G), valeur(doc["total_ht_net"])])
    if doc["exonere"]:
        libelle_tva = "TVA (exonéré)"
    else:
        libelle_tva = f"TVA ({_nombre(doc['taux_tva'])} %)"
    lignes.append([Paragraph(libelle_tva, S_TOT_LIBELLE), valeur(doc["montant_tva"])])
    lignes.append([
        Paragraph("Total", S_TOT_LIBELLE_G),
        Paragraph(f"{_montant(doc['total_ttc'])}{NBSP}XAF", S_TOT_VALEUR_G),
    ])
    t = Table(lignes, colWidths=[145, 106], hAlign="RIGHT")
    t.setStyle(TableStyle([
        ("GRID", (0, 0), (-1, -1), 0.5, colors.black),
        ("BACKGROUND", (0, -1), (-1, -1), FOND),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 8),
    ]))
    return t


def generer_pdf(type_document: str, doc: dict, entreprise: dict, client: dict, adresse: dict) -> bytes:
    """Retourne le PDF d'un devis ('devis'), d'une facture ('facture') ou d'un avoir ('avoir')."""
    est_facture = type_document == "facture"
    est_avoir = type_document == "avoir"
    logo = _chemin_image(entreprise.get("logo"))
    signature = _chemin_image(entreprise.get("signature"))
    cachet = _chemin_image(entreprise.get("cachet"))
    brouillon = doc.get("statut") == "brouillon"

    # --- Contenu
    histoire = [
        _bloc_titre(type_document, doc),
        Spacer(1, 8),
        _bloc_infos(type_document, doc, entreprise, client, adresse),
        Spacer(1, 10),
        _tableau_recapitulatif(doc),
        _tableau_totaux(doc),
        Spacer(1, 8),
    ]

    mots = montant_en_lettres(doc["total_ttc"])
    mots = mots[0].upper() + mots[1:] + "."
    libelle_arrete = {
        "facture": "Arrêtée la présente facture à la somme de :",
        "avoir": "Arrêté le présent avoir à la somme de :",
    }.get(type_document, "Arrêté le présent devis à la somme de :")
    fin = [
        Paragraph(libelle_arrete, S_ARRETE),
        Spacer(1, 3),
        Paragraph(_echapper(mots), S_LETTRES),
    ]
    if doc.get("exonere") and doc.get("motif_exoneration"):
        fin += [Spacer(1, 4), Paragraph(
            "TVA non applicable : " + _echapper(doc["motif_exoneration"]), S_CONDITIONS)]
    histoire.append(KeepTogether(fin))

    histoire.append(Spacer(1, 6))
    ligne_grise = Table([[""]], colWidths=[LARGEUR_UTILE], rowHeights=[4])
    ligne_grise.setStyle(TableStyle([("LINEBELOW", (0, 0), (-1, -1), 0.6, GRIS_CLAIR)]))
    histoire.append(ligne_grise)
    histoire.append(Spacer(1, 6))

    conditions = _lignes(entreprise.get("conditions"))
    rib = _lignes(entreprise.get("banque_et_rib"))
    texte_final = [Paragraph(_echapper(l), S_CONDITIONS) for l in conditions]
    for ligne in rib:
        texte_final.append(Paragraph("Coordonnées bancaires : " + _echapper(ligne), S_CONDITIONS))
    bloc_final = texte_final + [Spacer(1, 6), Paragraph("La Direction", S_DIRECTION),
                                SignatureCachet(signature, cachet)]
    histoire.append(KeepTogether(bloc_final))

    # --- Document à deux modèles de page (la 1re porte l'en-tête)
    tampon = io.BytesIO()
    numero = doc.get("numero") or "Brouillon"
    titre_document = f"{ {'facture': 'Facture', 'avoir': 'Avoir'}.get(type_document, 'Devis') } {numero}"

    def sur_premiere_page(c, d):
        if brouillon:
            _dessiner_filigrane(c)
        _dessiner_entete(c, entreprise, logo)
        _dessiner_pied(c, entreprise)

    def sur_pages_suivantes(c, d):
        if brouillon:
            _dessiner_filigrane(c)
        c.setFont(FONT, 8.5)
        c.setFillColor(GRIS)
        c.drawString(MARGE, HAUTEUR - MARGE - 8, f"{titre_document} (suite)")
        _dessiner_pied(c, entreprise)

    document = BaseDocTemplate(
        tampon, pagesize=A4, title=titre_document, author=entreprise.get("raison_sociale", ""),
        leftMargin=MARGE, rightMargin=MARGE, topMargin=MARGE, bottomMargin=MARGE,
    )
    cadre_1 = Frame(MARGE, BAS_CORPS, LARGEUR_UTILE, HAUTEUR - MARGE - HAUT_ENTETE - 14 - BAS_CORPS, id="premiere",
                    leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
    cadre_2 = Frame(MARGE, BAS_CORPS, LARGEUR_UTILE, HAUTEUR - MARGE - 24 - BAS_CORPS, id="suite",
                    leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
    document.addPageTemplates([
        PageTemplate(id="premiere", frames=[cadre_1], onPage=sur_premiere_page),
        PageTemplate(id="suite", frames=[cadre_2], onPage=sur_pages_suivantes),
    ])
    histoire.insert(0, NextPageTemplate("suite"))
    document.build(histoire, canvasmaker=_ToileNumerotee)
    return tampon.getvalue()
