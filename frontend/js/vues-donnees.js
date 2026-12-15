"use strict";
/* Pages : tableau de bord, clients, articles.
   Les vues sont rangées dans l'objet global Vues ; les actions (clics et envois
   de formulaires) dans l'objet global Actions (voir app.js). */

const Vues = {};
const Actions = {};

const MOIS = ["Jan", "Fév", "Mar", "Avr", "Mai", "Juin", "Juil", "Août", "Sep", "Oct", "Nov", "Déc"];

// ================================================================ Tableau de bord
Vues.tableau = async (zone) => {
  const annee = nombre(new URLSearchParams(location.hash.split("?")[1] || "").get("annee")) || "";
  const d = await Api.get("/tableau-de-bord" + (annee ? `?annee=${annee}` : ""));

  const parMois = Array(12).fill(0);
  d.facture_par_mois.forEach((m) => { parMois[m.mois - 1] = nombre(m.facture); });
  const max = Math.max(...parMois, 1);
  const anneeCourante = new Date().getFullYear();

  const liste = (lignes) => lignes.length
    ? lignes.map((l) => `<tr><td>${badge(l.statut)}</td><td class="num">${esc(l.nombre)}</td>${l.total_ttc !== undefined ? `<td class="num">${fcfa(l.total_ttc)}</td>` : ""}</tr>`).join("")
    : `<tr><td class="vide" colspan="3">Aucun document</td></tr>`;

  zone.innerHTML = `
    <div class="entete">
      <div><h1>Tableau de bord</h1><div class="discret">Chiffres calculés par la base de données</div></div>
      <div class="filtres">
        <div><label for="annee">Année</label>
          <select id="annee" data-change="tableau-annee">
            ${[anneeCourante, anneeCourante - 1, anneeCourante - 2].map((a) => `<option ${a === d.annee ? "selected" : ""}>${a}</option>`).join("")}
          </select></div>
      </div>
    </div>
    <div class="grille">
      <div class="carte"><div class="etiquette">Total facturé (TTC)</div><div class="chiffre">${fcfa(d.total_facture_ttc)}</div></div>
      <div class="carte"><div class="etiquette">Total réglé</div><div class="chiffre">${fcfa(d.total_regle)}</div></div>
      <div class="carte"><div class="etiquette">Reste à encaisser</div><div class="chiffre">${fcfa(d.reste_a_encaisser)}</div></div>
      <div class="carte"><div class="etiquette">Factures en retard</div>
        <div class="chiffre" style="color:${d.factures_en_retard.nombre ? "var(--danger)" : "inherit"}">${esc(d.factures_en_retard.nombre)}</div>
        <div class="discret">${fcfa(d.factures_en_retard.montant)} à relancer</div></div>
    </div>
    <div class="deux">
      <div class="carte"><h2>Devis par statut</h2><table><tbody>${liste(d.devis_par_statut)}</tbody></table></div>
      <div class="carte"><h2>Factures par statut</h2><table><tbody>${liste(d.factures_par_statut)}</tbody></table></div>
    </div>
    <div class="carte">
      <h2>Facturé par mois en ${esc(d.annee)} (TTC)</h2>
      <div class="histo">
        ${parMois.map((v, i) => `
          <div class="col" title="${MOIS[i]} : ${fcfa(v)}">
            <div class="barre-h" style="height:${Math.round((v / max) * 100)}%"></div>
            <div class="mois">${MOIS[i]}</div>
          </div>`).join("")}
      </div>
    </div>
    <div class="carte">
      <h2>Meilleurs clients</h2>
      <div class="defile"><table>
        <thead><tr><th>Client</th><th class="num">Facturé (TTC)</th></tr></thead>
        <tbody>${d.meilleurs_clients.length
          ? d.meilleurs_clients.map((c) => `<tr><td>${esc(c.nom_client)} <span class="discret">${esc(c.code_client)}</span></td><td class="num">${fcfa(c.facture)}</td></tr>`).join("")
          : `<tr><td class="vide" colspan="2">Aucune facture émise</td></tr>`}</tbody>
      </table></div>
    </div>`;
};
Actions["tableau-annee"] = (el) => { location.hash = `#/tableau?annee=${el.value}`; };

