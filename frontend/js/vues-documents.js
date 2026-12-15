"use strict";
/* Pages : devis, factures, avoirs. */

const STATUTS_DEVIS = ["brouillon", "envoye", "accepte", "refuse", "expire"];
const STATUTS_FACTURE = ["brouillon", "emise", "partiellement_payee", "payee", "annulee_par_avoir"];

// ---------------------------------------------------------------- Aides
function tableauLignes(doc) {
  const lignes = [];
  doc.sections.forEach((s) => {
    lignes.push(`<tr class="section"><td colspan="4">${esc(s.num_section)}. ${esc(s.titre_section)}</td></tr>`);
    s.lignes.forEach((l) => {
      const quantite = l.type_ligne === "main_oeuvre"
        ? `${esc(l.nb_jours)} j × ${esc(l.nb_personnes)} pers.`
        : esc(nombre(l.quantite));
      lignes.push(`<tr><td>${esc(l.libelle_ligne)} <span class="discret">${esc(l.ref_article)}</span></td>
        <td class="num">${quantite}</td><td class="num">${fcfa(l.pu_applique_ht)}</td><td class="num">${fcfa(l.total_ligne_ht)}</td></tr>`);
    });
    lignes.push(`<tr><td colspan="3" class="droite discret">Sous-total ${esc(s.titre_section)}</td><td class="num"><strong>${fcfa(s.sous_total_ht)}</strong></td></tr>`);
  });
  return `<div class="defile"><table>
    <thead><tr><th>Désignation</th><th class="num">Quantité</th><th class="num">PU HT</th><th class="num">Total HT</th></tr></thead>
    <tbody>${lignes.join("")}</tbody></table></div>`;
}

function blocTotaux(doc, avecReglement) {
  const remise = nombre(doc.remise);
  return `<div class="totaux">
    <div><span>Total HT</span><span>${fcfa(doc.total_lignes_ht)}</span></div>
    ${remise ? `<div><span>Remise</span><span>− ${fcfa(remise)}</span></div><div><span>HT net</span><span>${fcfa(doc.total_ht_net)}</span></div>` : ""}
    <div><span>TVA ${doc.exonere ? "(exonéré)" : esc(nombre(doc.taux_tva)) + " %"}</span><span>${fcfa(doc.montant_tva)}</span></div>
    <div class="ttc"><span>Total TTC</span><span>${fcfa(doc.total_ttc)}</span></div>
    ${avecReglement ? `<div><span>Déjà réglé</span><span>${fcfa(doc.total_regle)}</span></div>
      <div><strong>Reste à payer</strong><strong>${fcfa(doc.reste_a_payer)}</strong></div>` : ""}
  </div>`;
}

async function blocClient(doc) {
  const client = await Api.get("/clients/" + encodeURIComponent(doc.code_client));
  const adresse = (id) => {
    const a = client.adresses.find((x) => x.id_adresse === id);
    return a ? [a.rue, a.quartier, a.ville, a.boite_postale ? "BP " + a.boite_postale : null].filter(Boolean).map(esc).join(", ") : "—";
  };
  return `<div class="carte">
    <div class="deux">
      <div><div class="etiquette">Client</div><strong>${esc(client.nom_client)}</strong> <span class="discret">${esc(client.code_client)}</span>
        ${client.niu_client ? `<div class="discret">NIU ${esc(client.niu_client)}</div>` : ""}</div>
      <div><div class="etiquette">Adresse de facturation</div>${adresse(doc.id_adresse_facturation)}</div>
      <div><div class="etiquette">Adresse d'exécution</div>${doc.id_adresse_execution ? adresse(doc.id_adresse_execution) : "—"}</div>
    </div></div>`;
}

const bouton = (act, texte, classe, attrs) =>
  `<button class="${classe || ""}" data-act="${act}" ${attrs || ""}>${texte}</button>`;

