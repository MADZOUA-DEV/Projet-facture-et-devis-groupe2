"use strict";
/* Outils communs : appels à l'API, session, formatage, fenêtres, messages. */

const BASE = window.API_URL || "";   // même serveur que la page

// ---------------------------------------------------------------- Formatage
function esc(v) {
  return String(v === null || v === undefined ? "" : v).replace(/[&<>"']/g, (c) => (
    { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]
  ));
}
const nombre = (v) => Number(v === null || v === undefined || v === "" ? 0 : v);
const fcfa = (v) => new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 }).format(Math.round(nombre(v))) + " FCFA";
function dateFr(d) {
  if (!d) return "—";
  const [a, m, j] = String(d).slice(0, 10).split("-");
  return `${j}/${m}/${a}`;
}
function dateHeure(s) {
  const d = new Date(s);
  return isNaN(d) ? esc(s) : d.toLocaleString("fr-FR");
}
const aujourdhui = () => new Date().toLocaleDateString("en-CA"); // AAAA-MM-JJ (heure locale)

const LIBELLES = {
  brouillon: "Brouillon", envoye: "Envoyé", accepte: "Accepté", refuse: "Refusé", expire: "Expiré",
  emise: "Émise", partiellement_payee: "Partiellement payée", payee: "Payée",
  annulee_par_avoir: "Annulée par avoir", emis: "Émis",
  administrateur: "Administrateur", commercial: "Commercial", comptable: "Comptable",
  especes: "Espèces", virement: "Virement", cheque: "Chèque", mobile_money: "Mobile money",
  fourniture: "Fourniture", main_oeuvre: "Main-d'œuvre",
  physique: "Personne physique", morale: "Personne morale",
  facturation: "Facturation", chantier: "Chantier", livraison: "Livraison",
};
const lib = (k) => LIBELLES[k] || k;
const badge = (s) => `<span class="badge b-${esc(s)}">${esc(lib(s))}</span>`;
const options = (liste, valeur, choisie) =>
  liste.map((o) => `<option value="${esc(o[0])}" ${String(o[0]) === String(choisie) ? "selected" : ""}>${esc(o[1])}</option>`).join("");

// ------------------------------------------------------------------ Session
const Session = {
  jeton: null,
  utilisateur: null,
  charger() {
    try {
      this.jeton = sessionStorage.getItem("jeton");
      this.utilisateur = JSON.parse(sessionStorage.getItem("utilisateur") || "null");
    } catch (e) { /* stockage indisponible : on reste déconnecté */ }
  },
  ouvrir(reponse) {
    this.jeton = reponse.access_token;
    this.utilisateur = reponse.utilisateur;
    try {
      sessionStorage.setItem("jeton", this.jeton);
      sessionStorage.setItem("utilisateur", JSON.stringify(this.utilisateur));
    } catch (e) { /* ignoré */ }
  },
  fermer() {
    this.jeton = null;
    this.utilisateur = null;
    try { sessionStorage.clear(); } catch (e) { /* ignoré */ }
  },
};

// Ce que chaque rôle peut modifier (le serveur refait ce contrôle : app/droits.py)
const DROITS = {
  administrateur: ["clients", "articles", "devis", "convertir", "factures", "avoirs", "exports", "admin"],
  commercial: ["clients", "articles", "devis"],
  comptable: ["clients", "factures", "avoirs", "convertir", "exports"],
};
const peut = (domaine) => !!Session.utilisateur && (DROITS[Session.utilisateur.role] || []).includes(domaine);

// ---------------------------------------------------------------------- API
class ErreurApi extends Error {
  constructor(statut, message) { super(message); this.statut = statut; }
}

function messageErreur(data, statut) {
  if (data && typeof data.detail === "string") return data.detail;
  if (data && Array.isArray(data.detail)) {
    return data.detail.map((e) => `${(e.loc || []).filter((x) => x !== "body").join(" › ")} : ${e.msg}`).join(" ; ");
  }
  if (statut === 403) return "Votre rôle ne permet pas cette action";
  return `Erreur ${statut}`;
}

async function appeler(methode, chemin, corps, options = {}) {
  const entetes = {};
  if (Session.jeton) entetes["Authorization"] = "Bearer " + Session.jeton;
  if (corps !== undefined) entetes["Content-Type"] = "application/json";
  let rep;
  try {
    rep = await fetch(BASE + chemin, {
      method: methode, headers: entetes, body: corps !== undefined ? JSON.stringify(corps) : undefined,
    });
  } catch (e) {
    throw new ErreurApi(0, "Impossible de joindre le serveur. Est-il lancé ?");
  }
  if (rep.status === 401 && !options.sansDeconnexion) {
    Session.fermer();
    if (window.afficherConnexion) window.afficherConnexion();
    throw new ErreurApi(401, "Session expirée : reconnectez-vous");
  }
  if (options.blob) {
    if (!rep.ok) {
      const data = await rep.json().catch(() => null);
      throw new ErreurApi(rep.status, messageErreur(data, rep.status));
    }
    return rep.blob();
  }
  if (rep.status === 204) return null;
  const data = await rep.json().catch(() => null);
  if (!rep.ok) throw new ErreurApi(rep.status, messageErreur(data, rep.status));
  return data;
}

const Api = {
  get: (c) => appeler("GET", c),
  post: (c, corps) => appeler("POST", c, corps === undefined ? {} : corps),
  put: (c, corps) => appeler("PUT", c, corps),
  del: (c) => appeler("DELETE", c),
  // Fichier (PDF, CSV) : demandé avec le jeton puis ouvert ou téléchargé
  async fichier(chemin, nom, ouvrir) {
    const blob = await appeler("GET", chemin, undefined, { blob: true });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    if (ouvrir) { a.target = "_blank"; a.rel = "noopener"; } else { a.download = nom; }
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 60000);
  },
};

// Petits caches pour ne pas redemander les mêmes listes
const Cache = {
  clients: null,
  async listeClients() {
    if (!this.clients) this.clients = await Api.get("/clients?inclure_archives=true");
    return this.clients;
  },
  async nomClient(code) {
    const c = (await this.listeClients()).find((x) => x.code_client === code);
    return c ? c.nom_client : code;
  },
  vider() { this.clients = null; },
};

// ------------------------------------------------------ Messages et fenêtres
function message(texte, erreur) {
  const zone = document.getElementById("messages");
  const m = document.createElement("div");
  m.className = "message" + (erreur ? " erreur" : "");
  m.textContent = texte;
  zone.appendChild(m);
  setTimeout(() => m.remove(), erreur ? 7000 : 3500);
}

function ouvrirModal(titre, html, large) {
  document.getElementById("modal-titre").textContent = titre;
  document.getElementById("modal-corps").innerHTML = html;
  document.getElementById("modal-boite").classList.toggle("large", !!large);
  document.getElementById("modal").classList.remove("cache");
}
function fermerModal() { document.getElementById("modal").classList.add("cache"); }

// Lit un formulaire : champs vides -> null, cases à cocher -> true/false
function lireForm(f) {
  const o = {};
  for (const [k, v] of new FormData(f)) {
    const t = String(v).trim();
    o[k] = t === "" ? null : t;
  }
  f.querySelectorAll("input[type=checkbox]").forEach((c) => { o[c.name] = c.checked; });
  return o;
}

// Évite les doubles clics : bloque le bouton pendant l'appel
async function enCours(bouton, travail) {
  if (bouton) bouton.disabled = true;
  try { return await travail(); }
  finally { if (bouton) bouton.disabled = false; }
}