// ===================================================================== Clients
Vues.clients = async (zone) => {
  zone.innerHTML = `
    <div class="entete">
      <div><h1>Clients</h1><div class="discret">Un client possède au moins une adresse</div></div>
      <div class="actions"><button class="btn-principal" data-act="client-nouveau">+ Nouveau client</button></div>
    </div>
    <div class="filtres">
      <div><label for="q-client">Recherche</label><input id="q-client" placeholder="Nom ou code" data-input="clients-recherche"></div>
      <div class="case"><input type="checkbox" id="archives" data-change="clients-recherche"><label for="archives">Afficher les archivés</label></div>
    </div>
    <div class="carte"><div class="defile" id="liste-clients"></div></div>`;
  await dessinerClients();
};

async function dessinerClients() {
  const q = (document.getElementById("q-client") || {}).value || "";
  const archives = (document.getElementById("archives") || {}).checked;
  const params = new URLSearchParams();
  if (q.trim()) params.set("q", q.trim());
  if (archives) params.set("inclure_archives", "true");
  const clients = await Api.get("/clients" + (params.toString() ? "?" + params : ""));
  const cible = document.getElementById("liste-clients");
  if (!cible) return;
  cible.innerHTML = `<table>
    <thead><tr><th>Code</th><th>Nom</th><th>Type</th><th>Téléphone</th><th>Email</th><th>Ville</th></tr></thead>
    <tbody>${clients.length ? clients.map((c) => `
      <tr class="cliquable" data-act="client-ouvrir" data-code="${esc(c.code_client)}">
        <td>${esc(c.code_client)}</td>
        <td>${esc(c.nom_client)} ${c.archive ? '<span class="badge b-brouillon">Archivé</span>' : ""}</td>
        <td>${esc(lib(c.type_client))}</td><td>${esc(c.telephone || "—")}</td><td>${esc(c.email || "—")}</td>
        <td>${esc((c.adresses[0] || {}).ville || "—")}</td>
      </tr>`).join("") : `<tr><td class="vide" colspan="6">Aucun client</td></tr>`}</tbody></table>`;
}

let minuterieClients = null;
Actions["clients-recherche"] = () => {
  clearTimeout(minuterieClients);
  minuterieClients = setTimeout(() => dessinerClients().catch((e) => message(e.message, true)), 250);
};

function champsAdresse(a, prefixe) {
  a = a || {};
  return `
    <div><label>Nature</label><select name="${prefixe}nature_adresse">${options(
      [["facturation", "Facturation"], ["chantier", "Chantier"], ["livraison", "Livraison"]], null, a.nature_adresse || "facturation")}</select></div>
    <div><label>Rue</label><input name="${prefixe}rue" value="${esc(a.rue)}"></div>
    <div><label>Quartier</label><input name="${prefixe}quartier" value="${esc(a.quartier)}"></div>
    <div><label>Ville</label><input name="${prefixe}ville" value="${esc(a.ville)}"></div>
    <div><label>Boîte postale</label><input name="${prefixe}boite_postale" value="${esc(a.boite_postale)}"></div>`;
}

Actions["client-nouveau"] = () => {
  ouvrirModal("Nouveau client", `
    <form data-submit="client-creer">
      <div class="champs">
        <div><label>Code client *</label><input name="code_client" required maxlength="30"></div>
        <div><label>Type *</label><select name="type_client">${options([["physique", "Personne physique"], ["morale", "Personne morale"]], null, "morale")}</select></div>
        <div class="large"><label>Nom *</label><input name="nom_client" required></div>
        <div><label>NIU</label><input name="niu_client"><div class="aide">Obligatoire pour une personne morale</div></div>
        <div><label>Téléphone</label><input name="telephone"></div>
        <div><label>Email</label><input name="email" type="email"></div>
      </div>
      <h3>Première adresse</h3>
      <div class="champs">${champsAdresse(null, "adr_")}</div>
      <div class="pied-form"><button type="button" data-act="fermer-modal">Annuler</button><button class="btn-principal">Créer</button></div>
    </form>`);
};

Actions["client-creer"] = async (f) => {
  const v = lireForm(f);
  await Api.post("/clients", {
    code_client: v.code_client, type_client: v.type_client, nom_client: v.nom_client,
    niu_client: v.niu_client, telephone: v.telephone, email: v.email,
    adresse: {
      nature_adresse: v.adr_nature_adresse, rue: v.adr_rue, quartier: v.adr_quartier,
      ville: v.adr_ville, boite_postale: v.adr_boite_postale,
    },
  });
  Cache.vider();
  fermerModal();
  message("Client créé");
  await dessinerClients();
};