// ===================================================================== Devis
Vues.devisListe = async (zone) => {
  const clients = await Cache.listeClients();
  zone.innerHTML = `
    <div class="entete">
      <div><h1>Devis</h1><div class="discret">Le numéro est attribué à l'émission</div></div>
      <div class="actions">${peut("devis") ? '<a class="btn btn-principal" href="#/devis/nouveau">+ Nouveau devis</a>' : ""}</div>
    </div>
    <div class="filtres">
      <div><label for="f-statut">Statut</label><select id="f-statut" data-change="devis-filtre">
        <option value="">Tous</option>${options(STATUTS_DEVIS.map((s) => [s, lib(s)]), null, "")}</select></div>
      <div><label for="f-client">Client</label><select id="f-client" data-change="devis-filtre">
        <option value="">Tous</option>${options(clients.map((c) => [c.code_client, c.nom_client]), null, "")}</select></div>
    </div>
    <div class="carte"><div class="defile" id="liste-devis"></div></div>`;
  await dessinerDevis();
};

async function dessinerDevis() {
  const params = new URLSearchParams();
  const s = (document.getElementById("f-statut") || {}).value;
  const c = (document.getElementById("f-client") || {}).value;
  if (s) params.set("statut", s);
  if (c) params.set("code_client", c);
  const devis = await Api.get("/devis" + (params.toString() ? "?" + params : ""));
  const clients = await Cache.listeClients();
  const nom = (code) => (clients.find((x) => x.code_client === code) || {}).nom_client || code;
  const cible = document.getElementById("liste-devis");
  if (!cible) return;
  cible.innerHTML = `<table>
    <thead><tr><th>Numéro</th><th>Client</th><th>Émis le</th><th>Statut</th><th class="num">Total TTC</th></tr></thead>
    <tbody>${devis.length ? devis.map((d) => `
      <tr class="cliquable" data-act="aller" data-hash="#/devis/${d.id_document}">
        <td>${esc(d.numero || "Brouillon n° " + d.id_document)}</td><td>${esc(nom(d.code_client))}</td>
        <td>${dateFr(d.date_emission)}</td><td>${badge(d.statut)}</td><td class="num">${fcfa(d.total_ttc)}</td>
      </tr>`).join("") : `<tr><td class="vide" colspan="5">Aucun devis</td></tr>`}</tbody></table>`;
}
Actions["devis-filtre"] = () => dessinerDevis().catch((e) => message(e.message, true));

// ------------------------------------------------------ Création d'un devis
Vues.devisNouveau = (zone) => formulaireDevis(zone, null);
Vues.devisModifier = (zone, id) => formulaireDevis(zone, id);

