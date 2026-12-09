"use strict";
/* Pages : entreprise, utilisateurs, journal, exports, mon compte. */

const ROLES = [["administrateur", "Administrateur"], ["commercial", "Commercial"], ["comptable", "Comptable"]];

// =================================================================== Entreprise
Vues.entreprise = async (zone) => {
  let e = null;
  try { e = await Api.get("/entreprise"); }
  catch (err) { if (err.statut !== 404) throw err; }
  const modifiable = peut("admin");
  const ro = modifiable ? "" : "readonly";
  zone.innerHTML = `
    <div class="entete"><div><h1>Entreprise</h1>
      <div class="discret">Ces informations figurent sur les devis et factures (PDF)</div></div></div>
    ${!e ? '<div class="alerte-info">Aucune fiche entreprise : renseignez-la pour que les PDF soient complets.</div>' : ""}
    <form class="carte" data-submit="entreprise-enregistrer">
      <div class="champs">
        <div class="large"><label>Raison sociale *</label><input name="raison_sociale" required value="${esc((e || {}).raison_sociale)}" ${ro}></div>
        <div><label>Sigle</label><input name="sigle" value="${esc((e || {}).sigle)}" ${ro}></div>
        <div><label>NIU</label><input name="niu" value="${esc((e || {}).niu)}" ${ro}></div>
        <div><label>RCCM</label><input name="rccm" value="${esc((e || {}).rccm)}" ${ro}></div>
        <div class="large"><label>Coordonnées</label><textarea name="coordonnees" rows="3" ${ro}>${esc((e || {}).coordonnees)}</textarea></div>
        <div class="large"><label>Banque et RIB</label><textarea name="banque_et_rib" rows="2" ${ro}>${esc((e || {}).banque_et_rib)}</textarea></div>
        <div class="large"><label>Conditions de vente</label><textarea name="conditions" rows="3" ${ro}>${esc((e || {}).conditions)}</textarea></div>
      </div>
      ${modifiable ? '<button class="btn-principal">Enregistrer</button>' : '<div class="discret">Seul un administrateur peut modifier ces informations.</div>'}
    </form>`;
  zone.dataset.entreprise = JSON.stringify(e || {});
};
Actions["entreprise-enregistrer"] = async (f) => {
  const ancien = JSON.parse(document.getElementById("zone").dataset.entreprise || "{}");
  const v = lireForm(f);
  // Les chemins des images (logo, cachet, signature) sont conservés tels quels
  await Api.put("/entreprise", { ...v, logo: ancien.logo || null, cachet: ancien.cachet || null, signature: ancien.signature || null });
  message("Entreprise enregistrée");
  await router();
};

// ================================================================= Utilisateurs
Vues.utilisateurs = async (zone) => {
  const liste = await Api.get("/utilisateurs");
  zone.innerHTML = `
    <div class="entete"><div><h1>Utilisateurs</h1><div class="discret">Les comptes ne sont jamais supprimés : on les désactive</div></div>
      <div class="actions"><button class="btn-principal" data-act="utilisateur-nouveau">+ Nouvel utilisateur</button></div></div>
    <div class="carte"><div class="defile"><table>
      <thead><tr><th>Identifiant</th><th>Nom</th><th>Rôle</th><th>État</th></tr></thead>
      <tbody>${liste.map((u) => `
        <tr class="cliquable" data-act="utilisateur-ouvrir" data-id="${u.id_utilisateur}">
          <td>${esc(u.login)}</td><td>${esc(u.nom_utilisateur)}</td><td>${esc(lib(u.role))}</td>
          <td>${u.actif ? '<span class="badge b-accepte">Actif</span>' : '<span class="badge b-brouillon">Désactivé</span>'}</td>
        </tr>`).join("")}</tbody></table></div></div>`;
  zone.dataset.utilisateurs = JSON.stringify(liste);
};

Actions["utilisateur-nouveau"] = () => {
  ouvrirModal("Nouvel utilisateur", `
    <form data-submit="utilisateur-creer">
      <div class="champs">
        <div><label>Identifiant *</label><input name="login" required minlength="3" maxlength="50"></div>
        <div><label>Nom complet *</label><input name="nom_utilisateur" required></div>
        <div><label>Rôle *</label><select name="role">${options(ROLES, null, "commercial")}</select></div>
        <div><label>Mot de passe * (8 caractères minimum)</label><input name="mot_de_passe" type="password" minlength="8" required autocomplete="new-password"></div>
      </div>
      <div class="pied-form"><button type="button" data-act="fermer-modal">Annuler</button><button class="btn-principal">Créer</button></div>
    </form>`);
};
Actions["utilisateur-creer"] = async (f) => {
  await Api.post("/utilisateurs", lireForm(f));
  fermerModal();
  message("Utilisateur créé");
  await router();
};
Actions["utilisateur-ouvrir"] = (el) => {
  const liste = JSON.parse(document.getElementById("zone").dataset.utilisateurs || "[]");
  const u = liste.find((x) => String(x.id_utilisateur) === el.dataset.id);
  if (!u) return;
  ouvrirModal(`Utilisateur ${u.login}`, `
    <form data-submit="utilisateur-modifier" data-id="${u.id_utilisateur}">
      <div class="champs">
        <div><label>Nom complet</label><input name="nom_utilisateur" required value="${esc(u.nom_utilisateur)}"></div>
        <div><label>Rôle</label><select name="role">${options(ROLES, null, u.role)}</select></div>
        <div><label>Nouveau mot de passe</label><input name="mot_de_passe" type="password" minlength="8" autocomplete="new-password"><div class="aide">Laisser vide pour ne pas le changer</div></div>
        <div class="case" style="align-self:end"><input type="checkbox" name="actif" id="actif" ${u.actif ? "checked" : ""}><label for="actif">Compte actif</label></div>
      </div>
      <div class="pied-form"><button type="button" data-act="fermer-modal">Annuler</button><button class="btn-principal">Enregistrer</button></div>
    </form>`);
};
Actions["utilisateur-modifier"] = async (f) => {
  const v = lireForm(f);
  if (!v.mot_de_passe) delete v.mot_de_passe;
  await Api.put("/utilisateurs/" + f.dataset.id, v);
  fermerModal();
  message("Utilisateur enregistré");
  await router();
};

