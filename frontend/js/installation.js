"use strict";
/* Écran de premier lancement : informations de l'entreprise, puis compte administrateur.
   Affiché seulement tant qu'aucun utilisateur n'existe (GET /installation/etat). */

function afficherInstallation() {
  fermerModal();
  document.getElementById("racine").innerHTML = `
    <div class="connexion"><div class="carte carte-installation">
      <h1>Bienvenue dans Factures &amp; Devis</h1>
      <p class="discret">Configuration initiale, en deux étapes. Vous pourrez tout modifier ensuite dans l'application.</p>
      <div class="etapes" aria-hidden="true"><span class="etape actif" id="inst-barre-1"></span><span class="etape" id="inst-barre-2"></span></div>

      <form data-submit="installer" id="form-installation">
        <div id="inst-etape1">
          <h2>1. Votre entreprise</h2>
          <p class="discret">Ces informations figureront sur vos devis et vos factures (PDF).</p>
          <div class="champs">
            <div class="large"><label for="i-raison">Raison sociale *</label><input id="i-raison" name="raison_sociale" required maxlength="200" autofocus></div>
            <div><label for="i-sigle">Sigle</label><input id="i-sigle" name="sigle" maxlength="50"></div>
            <div><label for="i-niu">NIU</label><input id="i-niu" name="niu" maxlength="50"></div>
            <div><label for="i-rccm">RCCM</label><input id="i-rccm" name="rccm" maxlength="50"></div>
            <div class="large"><label for="i-coord">Coordonnées</label><textarea id="i-coord" name="coordonnees" rows="3" placeholder="Adresse, téléphone, e-mail"></textarea></div>
            <div class="large"><label for="i-banque">Banque et RIB</label><textarea id="i-banque" name="banque_et_rib" rows="2"></textarea></div>
            <div class="large"><label for="i-cond">Conditions de vente</label><textarea id="i-cond" name="conditions" rows="2" placeholder="Paiement à réception de la facture."></textarea></div>
          </div>
          <div class="aide">Le logo, le cachet et la signature s'ajouteront plus tard.</div>
          <div class="actions-installation"><button type="button" class="btn-principal" data-act="installation-suivant">Suivant</button></div>
        </div>

        <div id="inst-etape2" class="cache">
          <h2>2. Compte administrateur</h2>
          <p class="discret">Ce compte gère l'entreprise, les utilisateurs et les réglages. Retenez bien le mot de passe.</p>
          <div class="champs">
            <div><label for="i-login">Identifiant *</label><input id="i-login" name="login" value="admin" required minlength="3" maxlength="50" autocomplete="username"></div>
            <div><label for="i-nom">Nom complet *</label><input id="i-nom" name="nom_utilisateur" required maxlength="100" autocomplete="name"></div>
            <div><label for="i-mdp">Mot de passe * (8 caractères minimum)</label><input id="i-mdp" name="mot_de_passe" type="password" required minlength="8" autocomplete="new-password"></div>
            <div><label for="i-mdp2">Confirmer le mot de passe *</label><input id="i-mdp2" name="confirmation" type="password" required minlength="8" autocomplete="new-password"></div>
          </div>
          <div class="actions-installation">
            <button type="button" data-act="installation-retour">Retour</button>
            <button class="btn-principal">Terminer l'installation</button>
          </div>
        </div>
      </form>
    </div></div>`;
}
window.afficherInstallation = afficherInstallation;

function etapeInstallation(numero) {
  document.getElementById("inst-etape1").classList.toggle("cache", numero !== 1);
  document.getElementById("inst-etape2").classList.toggle("cache", numero !== 2);
  document.getElementById("inst-barre-2").classList.toggle("actif", numero === 2);
  const premier = document.getElementById(numero === 1 ? "i-raison" : "i-nom");
  if (premier) premier.focus();
}

Actions["installation-suivant"] = () => {
  const champ = document.getElementById("i-raison");
  champ.value = champ.value.trim();
  if (!champ.reportValidity()) return;
  etapeInstallation(2);
};
Actions["installation-retour"] = () => etapeInstallation(1);

Actions.installer = async (f) => {
  const v = lireForm(f);
  if (v.mot_de_passe !== v.confirmation) {
    message("Les deux mots de passe ne correspondent pas.", true);
    return;
  }
  delete v.confirmation;
  try {
    const reponse = await appeler("POST", "/installation", v, { sansDeconnexion: true });
    Session.ouvrir(reponse);
    Cache.vider();
    location.hash = "#/tableau";
    afficherApplication();
    message("Installation terminée. Bienvenue !");
  } catch (e) {
    if (e.statut === 409) {          // quelqu'un a déjà terminé l'installation
      message(e.message, true);
      afficherConnexion();
      return;
    }
    throw e;
  }
};