async function formulaireDevis(zone, id) {
  if (!peut("devis")) { zone.innerHTML = '<div class="boite-erreur">Votre rôle ne permet pas de créer un devis.</div>'; return; }
  const [clients, taux, articles, existant] = await Promise.all([
    Api.get("/clients"), Api.get("/taux-tva"), Api.get("/articles"), id ? Api.get("/devis/" + id) : null,
  ]);
  if (existant && existant.statut !== "brouillon") {
    zone.innerHTML = '<div class="boite-erreur">Seul un brouillon peut être modifié.</div>';
    return;
  }
  const parRef = {};
  articles.forEach((a) => { parRef[a.ref_article] = a; });

  const ligneVide = () => ({ ref: "", libelle: "", pu: "", qte: "1", jours: "", pers: "" });
  const etat = {
    code_client: "", id_adresse_facturation: "", id_adresse_execution: "", code_taux: (taux[0] || {}).code_taux || "",
    duree: "30", remise_type: "aucune", remise_val: "", exonere: false, motif: "",
    sections: [{ titre: "", lignes: [ligneVide()] }],
  };
  if (existant) {   // modification : on pré-remplit le formulaire avec le brouillon
    Object.assign(etat, {
      code_client: existant.code_client,
      id_adresse_facturation: String(existant.id_adresse_facturation),
      id_adresse_execution: existant.id_adresse_execution ? String(existant.id_adresse_execution) : "",
      code_taux: existant.code_taux,
      duree: String(existant.duree_validite_jours),
      remise_type: existant.taux_remise !== null ? "taux" : existant.montant_remise !== null ? "montant" : "aucune",
      remise_val: String(nombre(existant.taux_remise !== null ? existant.taux_remise : existant.montant_remise)),
      exonere: existant.exonere,
      motif: existant.motif_exoneration || "",
      sections: existant.sections.map((sec) => ({
        titre: sec.titre_section,
        lignes: sec.lignes.map((l) => ({
          ref: l.ref_article, libelle: l.libelle_ligne, pu: String(nombre(l.pu_applique_ht)),
          qte: String(nombre(l.quantite)), jours: l.nb_jours === null ? "" : String(l.nb_jours),
          pers: l.nb_personnes === null ? "" : String(l.nb_personnes),
        })),
      })),
    });
    if (etat.remise_type === "aucune") etat.remise_val = "";
  }
  const adresses = () => (clients.find((c) => c.code_client === etat.code_client) || {}).adresses || [];
  const natureDe = (l) => (parRef[l.ref] || {}).nature_article;
  const estimation = (l) => {
    const a = parRef[l.ref];
    if (!a) return 0;
    const pu = l.pu === "" ? nombre(a.prix_catalogue_ht) : nombre(l.pu);
    return Math.round(a.nature_article === "main_oeuvre" ? nombre(l.jours) * nombre(l.pers) * pu : nombre(l.qte) * pu);
  };

  const dessiner = () => {
    const adr = adresses();
    zone.innerHTML = `
      <div class="entete"><div><h1>${existant ? "Modifier le brouillon n° " + esc(id) : "Nouveau devis"}</h1>
        <div class="discret">Enregistré en brouillon. Les montants officiels sont calculés par le serveur (au franc près).</div></div></div>
      <form id="form-devis">
        <div class="carte">
          <h2>Client</h2>
          <div class="champs">
            <div><label>Client *</label><select data-rerender data-path="code_client">
              <option value="">— Choisir —</option>${options(clients.map((c) => [c.code_client, `${c.nom_client} (${c.code_client})`]), null, etat.code_client)}</select></div>
            <div><label>Adresse de facturation *</label><select data-path="id_adresse_facturation">
              <option value="">— Choisir —</option>${options(adr.map((a) => [a.id_adresse, `${lib(a.nature_adresse)} : ${[a.rue, a.ville].filter(Boolean).join(", ")}`]), null, etat.id_adresse_facturation)}</select></div>
            <div><label>Adresse d'exécution</label><select data-path="id_adresse_execution">
              <option value="">— Aucune —</option>${options(adr.map((a) => [a.id_adresse, `${lib(a.nature_adresse)} : ${[a.rue, a.ville].filter(Boolean).join(", ")}`]), null, etat.id_adresse_execution)}</select></div>
          </div>
        </div>
        <div class="carte">
          <h2>Conditions</h2>
          <div class="champs">
            <div><label>Taux de TVA *</label><select data-path="code_taux">${options(taux.map((t) => [t.code_taux, t.libelle_taux]), null, etat.code_taux)}</select></div>
            <div><label>Validité (jours) *</label><input type="number" min="1" data-path="duree" value="${esc(etat.duree)}"></div>
            <div><label>Remise</label><select data-rerender data-path="remise_type">${options([["aucune", "Aucune"], ["taux", "En pourcentage"], ["montant", "En montant (FCFA)"]], null, etat.remise_type)}</select></div>
            ${etat.remise_type !== "aucune" ? `<div><label>${etat.remise_type === "taux" ? "Taux (%)" : "Montant (FCFA)"}</label><input type="number" min="0" step="any" data-path="remise_val" value="${esc(etat.remise_val)}"></div>` : ""}
            <div class="case" style="align-self:end"><input type="checkbox" id="exo" data-rerender data-path="exonere" ${etat.exonere ? "checked" : ""}><label for="exo">Exonéré de TVA</label></div>
            ${etat.exonere ? `<div class="large"><label>Motif de l'exonération</label><input data-path="motif" value="${esc(etat.motif)}"></div>` : ""}
          </div>
        </div>
        <datalist id="liste-articles">${articles.map((a) => `<option value="${esc(a.ref_article)}">${esc(a.designation)}</option>`).join("")}</datalist>
        ${etat.sections.map((s, i) => `
          <div class="bloc-section">
            <div class="champs" style="grid-template-columns:1fr auto;align-items:end">
              <div><label>Titre de la section ${i + 1} *</label><input data-path="sections.${i}.titre" value="${esc(s.titre)}" placeholder="Ex. : Câblage"></div>
              ${etat.sections.length > 1 ? `<button type="button" class="btn-danger btn-petit" data-act="devis-retirer-section" data-s="${i}">Retirer la section</button>` : ""}
            </div>
            ${s.lignes.map((l, j) => {
              const nat = natureDe(l);
              return `<div class="ligne-saisie">
                <div><label>Article *</label><input list="liste-articles" data-rerender data-path="sections.${i}.lignes.${j}.ref" value="${esc(l.ref)}" placeholder="Référence">
                  <div class="aide">${esc((parRef[l.ref] || {}).designation || (l.ref ? "Référence inconnue" : ""))}</div></div>
                ${nat === "main_oeuvre"
                  ? `<div><label>Jours *</label><input type="number" min="1" data-path="sections.${i}.lignes.${j}.jours" value="${esc(l.jours)}"></div>
                     <div><label>Personnes *</label><input type="number" min="1" data-path="sections.${i}.lignes.${j}.pers" value="${esc(l.pers)}"></div>`
                  : `<div><label>Quantité *</label><input type="number" min="0" step="any" data-path="sections.${i}.lignes.${j}.qte" value="${esc(l.qte)}"></div><div></div>`}
                <div><label>PU HT</label><input type="number" min="0" data-path="sections.${i}.lignes.${j}.pu" value="${esc(l.pu)}" placeholder="${esc(nat ? parRef[l.ref].prix_catalogue_ht : "catalogue")}"></div>
                <div><label>Libellé</label><input data-path="sections.${i}.lignes.${j}.libelle" value="${esc(l.libelle)}" placeholder="(désignation)"></div>
                <div style="text-align:right"><span class="aide">Estimation</span><br><strong data-est="${i}.${j}">${fcfa(estimation(l))}</strong>
                  ${s.lignes.length > 1 ? `<br><button type="button" class="btn-danger btn-petit" data-act="devis-retirer-ligne" data-s="${i}" data-l="${j}">×</button>` : ""}</div>
              </div>`;
            }).join("")}
            <button type="button" class="btn-petit" data-act="devis-ajouter-ligne" data-s="${i}">+ Ligne</button>
          </div>`).join("")}
        <div class="entete">
          <button type="button" data-act="devis-ajouter-section">+ Ajouter une section</button>
          <div>Total HT estimé : <strong id="est-total">${fcfa(etat.sections.reduce((t, s) => t + s.lignes.reduce((u, l) => u + estimation(l), 0), 0))}</strong></div>
        </div>
        <div class="pied-form"><a class="btn" href="#/devis${existant ? "/" + esc(id) : ""}">Annuler</a><button class="btn-principal" id="enregistrer-devis">Enregistrer le brouillon</button></div>
      </form>`;
  };

  const definir = (chemin, valeur) => {
    const p = chemin.split(".");
    let o = etat;
    for (let k = 0; k < p.length - 1; k++) o = o[p[k]];
    o[p[p.length - 1]] = valeur;
  };
  const majEstimations = () => {
    let total = 0;
    etat.sections.forEach((s, i) => s.lignes.forEach((l, j) => {
      const e = estimation(l);
      total += e;
      const el = zone.querySelector(`[data-est="${i}.${j}"]`);
      if (el) el.textContent = fcfa(e);
    }));
    const t = zone.querySelector("#est-total");
    if (t) t.textContent = fcfa(total);
  };

  zone.oninput = (e) => {
    const chemin = e.target.dataset && e.target.dataset.path;
    if (!chemin || e.target.hasAttribute("data-rerender")) return;
    definir(chemin, e.target.type === "checkbox" ? e.target.checked : e.target.value);
    majEstimations();
  };
  zone.onchange = (e) => {
    const chemin = e.target.dataset && e.target.dataset.path;
    if (!chemin) return;
    definir(chemin, e.target.type === "checkbox" ? e.target.checked : e.target.value);
    if (chemin === "code_client") { etat.id_adresse_facturation = ""; etat.id_adresse_execution = ""; const a = adresses().find((x) => x.nature_adresse === "facturation") || adresses()[0]; if (a) etat.id_adresse_facturation = String(a.id_adresse); }
    if (e.target.hasAttribute("data-rerender")) dessiner();
    else majEstimations();
  };
  zone.onclick = (e) => {
    const el = e.target.closest("[data-act]");
    if (!el) return;
    const s = Number(el.dataset.s), l = Number(el.dataset.l);
    if (el.dataset.act === "devis-ajouter-section") etat.sections.push({ titre: "", lignes: [ligneVide()] });
    else if (el.dataset.act === "devis-retirer-section") etat.sections.splice(s, 1);
    else if (el.dataset.act === "devis-ajouter-ligne") etat.sections[s].lignes.push(ligneVide());
    else if (el.dataset.act === "devis-retirer-ligne") etat.sections[s].lignes.splice(l, 1);
    else return;
    e.stopPropagation();
    dessiner();
  };
  zone.onsubmit = async (e) => {
    e.preventDefault();
    try {
      if (!etat.code_client) throw new Error("Choisissez un client");
      if (!etat.id_adresse_facturation) throw new Error("Choisissez l'adresse de facturation");
      const sections = etat.sections.map((s, i) => {
        if (!s.titre.trim()) throw new Error(`Donnez un titre à la section ${i + 1}`);
        return {
          titre_section: s.titre.trim(),
          lignes: s.lignes.map((l, j) => {
            const a = parRef[l.ref];
            if (!a) throw new Error(`Section ${i + 1}, ligne ${j + 1} : article inconnu`);
            const mo = a.nature_article === "main_oeuvre";
            return {
              ref_article: l.ref,
              libelle_ligne: l.libelle.trim() || null,
              pu_applique_ht: l.pu === "" ? null : nombre(l.pu),
              quantite: mo ? 1 : nombre(l.qte),
              nb_jours: mo ? nombre(l.jours) : null,
              nb_personnes: mo ? nombre(l.pers) : null,
            };
          }),
        };
      });
      const corps = {
        code_client: etat.code_client,
        id_adresse_facturation: Number(etat.id_adresse_facturation),
        id_adresse_execution: etat.id_adresse_execution ? Number(etat.id_adresse_execution) : null,
        code_taux: etat.code_taux,
        duree_validite_jours: Number(etat.duree),
        taux_remise: etat.remise_type === "taux" && etat.remise_val !== "" ? nombre(etat.remise_val) : null,
        montant_remise: etat.remise_type === "montant" && etat.remise_val !== "" ? nombre(etat.remise_val) : null,
        exonere: etat.exonere,
        motif_exoneration: etat.exonere && etat.motif.trim() ? etat.motif.trim() : null,
        sections,
      };
      const b = zone.querySelector("#enregistrer-devis");
      const devis = await enCours(b, () => (existant ? Api.put("/devis/" + id, corps) : Api.post("/devis", corps)));
      message(existant ? "Brouillon modifié" : "Devis enregistré en brouillon");
      location.hash = "#/devis/" + devis.id_document;
    } catch (err) {
      message(err.message, true);
    }
  };
  dessiner();
}

// --------------------------------------------------------- Détail d'un devis
Vues.devisDetail = async (zone, id) => {
  const d = await Api.get("/devis/" + id);
  const client = await blocClient(d);
  const actions = [bouton("pdf", "PDF", "", `data-chemin="/devis/${id}/pdf"`)];
  if (peut("devis")) {
    actions.push(bouton("devis-dupliquer", "Dupliquer", "", `data-id="${id}"`));
    if (d.statut === "brouillon") {
      actions.push(`<a class="btn" href="#/devis/${id}/modifier">Modifier</a>`);
      actions.push(bouton("devis-statut", "Émettre (numéroter)", "btn-principal", `data-id="${id}" data-action="emettre"`));
      actions.push(bouton("devis-supprimer", "Supprimer", "btn-danger", `data-id="${id}"`));
    }
    if (d.statut === "envoye") {
      actions.push(bouton("devis-statut", "Marquer accepté", "btn-principal", `data-id="${id}" data-action="accepter"`));
      actions.push(bouton("devis-statut", "Marquer refusé", "btn-danger", `data-id="${id}" data-action="refuser"`));
    }
  }
  if (peut("convertir") && d.statut === "accepte") {
    actions.push(bouton("devis-convertir", "Convertir en facture", "btn-principal", `data-id="${id}"`));
  }
  zone.innerHTML = `
    <div class="entete">
      <div><a href="#/devis">← Devis</a>
        <h1>Devis ${esc(d.numero || "(brouillon n° " + d.id_document + ")")} ${badge(d.statut)}</h1>
        <div class="discret">Créé le ${dateFr(d.date_creation)} · émis le ${dateFr(d.date_emission)} · valable ${esc(d.duree_validite_jours)} jours</div></div>
      <div class="actions">${actions.join("")}</div>
    </div>
    ${client}
    <div class="carte">${tableauLignes(d)}${blocTotaux(d, false)}
      ${d.exonere ? `<p class="discret">Exonération de TVA : ${esc(d.motif_exoneration || "motif non précisé")}</p>` : ""}</div>`;
};

Actions["devis-statut"] = async (el) => {
  await Api.post(`/devis/${el.dataset.id}/${el.dataset.action}`);
  message("Devis mis à jour");
  await router();
};
Actions["devis-supprimer"] = async (el) => {
  if (!confirm("Supprimer ce brouillon ?")) return;
  await Api.del("/devis/" + el.dataset.id);
  message("Brouillon supprimé");
  location.hash = "#/devis";
};
Actions["devis-dupliquer"] = async (el) => {
  const copie = await Api.post(`/devis/${el.dataset.id}/dupliquer`);
  message("Copie créée en brouillon");
  location.hash = "#/devis/" + copie.id_document;
};
Actions["devis-convertir"] = async (el) => {
  const delai = prompt("Délai de paiement en jours (échéance de la facture) :", "30");
  if (delai === null) return;
  const f = await Api.post(`/devis/${el.dataset.id}/convertir`, { delai_paiement_jours: Math.max(0, parseInt(delai, 10) || 0) });
  message("Facture créée en brouillon");
  location.hash = "#/factures/" + f.id_document;
};
Actions.pdf = async (el) => { await Api.fichier(el.dataset.chemin, "document.pdf", true); };

// ================================================================== Factures
Vues.facturesListe = async (zone) => {
  zone.innerHTML = `
    <div class="entete"><div><h1>Factures</h1><div class="discret">Créées à partir d'un devis accepté</div></div></div>
    <div class="filtres"><div><label for="f-statut">Statut</label><select id="f-statut" data-change="factures-filtre">
      <option value="">Tous</option>${options(STATUTS_FACTURE.map((s) => [s, lib(s)]), null, "")}</select></div></div>
    <div class="carte"><div class="defile" id="liste-factures"></div></div>`;
  await dessinerFactures();
};
async function dessinerFactures() {
  const statut = (document.getElementById("f-statut") || {}).value;
  const [factures, clients] = await Promise.all([Api.get("/factures"), Cache.listeClients()]);
  const nom = (code) => (clients.find((x) => x.code_client === code) || {}).nom_client || code;
  const liste = factures.filter((f) => !statut || f.statut === statut);
  const cible = document.getElementById("liste-factures");
  if (!cible) return;
  cible.innerHTML = `<table>
    <thead><tr><th>Numéro</th><th>Client</th><th>Émise le</th><th>Échéance</th><th>Statut</th><th class="num">Total TTC</th><th class="num">Reste à payer</th></tr></thead>
    <tbody>${liste.length ? liste.map((f) => `
      <tr class="cliquable" data-act="aller" data-hash="#/factures/${f.id_document}">
        <td>${esc(f.numero || "Brouillon n° " + f.id_document)}</td><td>${esc(nom(f.code_client))}</td>
        <td>${dateFr(f.date_emission)}</td><td>${dateFr(f.date_echeance)}</td><td>${badge(f.statut)}</td>
        <td class="num">${fcfa(f.total_ttc)}</td><td class="num">${f.statut === "brouillon" ? "—" : fcfa(f.reste_a_payer)}</td>
      </tr>`).join("") : `<tr><td class="vide" colspan="7">Aucune facture</td></tr>`}</tbody></table>`;
}
Actions["factures-filtre"] = () => dessinerFactures().catch((e) => message(e.message, true));

Vues.factureDetail = async (zone, id) => {
  const f = await Api.get("/factures/" + id);
  const [client, reglements] = await Promise.all([blocClient(f), Api.get(`/factures/${id}/reglements`)]);
  const actions = [bouton("pdf", "PDF", "", `data-chemin="/factures/${id}/pdf"`)];
  if (peut("factures")) {
    if (f.statut === "brouillon") actions.push(bouton("facture-emettre", "Émettre (numéroter)", "btn-principal", `data-id="${id}"`));
    if (["emise", "partiellement_payee", "payee"].includes(f.statut)) actions.push(bouton("facture-avoir", "Créer un avoir", "btn-danger", `data-id="${id}"`));
  }
  const peutRegler = peut("factures") && ["emise", "partiellement_payee"].includes(f.statut);
  zone.innerHTML = `
    <div class="entete">
      <div><a href="#/factures">← Factures</a>
        <h1>Facture ${esc(f.numero || "(brouillon n° " + f.id_document + ")")} ${badge(f.statut)}</h1>
        <div class="discret">Créée le ${dateFr(f.date_creation)} · émise le ${dateFr(f.date_emission)} · échéance ${dateFr(f.date_echeance)}
          ${f.id_devis ? ` · issue du <a href="#/devis/${f.id_devis}">devis n° ${esc(f.id_devis)}</a>` : ""}</div></div>
      <div class="actions">${actions.join("")}</div>
    </div>
    ${f.statut === "brouillon" ? '<div class="alerte-info">Brouillon : une fois émise, la facture ne peut plus être modifiée.</div>' : ""}
    ${client}
    <div class="carte">${tableauLignes(f)}${blocTotaux(f, f.statut !== "brouillon")}</div>
    ${f.statut === "brouillon" ? "" : `
    <div class="carte"><h2>Règlements</h2>
      <div class="defile"><table>
        <thead><tr><th>Date</th><th>Mode</th><th>Référence</th><th class="num">Montant</th></tr></thead>
        <tbody>${reglements.length ? reglements.map((r) => `<tr><td>${dateFr(r.date_reglement)}</td><td>${esc(lib(r.mode_paiement))}</td><td>${esc(r.reference_paiement || "—")}</td><td class="num">${fcfa(r.montant)}</td></tr>`).join("")
          : `<tr><td class="vide" colspan="4">Aucun règlement</td></tr>`}</tbody></table></div>
      ${peutRegler ? `
      <h3>Enregistrer un règlement</h3>
      <form data-submit="reglement-ajouter" data-id="${id}">
        <div class="champs">
          <div><label>Montant (FCFA) *</label><input name="montant" type="number" min="1" max="${esc(nombre(f.reste_a_payer))}" value="${esc(nombre(f.reste_a_payer))}" required></div>
          <div><label>Date</label><input name="date_reglement" type="date" value="${aujourdhui()}"></div>
          <div><label>Mode *</label><select name="mode_paiement">${options([["especes", "Espèces"], ["virement", "Virement"], ["cheque", "Chèque"], ["mobile_money", "Mobile money"]], null, "virement")}</select></div>
          <div><label>Référence</label><input name="reference_paiement" placeholder="N° de chèque, de transaction…"></div>
        </div>
        <button class="btn-principal">Enregistrer le règlement</button>
      </form>` : ""}
    </div>`}`;
};

Actions["facture-emettre"] = async (el) => {
  if (!confirm("Émettre cette facture ? Elle recevra son numéro définitif et ne sera plus modifiable.")) return;
  await Api.post(`/factures/${el.dataset.id}/emettre`);
  message("Facture émise");
  await router();
};
Actions["facture-avoir"] = async (el) => {
  const motif = prompt("Motif de l'avoir (il annulera la facture en totalité) :");
  if (motif === null) return;
  const a = await Api.post(`/factures/${el.dataset.id}/avoir`, { motif_avoir: motif.trim() });
  message("Avoir créé en brouillon");
  location.hash = "#/avoirs/" + a.id_document;
};
Actions["reglement-ajouter"] = async (f) => {
  const v = lireForm(f);
  await Api.post(`/factures/${f.dataset.id}/reglements`, {
    montant: nombre(v.montant), date_reglement: v.date_reglement, mode_paiement: v.mode_paiement, reference_paiement: v.reference_paiement,
  });
  message("Règlement enregistré");
  await router();
};

// =================================================================== Avoirs
Vues.avoirsListe = async (zone) => {
  const [avoirs, clients] = await Promise.all([Api.get("/avoirs"), Cache.listeClients()]);
  const nom = (code) => (clients.find((x) => x.code_client === code) || {}).nom_client || code;
  zone.innerHTML = `
    <div class="entete"><div><h1>Avoirs</h1><div class="discret">Un avoir se crée depuis une facture émise</div></div></div>
    <div class="carte"><div class="defile"><table>
      <thead><tr><th>Numéro</th><th>Facture</th><th>Client</th><th>Émis le</th><th>Statut</th><th class="num">Total TTC</th></tr></thead>
      <tbody>${avoirs.length ? avoirs.map((a) => `
        <tr class="cliquable" data-act="aller" data-hash="#/avoirs/${a.id_document}">
          <td>${esc(a.numero || "Brouillon n° " + a.id_document)}</td><td>${esc(a.numero_facture || a.id_facture)}</td>
          <td>${esc(nom(a.code_client))}</td><td>${dateFr(a.date_emission)}</td><td>${badge(a.statut)}</td><td class="num">${fcfa(a.total_ttc)}</td>
        </tr>`).join("") : `<tr><td class="vide" colspan="6">Aucun avoir</td></tr>`}</tbody></table></div></div>`;
};

Vues.avoirDetail = async (zone, id) => {
  const a = await Api.get("/avoirs/" + id);
  const client = await blocClient(a);
  const actions = [bouton("pdf", "PDF", "", `data-chemin="/avoirs/${id}/pdf"`)];
  if (peut("avoirs") && a.statut === "brouillon") {
    actions.push(bouton("avoir-emettre", "Émettre (numéroter)", "btn-principal", `data-id="${id}"`));
    actions.push(bouton("avoir-supprimer", "Supprimer", "btn-danger", `data-id="${id}"`));
  }
  zone.innerHTML = `
    <div class="entete">
      <div><a href="#/avoirs">← Avoirs</a>
        <h1>Avoir ${esc(a.numero || "(brouillon n° " + a.id_document + ")")} ${badge(a.statut)}</h1>
        <div class="discret">Sur la <a href="#/factures/${a.id_facture}">facture ${esc(a.numero_facture || a.id_facture)}</a> · émis le ${dateFr(a.date_emission)}</div></div>
      <div class="actions">${actions.join("")}</div>
    </div>
    <div class="carte"><div class="etiquette">Motif</div>${esc(a.motif_avoir)}</div>
    ${client}
    <div class="carte">${tableauLignes(a)}${blocTotaux(a, false)}</div>`;
};
Actions["avoir-emettre"] = async (el) => {
  if (!confirm("Émettre cet avoir ? La facture concernée sera annulée.")) return;
  await Api.post(`/avoirs/${el.dataset.id}/emettre`);
  message("Avoir émis");
  await router();
};
Actions["avoir-supprimer"] = async (el) => {
  if (!confirm("Supprimer ce brouillon d'avoir ?")) return;
  await Api.del("/avoirs/" + el.dataset.id);
  message("Brouillon supprimé");
  location.hash = "#/avoirs";
};
