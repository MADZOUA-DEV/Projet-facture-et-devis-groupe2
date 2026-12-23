"use strict";
/* Démarrage : connexion, menu, navigation par adresse (#/...), gestion des clics. */

const ROUTES = [
  [/^#\/tableau$/, "tableau"],
  [/^#\/clients$/, "clients"],
  [/^#\/articles$/, "articles"],
  [/^#\/devis$/, "devisListe"],
  [/^#\/devis\/nouveau$/, "devisNouveau"],
  [/^#\/devis\/(\d+)$/, "devisDetail"],
  [/^#\/devis\/(\d+)\/modifier$/, "devisModifier"],
  [/^#\/factures$/, "facturesListe"],
  [/^#\/factures\/(\d+)$/, "factureDetail"],
  [/^#\/avoirs$/, "avoirsListe"],
  [/^#\/avoirs\/(\d+)$/, "avoirDetail"],
  [/^#\/entreprise$/, "entreprise"],
  [/^#\/utilisateurs$/, "utilisateurs"],
  [/^#\/journal$/, "journal"],
  [/^#\/exports$/, "exports"],
];

function menuPourRole() {
  const r = Session.utilisateur.role;
  const lien = (hash, texte) => `<a href="${hash}" data-menu="${hash}">${texte}</a>`;
  const items = [
    lien("#/tableau", "Tableau de bord"),
    '<div class="groupe">Ventes</div>',
    lien("#/devis", "Devis"), lien("#/factures", "Factures"), lien("#/avoirs", "Avoirs"),
    '<div class="groupe">Données</div>',
    lien("#/clients", "Clients"), lien("#/articles", "Articles"),
  ];
  if (peut("exports")) items.push('<div class="groupe">Comptabilité</div>', lien("#/exports", "Exports CSV"));
  items.push('<div class="groupe">Administration</div>', lien("#/entreprise", "Entreprise"));
  if (r === "administrateur") items.push(lien("#/utilisateurs", "Utilisateurs"), lien("#/journal", "Journal d'audit"));
  return items.join("");
}

function afficherApplication() {
  const u = Session.utilisateur;
  document.getElementById("racine").innerHTML = `
    <div class="coque">
      <nav class="menu"><div class="marque">Factures &amp; Devis</div>${menuPourRole()}</nav>
      <div class="principal">
        <div class="barre">
          <span class="discret">${esc(u.nom_utilisateur)} · ${esc(lib(u.role))}</span>
          <button class="btn-petit" data-act="mon-compte">Mon compte</button>
          <button class="btn-petit" data-act="deconnexion">Déconnexion</button>
        </div>
        <main class="zone" id="zone"></main>
      </div>
    </div>`;
  if (!location.hash || location.hash === "#/") location.hash = "#/tableau";
  router();
}

function afficherConnexion() {
  fermerModal();
  document.getElementById("racine").innerHTML = `
    <div class="connexion"><div class="carte">
      <h1>Factures &amp; Devis</h1>
      <p class="discret">Connectez-vous pour continuer.</p>
      <form data-submit="connexion">
        <div style="margin-bottom:.75rem"><label for="login">Identifiant</label><input id="login" name="login" required autocomplete="username" autofocus></div>
        <div style="margin-bottom:1rem"><label for="mdp">Mot de passe</label><input id="mdp" name="mot_de_passe" type="password" required autocomplete="current-password"></div>
        <button class="btn-principal" style="width:100%">Se connecter</button>
      </form>
    </div></div>`;
}
window.afficherConnexion = afficherConnexion;

async function router() {
  const zone = document.getElementById("zone");
  if (!zone || !Session.jeton) return;
  // On efface les écouteurs propres à la page précédente (formulaire de devis)
  zone.oninput = zone.onchange = zone.onclick = zone.onsubmit = null;
  zone.removeAttribute("data-entreprise");
  zone.removeAttribute("data-utilisateurs");

  const hash = (location.hash || "#/tableau").split("?")[0];
  document.querySelectorAll("[data-menu]").forEach((a) => {
    const cible = a.dataset.menu;
    a.classList.toggle("actif", hash === cible || (cible !== "#/tableau" && hash.startsWith(cible + "/")));
  });
  for (const [motif, nom] of ROUTES) {
    const m = hash.match(motif);
    if (m) {
      zone.innerHTML = '<p class="discret">Chargement…</p>';
      try {
        await Vues[nom](zone, ...m.slice(1));
      } catch (e) {
        if (e.statut !== 401) zone.innerHTML = `<div class="boite-erreur">${esc(e.message)}</div>`;
      }
      return;
    }
  }
  zone.innerHTML = '<div class="boite-erreur">Page introuvable.</div>';
}
window.addEventListener("hashchange", router);

// ------------------------------------------------- Clics et formulaires
Actions.connexion = async (f) => {
  const v = lireForm(f);
  const bouton = f.querySelector("button");
  try {
    const reponse = await enCours(bouton, () => appeler("POST", "/auth/login", { login: v.login, mot_de_passe: v.mot_de_passe }, { sansDeconnexion: true }));
    Session.ouvrir(reponse);
    Cache.vider();
    location.hash = "#/tableau";
    afficherApplication();
  } catch (e) {
    message(e.message, true);
  }
};
Actions.deconnexion = () => { Session.fermer(); Cache.vider(); location.hash = ""; afficherConnexion(); };
Actions["fermer-modal"] = () => fermerModal();
Actions.aller = (el) => { location.hash = el.dataset.hash; };

async function executer(nom, element, evenement) {
  const action = Actions[nom];
  if (!action) return;
  try {
    await action(element, evenement);
  } catch (e) {
    if (e.statut !== 401) message(e.message || "Erreur inattendue", true);
  }
}

document.addEventListener("click", (e) => {
  if (e.target.id === "modal") { fermerModal(); return; }          // clic sur le fond
  const el = e.target.closest("[data-act]");
  if (el) executer(el.dataset.act, el, e);
});
document.addEventListener("submit", (e) => {
  const f = e.target.closest("form[data-submit]");
  if (!f) return;
  e.preventDefault();
  const b = f.querySelector("button:not([type=button])");
  if (b) b.disabled = true;
  executer(f.dataset.submit, f, e).finally(() => { if (b) b.disabled = false; });
});
document.addEventListener("input", (e) => {
  const el = e.target.closest("[data-input]");
  if (el) executer(el.dataset.input, el, e);
});
document.addEventListener("change", (e) => {
  const el = e.target.closest("[data-change]");
  if (el) executer(el.dataset.change, el, e);
});
document.addEventListener("keydown", (e) => { if (e.key === "Escape") fermerModal(); });

// ------------------------------------------------------------------ Départ
// On demande d'abord au serveur si l'installation est terminée : sinon, écran de premier lancement.
async function demarrer() {
  let etat = null;
  try {
    const reponse = await fetch(BASE + "/installation/etat");
    if (reponse.ok) etat = await reponse.json();
  } catch (e) { /* serveur injoignable : l'écran de connexion l'expliquera */ }
  if (etat && etat.installe === false) {
    Session.fermer();
    afficherInstallation();
    return;
  }
  if (Session.jeton && Session.utilisateur) afficherApplication();
  else afficherConnexion();
}
Session.charger();
demarrer();