async function ouvrirClient(code) {
  const c = await Api.get("/clients/" + encodeURIComponent(code));
  ouvrirModal(`Client ${c.code_client}`, `
    <form data-submit="client-modifier" data-code="${esc(c.code_client)}">
      <div class="champs">
        <div><label>Type</label><select name="type_client">${options([["physique", "Personne physique"], ["morale", "Personne morale"]], null, c.type_client)}</select></div>
        <div class="large"><label>Nom</label><input name="nom_client" required value="${esc(c.nom_client)}"></div>
        <div><label>NIU</label><input name="niu_client" value="${esc(c.niu_client)}"></div>
        <div><label>Téléphone</label><input name="telephone" value="${esc(c.telephone)}"></div>
        <div><label>Email</label><input name="email" type="email" value="${esc(c.email)}"></div>
        <div class="case"><input type="checkbox" name="archive" id="arch" ${c.archive ? "checked" : ""}><label for="arch">Client archivé</label></div>
      </div>
      <div class="pied-form">
        <button type="button" class="btn-danger" data-act="client-supprimer" data-code="${esc(c.code_client)}">Supprimer</button>
        <button class="btn-principal">Enregistrer</button>
      </div>
    </form>
    <h3>Adresses</h3>
    ${c.adresses.map((a) => `
      <form class="bloc-section" data-submit="adresse-enregistrer" data-id="${a.id_adresse}" data-code="${esc(c.code_client)}">
        <div class="champs">${champsAdresse(a, "")}</div>
        <div class="pied-form" style="margin-top:0">
          <button type="button" class="btn-danger btn-petit" data-act="adresse-supprimer" data-id="${a.id_adresse}" data-code="${esc(c.code_client)}">Supprimer</button>
          <button class="btn-petit">Enregistrer</button>
        </div>
      </form>`).join("")}
    <details><summary><strong>+ Ajouter une adresse</strong></summary>
      <form data-submit="adresse-ajouter" data-code="${esc(c.code_client)}" style="margin-top:.75rem">
        <div class="champs">${champsAdresse(null, "")}</div>
        <div class="pied-form"><button class="btn-principal btn-petit">Ajouter</button></div>
      </form>
    </details>`, true);
}

Actions["client-ouvrir"] = (el) => ouvrirClient(el.dataset.code);

Actions["client-modifier"] = async (f) => {
  const v = lireForm(f);
  await Api.put("/clients/" + encodeURIComponent(f.dataset.code), v);
  Cache.vider();
  fermerModal();
  message("Client enregistré");
  await dessinerClients();
};

Actions["client-supprimer"] = async (el) => {
  if (!confirm("Supprimer définitivement ce client ?\n(S'il a des documents, archivez-le plutôt.)")) return;
  await Api.del("/clients/" + encodeURIComponent(el.dataset.code));
  Cache.vider();
  fermerModal();
  message("Client supprimé");
  await dessinerClients();
};

Actions["adresse-enregistrer"] = async (f) => {
  await Api.put("/adresses/" + f.dataset.id, lireForm(f));
  Cache.vider();
  message("Adresse enregistrée");
  await ouvrirClient(f.dataset.code);
};
Actions["adresse-ajouter"] = async (f) => {
  await Api.post(`/clients/${encodeURIComponent(f.dataset.code)}/adresses`, lireForm(f));
  Cache.vider();
  message("Adresse ajoutée");
  await ouvrirClient(f.dataset.code);
};
Actions["adresse-supprimer"] = async (el) => {
  if (!confirm("Supprimer cette adresse ?")) return;
  await Api.del("/adresses/" + el.dataset.id);
  Cache.vider();
  message("Adresse supprimée");
  await ouvrirClient(el.dataset.code);
};

// ==================================================================== Articles
Vues.articles = async (zone) => {
  const [familles] = await Promise.all([Api.get("/familles")]);
  zone.innerHTML = `
    <div class="entete">
      <div><h1>Articles</h1><div class="discret">Catalogue des fournitures et de la main-d'œuvre</div></div>
      <div class="actions">${peut("articles") ? '<button class="btn-principal" data-act="article-nouveau">+ Nouvel article</button>' : ""}</div>
    </div>
    <div class="filtres">
      <div><label for="q-article">Recherche</label><input id="q-article" placeholder="Référence ou désignation" data-input="articles-recherche"></div>
      <div><label for="fam-article">Famille</label>
        <select id="fam-article" data-change="articles-recherche"><option value="">Toutes</option>
          ${options(familles.map((f) => [f.code_famille, f.libelle_famille]), null, "")}</select></div>
    </div>
    <div class="carte"><div class="defile" id="liste-articles"></div></div>`;
  await dessinerArticles();
};