// ===================================================================== Journal
Vues.journal = async (zone) => {
  zone.innerHTML = `
    <div class="entete"><div><h1>Journal d'audit</h1><div class="discret">Qui a fait quoi, et quand (rempli automatiquement par la base)</div></div></div>
    <div class="filtres">
      <div><label for="j-action">Action</label><select id="j-action" data-change="journal-filtre"><option value="">Toutes</option>
        ${options(["connexion", "INSERT", "UPDATE", "DELETE"].map((a) => [a, a]), null, "")}</select></div>
      <div><label for="j-table">Table</label><input id="j-table" placeholder="ex. documents" data-input="journal-filtre"></div>
      <div><label for="j-limite">Nombre de lignes</label><select id="j-limite" data-change="journal-filtre">
        ${options([[100, "100"], [200, "200"], [500, "500"]], null, 200)}</select></div>
    </div>
    <div class="carte"><div class="defile" id="liste-journal"></div></div>`;
  await dessinerJournal();
};
async function dessinerJournal() {
  const params = new URLSearchParams();
  const action = (document.getElementById("j-action") || {}).value;
  const table = ((document.getElementById("j-table") || {}).value || "").trim();
  params.set("limite", (document.getElementById("j-limite") || {}).value || "200");
  if (action) params.set("action", action);
  if (table) params.set("table_cible", table);
  const lignes = await Api.get("/journal?" + params);
  const cible = document.getElementById("liste-journal");
  if (!cible) return;
  cible.innerHTML = `<table>
    <thead><tr><th>Date et heure</th><th>Utilisateur</th><th>Action</th><th>Table</th><th>Élément</th><th>Détail</th></tr></thead>
    <tbody>${lignes.length ? lignes.map((j) => `<tr>
      <td>${dateHeure(j.horodatage)}</td><td>${esc(j.login)}</td><td>${esc(j.action)}</td>
      <td>${esc(j.table_cible)}</td><td>${esc(j.id_cible || "")}</td><td class="discret">${esc(j.detail || "")}</td></tr>`).join("")
      : `<tr><td class="vide" colspan="6">Aucune entrée</td></tr>`}</tbody></table>`;
}
let minuterieJournal = null;
Actions["journal-filtre"] = () => {
  clearTimeout(minuterieJournal);
  minuterieJournal = setTimeout(() => dessinerJournal().catch((e) => message(e.message, true)), 300);
};

// ===================================================================== Exports
Vues.exports = async (zone) => {
  const exports = [
    ["factures", "Factures émises", "Numéro, dates, client, HT, TVA, TTC, réglé, reste à payer"],
    ["reglements", "Règlements", "Date, facture, client, montant, mode, référence"],
    ["avoirs", "Avoirs émis", "Numéro, date, client, montants"],
    ["devis", "Devis émis", "Numéro, date, client, statut, montants"],
  ];
  zone.innerHTML = `
    <div class="entete"><div><h1>Exports</h1><div class="discret">Fichiers CSV à ouvrir dans Excel (séparateur « ; »)</div></div></div>
    <div class="grille">${exports.map(([cle, titre, texte]) => `
      <div class="carte"><h2>${titre}</h2><p class="discret">${texte}</p>
        <button class="btn-principal" data-act="exporter" data-cle="${cle}">Télécharger</button></div>`).join("")}</div>`;
};
Actions.exporter = async (el) => {
  await Api.fichier(`/exports/${el.dataset.cle}.csv`, `${el.dataset.cle}.csv`, false);
  message("Export téléchargé");
};

// =================================================================== Mon compte
Actions["mon-compte"] = () => {
  const u = Session.utilisateur;
  ouvrirModal("Mon compte", `
    <p><strong>${esc(u.nom_utilisateur)}</strong> · ${esc(u.login)} · ${esc(lib(u.role))}</p>
    <h3>Changer mon mot de passe</h3>
    <form data-submit="mot-de-passe">
      <div class="champs">
        <div><label>Ancien mot de passe</label><input name="ancien_mot_de_passe" type="password" required autocomplete="current-password"></div>
        <div><label>Nouveau (8 caractères minimum)</label><input name="nouveau_mot_de_passe" type="password" minlength="8" required autocomplete="new-password"></div>
      </div>
      <div class="pied-form"><button type="button" data-act="fermer-modal">Annuler</button><button class="btn-principal">Changer</button></div>
    </form>`);
};
Actions["mot-de-passe"] = async (f) => {
  await Api.post("/auth/mot-de-passe", lireForm(f));
  fermerModal();
  message("Mot de passe modifié");
};