async function dessinerArticles() {
  const q = (document.getElementById("q-article") || {}).value || "";
  const fam = (document.getElementById("fam-article") || {}).value || "";
  const params = new URLSearchParams();
  if (q.trim()) params.set("q", q.trim());
  if (fam) params.set("code_famille", fam);
  const articles = await Api.get("/articles" + (params.toString() ? "?" + params : ""));
  const cible = document.getElementById("liste-articles");
  if (!cible) return;
  cible.innerHTML = `<table>
    <thead><tr><th>Référence</th><th>Désignation</th><th>Nature</th><th>Unité</th><th>Famille</th><th class="num">Prix HT</th></tr></thead>
    <tbody>${articles.length ? articles.map((a) => `
      <tr class="${peut("articles") ? "cliquable" : ""}" ${peut("articles") ? `data-act="article-ouvrir" data-ref="${esc(a.ref_article)}"` : ""}>
        <td>${esc(a.ref_article)}</td><td>${esc(a.designation)}</td><td>${esc(lib(a.nature_article))}</td>
        <td>${esc(a.code_unite)}</td><td>${esc(a.code_famille)}</td><td class="num">${fcfa(a.prix_catalogue_ht)}</td>
      </tr>`).join("") : `<tr><td class="vide" colspan="6">Aucun article</td></tr>`}</tbody></table>`;
}

let minuterieArticles = null;
Actions["articles-recherche"] = () => {
  clearTimeout(minuterieArticles);
  minuterieArticles = setTimeout(() => dessinerArticles().catch((e) => message(e.message, true)), 250);
};

async function formulaireArticle(a) {
  const [unites, familles] = await Promise.all([Api.get("/unites"), Api.get("/familles")]);
  const edition = !!a;
  a = a || {};
  ouvrirModal(edition ? `Article ${a.ref_article}` : "Nouvel article", `
    <form data-submit="article-enregistrer" data-edition="${edition ? "1" : ""}">
      <div class="champs">
        <div><label>Référence *</label><input name="ref_article" required value="${esc(a.ref_article)}" ${edition ? "readonly" : ""}></div>
        <div class="large"><label>Désignation *</label><input name="designation" required value="${esc(a.designation)}"></div>
        <div><label>Nature *</label><select name="nature_article">${options([["fourniture", "Fourniture"], ["main_oeuvre", "Main-d'œuvre"]], null, a.nature_article || "fourniture")}</select></div>
        <div><label>Prix catalogue HT *</label><input name="prix_catalogue_ht" type="number" min="0" step="1" required value="${esc(a.prix_catalogue_ht)}"></div>
        <div><label>Unité *</label><select name="code_unite">${options(unites.map((u) => [u.code_unite, u.libelle_unite]), null, a.code_unite)}</select></div>
        <div><label>Famille *</label><select name="code_famille">${options(familles.map((f) => [f.code_famille, f.libelle_famille]), null, a.code_famille)}</select></div>
      </div>
      <div class="pied-form">
        ${edition ? `<button type="button" class="btn-danger" data-act="article-supprimer" data-ref="${esc(a.ref_article)}">Supprimer</button>` : ""}
        <button type="button" data-act="fermer-modal">Annuler</button>
        <button class="btn-principal">Enregistrer</button>
      </div>
    </form>`);
}

Actions["article-nouveau"] = () => formulaireArticle(null);
Actions["article-ouvrir"] = async (el) => formulaireArticle(await Api.get("/articles/" + encodeURIComponent(el.dataset.ref)));
Actions["article-enregistrer"] = async (f) => {
  const v = lireForm(f);
  const corps = { ...v, prix_catalogue_ht: nombre(v.prix_catalogue_ht) };
  if (f.dataset.edition) {
    delete corps.ref_article;
    await Api.put("/articles/" + encodeURIComponent(v.ref_article), corps);
  } else {
    await Api.post("/articles", corps);
  }
  fermerModal();
  message("Article enregistré");
  await dessinerArticles();
};
Actions["article-supprimer"] = async (el) => {
  if (!confirm("Supprimer cet article ?\n(Impossible s'il figure déjà dans un document.)")) return;
  await Api.del("/articles/" + encodeURIComponent(el.dataset.ref));
  fermerModal();
  message("Article supprimé");
  await dessinerArticles();
};
