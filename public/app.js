// La page de Navigx. Aucune clé ni appel à l'IA ici : tout passe par le petit serveur local.
"use strict";

const TEXTES = {
  fr: {
    etapes: { idee: "L'idée", fun: "Le fun", moments: "Les moments forts", contenu: "Le contenu", plan: "Le plan", fini: "Fini !" },
    titre: "Planifie ton jeu avec Navigx",
    sous_titre: "Raconte ton idée, même floue. Navigx t'aide à en faire un vrai plan : le concept, ce qui est fun, les moments forts, la liste de contenu et les étapes pour le construire.",
    nouveau: "Commencer un nouveau jeu",
    reprendre: "Reprendre un jeu",
    sans_titre: "Jeu sans titre",
    onglet_jasette: "Jasette",
    onglet_fiche: "Ma fiche",
    placeholder: "Écris ta réponse…",
    envoyer: "Envoyer",
    reflechit: "Navigx réfléchit",
    mon_jeu: "Mon jeu",
    plan_md: "Plan (.md)",
    fichier_json: "Fichier Navigx (.json)",
    vide: "Pas encore décidé.",
    s_concept: "Le concept", s_boucle: "La boucle de jeu", s_moments: "Les moments forts",
    s_contenu: "Le contenu", s_plan: "Le plan", s_alertes: "À surveiller",
    pitch: "En une phrase", joueurs: "Joueurs", plateforme: "Plateforme", ambiance: "Ambiance",
    genres: "Jeux qui inspirent le genre", unique: "Ce qui le rend unique",
    s30: "Toutes les 30 secondes", m5: "Toutes les 5 minutes", soiree: "Pendant une soirée", rejoue: "Pourquoi on rejoue",
    surprises: "Ce qui surprend", forts: "Les moments qu'on raconte", interactions: "Avec les autres et le monde",
    s_style: "Le style visuel", rendu: "Rendu", eclairage: "Éclairage", contour: "Contour",
    rendus: { realiste: "réaliste", doux: "doux", toon: "toon (ombres en aplats)", plat: "couleurs plates", retro: "rétro", peint: "peint à la main" },
    eclairages: { matin: "matin", jour: "plein jour", soir: "soir", nuit: "nuit", interieur: "intérieur" },
    essentiel: "essentiel", plus_tard: "plus tard", coupe: "coupé",
    semaines: (n) => `${n} semaine${n > 1 ? "s" : ""}`,
    total: (n) => `Total : ${n} semaine${n > 1 ? "s" : ""} sur environ 26 (6 mois à 10 h/semaine)`,
    tester: "Test",
    cout: (u, m) => `Coût IA de cette partie : ${u.cout_usd.toFixed(2)} $ US · ${u.tours} tours · ${m}`,
    erreur_reseau: "Navigx ne répond pas. La fenêtre noire de Navigx est-elle encore ouverte ?",
    ic_bouton: "Voir à quoi ton jeu va ressembler",
    ic_encore: "Dessiner 3 autres images",
    ic_attente: "Navigx dessine 3 images de ton jeu… (environ 1 minute)",
    ic_aide: "Clique sur l'image qui ressemble le plus à TON jeu. Navigx s'en servira comme modèle pendant la construction.",
    ic_choisie: "Image choisie : Navigx vise ce look.",
    ic_cout: "Environ 0,15 $ pour 3 images.",
    pas_de_cle: "Il manque la clé API : ferme Navigx et relance Lancer-Navigx.bat pour l'entrer.",
    mode_plan: "Planifier", mode_construction: "Construire",
    c_explication: "Navigx peut construire ton jeu dans Unity, une étape du plan à la fois. Unity 6 doit être installé sur ton ordinateur. Chaque étape a un plafond de 5 $ US : rendu là, Navigx te demande avant de continuer.",
    c_pas_de_plan: "Ton plan n'a pas encore d'étapes. Finis-le dans « Planifier » d'abord.",
    c_construire: "Construire cette étape",
    c_revenir: "Revenir en arrière",
    c_sauv_titre: "Revenir à une sauvegarde (ton jeu actuel est aussi gardé, tu peux y revenir) :",
    c_sauv_vide: "Pas encore de sauvegarde : Navigx en fait une avant chaque demande.",
    c_sauv_bouton: "Revenir ici",
    c_statut: { en_cours: "Navigx construit…", plafond: "Plafond atteint", attente_ado: "À toi de jouer", erreur: "Problème", arrete: "Arrêté" },
    c_depense: (d, b, tot) => `Cette demande : ${d.toFixed(2)} $ US sur ${b.toFixed(2)} $ · total du jeu : ${tot.toFixed(2)} $`,
    c_arreter: "Arrêter", c_continuer: "Continuer (+5 $)",
    c_placeholder: "Dis à Navigx ce que tu as vu en jouant…",
    c_autre_etape: "Choisir une autre étape",
    w_etat: { demandee: "Version web : en attente de Unity…", en_cours: "Version web : Unity la fabrique (quelques minutes)…", erreur: "Version web : problème.", module_manquant: "Version web : il manque le module Web de Unity." },
    w_refaire: "Refaire la version web", w_faire: "Fabriquer la version web", w_jouer: "▶ Jouer",
    w_aide: "Clique dans le jeu pour jouer. Échap libère la souris.", w_plein: "Plein écran", w_fermer: "Fermer le jeu",
  },
  en: {
    etapes: { idee: "The idea", fun: "The fun", moments: "Highlights", contenu: "Content", plan: "The plan", fini: "Done!" },
    titre: "Plan your game with Navigx",
    sous_titre: "Tell your idea, even a vague one. Navigx helps you turn it into a real plan: the concept, the fun, the highlights, the content list and the steps to build it.",
    nouveau: "Start a new game",
    reprendre: "Continue a game",
    sans_titre: "Untitled game",
    onglet_jasette: "Chat",
    onglet_fiche: "My sheet",
    placeholder: "Type your answer…",
    envoyer: "Send",
    reflechit: "Navigx is thinking",
    mon_jeu: "My game",
    plan_md: "Plan (.md)",
    fichier_json: "Navigx file (.json)",
    vide: "Not decided yet.",
    s_concept: "The concept", s_boucle: "The game loop", s_moments: "Highlights",
    s_contenu: "Content", s_plan: "The plan", s_alertes: "Watch out",
    pitch: "In one sentence", joueurs: "Players", plateforme: "Platform", ambiance: "Mood",
    genres: "Games that inspire the genre", unique: "What makes it unique",
    s30: "Every 30 seconds", m5: "Every 5 minutes", soiree: "Over an evening", rejoue: "Why people replay",
    surprises: "Surprises", forts: "Moments people retell", interactions: "With others and the world",
    s_style: "Visual style", rendu: "Rendering", eclairage: "Lighting", contour: "Outline",
    rendus: { realiste: "realistic", doux: "soft", toon: "toon (flat shadows)", plat: "flat colors", retro: "retro", peint: "hand-painted" },
    eclairages: { matin: "morning", jour: "daylight", soir: "evening", nuit: "night", interieur: "indoor" },
    essentiel: "essential", plus_tard: "later", coupe: "cut",
    semaines: (n) => `${n} week${n > 1 ? "s" : ""}`,
    total: (n) => `Total: ${n} week${n > 1 ? "s" : ""} out of about 26 (6 months at 10 h/week)`,
    tester: "Test",
    cout: (u, m) => `AI cost of this game: US$${u.cout_usd.toFixed(2)} · ${u.tours} turns · ${m}`,
    erreur_reseau: "Navigx is not answering. Is Navigx's black window still open?",
    ic_bouton: "See what your game will look like",
    ic_encore: "Draw 3 more images",
    ic_attente: "Navigx is drawing 3 images of your game… (about 1 minute)",
    ic_aide: "Click the image that looks most like YOUR game. Navigx will use it as the model while building.",
    ic_choisie: "Chosen image: Navigx aims for this look.",
    ic_cout: "About $0.15 for 3 images.",
    pas_de_cle: "The API key is missing: close Navigx and run Lancer-Navigx.bat again to enter it.",
    mode_plan: "Plan", mode_construction: "Build",
    c_explication: "Navigx can build your game in Unity, one plan step at a time. Unity 6 must be installed on your computer. Each step has a US$5 cap: when it is reached, Navigx asks you before going on.",
    c_pas_de_plan: "Your plan has no steps yet. Finish it in “Plan” first.",
    c_construire: "Build this step",
    c_revenir: "Go back",
    c_sauv_titre: "Go back to a save (your current game is saved too, you can come back to it):",
    c_sauv_vide: "No save yet: Navigx makes one before each request.",
    c_sauv_bouton: "Go back here",
    c_statut: { en_cours: "Navigx is building…", plafond: "Cap reached", attente_ado: "Your turn to play", erreur: "Problem", arrete: "Stopped" },
    c_depense: (d, b, tot) => `This request: US$${d.toFixed(2)} of US$${b.toFixed(2)} · game total: US$${tot.toFixed(2)}`,
    c_arreter: "Stop", c_continuer: "Continue (+$5)",
    c_placeholder: "Tell Navigx what you saw while playing…",
    c_autre_etape: "Pick another step",
    w_etat: { demandee: "Web version: waiting for Unity…", en_cours: "Web version: Unity is building it (a few minutes)…", erreur: "Web version: problem.", module_manquant: "Web version: Unity's Web module is missing." },
    w_refaire: "Rebuild the web version", w_faire: "Build the web version", w_jouer: "▶ Play",
    w_aide: "Click in the game to play. Esc frees the mouse.", w_plein: "Full screen", w_fermer: "Close the game",
  },
};
const ORDRE = ["idee", "fun", "moments", "contenu", "plan", "fini"];
const SEMAINES_VISEES = 26;

const $ = (id) => document.getElementById(id);
let partie = null;
let occupe = false;

const t = () => TEXTES[partie?.langue] ?? TEXTES.fr;

function echapper(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
}
// Un peu de mise en forme : **gras** seulement.
function formater(s) {
  return echapper(s).replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>");
}

async function api(chemin, options = {}) {
  let reponse;
  try {
    reponse = await fetch(`/api/${chemin}`, { headers: { "content-type": "application/json" }, ...options });
  } catch {
    throw new Error(t().erreur_reseau);
  }
  const donnees = await reponse.json().catch(() => ({}));
  if (!reponse.ok) throw new Error(donnees.erreur || t().erreur_reseau);
  return donnees;
}

/* ---------- Accueil ---------- */

async function afficherAccueil() {
  partie = null;
  arreterSuivi();
  history.replaceState(null, "", "/");
  $("atelier").hidden = true;
  $("accueil").hidden = false;
  appliquerLangue();
  dessinerEtapes();
  try {
    const etat = await api("etat");
    if (!etat.cle_ok) montrerErreur("erreur-accueil", t().pas_de_cle);
    const liste = await api("parties");
    $("anciennes").hidden = liste.length === 0;
    $("liste-parties").innerHTML = "";
    for (const p of liste) {
      const li = document.createElement("li");
      const b = document.createElement("button");
      b.type = "button";
      b.innerHTML = `<strong>${echapper(p.titre || t().sans_titre)}</strong><small>${new Date(p.cree_le).toLocaleString()} · ${echapper(t().etapes[p.etape] ?? p.etape)}</small>`;
      b.onclick = () => ouvrirPartie(p.id);
      li.append(b);
      $("liste-parties").append(li);
    }
  } catch (e) {
    montrerErreur("erreur-accueil", e.message);
  }
}

async function nouvellePartie() {
  const bouton = $("nouveau");
  bouton.disabled = true;
  bouton.textContent = t().reflechit + "…";
  try {
    const p = await api("parties", { method: "POST" });
    montrerAtelier(p);
  } catch (e) {
    montrerErreur("erreur-accueil", e.message);
  } finally {
    bouton.disabled = false;
    bouton.textContent = t().nouveau;
  }
}

async function ouvrirPartie(id) {
  try {
    montrerAtelier(await api(`parties/${id}`));
  } catch (e) {
    montrerErreur("erreur-accueil", e.message);
  }
}

/* ---------- Atelier ---------- */

function montrerAtelier(p) {
  partie = p;
  history.replaceState(null, "", `/?partie=${p.id}`);
  $("accueil").hidden = true;
  $("atelier").hidden = false;
  $("atelier").dataset.vue = "jasette";
  chantier = null;
  web = null;
  choixEtape = false;
  choisirMode("plan");
  dessinerTout();
  $("texte").focus();
}

function dessinerTout() {
  appliquerLangue();
  dessinerEtapes();
  dessinerFil();
  dessinerFiche();
}

function appliquerLangue() {
  const x = t();
  document.documentElement.lang = partie?.langue ?? "fr";
  $("t-titre").textContent = x.titre;
  $("t-sous-titre").textContent = x.sous_titre;
  $("nouveau").textContent = x.nouveau;
  $("t-reprendre").textContent = x.reprendre;
  $("t-onglet-jasette").textContent = x.onglet_jasette;
  $("t-onglet-fiche").textContent = x.onglet_fiche;
  $("texte").placeholder = x.placeholder;
  $("envoyer").textContent = x.envoyer;
  $("dl-md").textContent = x.plan_md;
  $("dl-json").textContent = x.fichier_json;
  $("t-mode-plan").textContent = x.mode_plan;
  $("t-mode-construction").textContent = x.mode_construction;
  $("t-chantier-explication").textContent = x.c_explication;
  $("chantier-arreter").textContent = x.c_arreter;
  $("chantier-revenir").textContent = x.c_revenir;
  $("chantier-continuer").textContent = x.c_continuer;
  $("texte-chantier").placeholder = x.c_placeholder;
  $("envoyer-chantier").textContent = x.envoyer;
  $("t-jeu-aide").textContent = x.w_aide;
  $("jeu-plein-ecran").textContent = x.w_plein;
  $("jeu-fermer").textContent = x.w_fermer;
  $("web-jouer").textContent = x.w_jouer;
}

function dessinerEtapes() {
  const ol = $("etapes");
  ol.innerHTML = "";
  if (!partie) return;
  const courante = ORDRE.indexOf(partie.etape);
  ORDRE.forEach((e, i) => {
    const li = document.createElement("li");
    li.textContent = t().etapes[e];
    if (i < courante || partie.etape === "fini") li.className = "faite";
    if (i === courante && partie.etape !== "fini") li.className = "courante";
    ol.append(li);
  });
}

function dessinerFil() {
  const fil = $("fil");
  fil.innerHTML = "";
  for (const ligne of partie.affichage) {
    const div = document.createElement("div");
    div.className = `bulle ${ligne.de}`;
    div.innerHTML = formater(ligne.texte);
    fil.append(div);
  }
  if (occupe) {
    const div = document.createElement("div");
    div.className = "bulle navigx reflechit";
    div.textContent = t().reflechit;
    fil.append(div);
  }
  fil.scrollTop = fil.scrollHeight;

  const choix = $("choix");
  choix.innerHTML = "";
  const derniere = partie.affichage.at(-1);
  if (!occupe && derniere?.de === "navigx") {
    for (const c of derniere.choix ?? []) {
      const b = document.createElement("button");
      b.type = "button";
      b.textContent = c;
      b.onclick = () => envoyer(c);
      choix.append(b);
    }
  }
}

function section(titre, html) {
  const vide = !html;
  return `<section class="section-fiche${vide ? " vide" : ""}"><h3>${echapper(titre)}</h3>${html || `<p>${echapper(t().vide)}</p>`}</section>`;
}
const champs = (paires) =>
  `<dl>${paires.filter(([, v]) => v).map(([k, v]) => `<dt>${echapper(k)}</dt><dd>${echapper(v)}</dd>`).join("")}</dl>`;
const puces = (titre, items) =>
  items?.length ? `<dt>${echapper(titre)}</dt><dd><ul>${items.map((i) => `<li>${echapper(i)}</li>`).join("")}</ul></dd>` : "";

function dessinerFiche() {
  const x = t();
  const f = partie.fiche;
  $("fiche-titre").textContent = f.concept?.titre || x.mon_jeu;

  let html = "";
  html += section(x.s_concept, f.concept && champs([
    [x.pitch, f.concept.pitch], [x.joueurs, f.concept.joueurs], [x.plateforme, f.concept.plateforme],
    [x.ambiance, f.concept.ambiance], [x.genres, f.concept.genres_inspirants.join(", ")], [x.unique, f.concept.ce_qui_le_rend_unique],
  ]));
  html += section(x.s_boucle, f.boucle && champs([
    [x.s30, f.boucle.trente_secondes], [x.m5, f.boucle.cinq_minutes], [x.soiree, f.boucle.une_soiree], [x.rejoue, f.boucle.pourquoi_on_rejoue],
  ]));
  html += section(x.s_moments, f.moments && `<dl>${puces(x.surprises, f.moments.surprises)}${puces(x.forts, f.moments.moments_forts)}${puces(x.interactions, f.moments.interactions)}</dl>`);

  let style = "";
  if (f.style) {
    const s = f.style;
    const couleurs = (s.palette ?? []).filter((c) => /^#[0-9a-fA-F]{6}$/.test(c));
    style = `<p><strong>${echapper(s.direction)}</strong> : ${echapper(s.description)}</p>` +
      `<div class="palette">${couleurs.map((c) => `<span style="background:${c}" title="${c}"></span>`).join("")}</div>` +
      champs([[x.rendu, x.rendus[s.rendu] ?? s.rendu], [x.eclairage, x.eclairages[s.eclairage] ?? s.eclairage]]) +
      blocImagesCibles(x);
  } else if (f.concept) {
    // Pas encore de style dans la fiche (vieux jeux) : on peut quand même dessiner à partir de l'ambiance.
    style = blocImagesCibles(x);
  }
  html += section(x.s_style, style);

  let contenu = "";
  if (f.contenu?.length) {
    const ordre = { essentiel: 0, plus_tard: 1, coupe: 2 };
    const tries = [...f.contenu].sort((a, b) => ordre[a.priorite] - ordre[b.priorite]);
    contenu = `<ul>${tries.map((e) => `<li><span class="pastille ${e.priorite}">${echapper(x[e.priorite])}</span><strong>${echapper(e.nom)}</strong> : ${echapper(e.note)}</li>`).join("")}</ul>`;
  }
  html += section(x.s_contenu, contenu);

  let plan = "";
  if (f.plan?.length) {
    const etapes = [...f.plan].sort((a, b) => a.numero - b.numero);
    const total = etapes.reduce((s, e) => s + e.semaines, 0);
    const pct = Math.min(100, (total / SEMAINES_VISEES) * 100);
    plan = etapes.map((e) => `<div class="etape-plan"><strong>${e.numero}. ${echapper(e.titre)} · ${echapper(x.semaines(e.semaines))}</strong>${echapper(e.objectif)}<small>${echapper(x.tester)} : ${echapper(e.comment_tester)}</small>${(e.verifications ?? []).length ? `<ul class="verifs">${e.verifications.map((v) => `<li>${echapper(v)}</li>`).join("")}</ul>` : ""}</div>`).join("");
    plan += `<div class="jauge${total > SEMAINES_VISEES ? " trop" : ""}"><div style="width:${pct}%"></div></div><small>${echapper(x.total(total))}</small>`;
  }
  html += section(x.s_plan, plan);

  if (f.alertes?.length) {
    html += section(x.s_alertes, f.alertes.map((a) => `<div class="alerte">${echapper(a.texte)}</div>`).join(""));
  }
  $("fiche-contenu").innerHTML = html;

  $("dl-md").href = `/api/parties/${partie.id}/plan.md`;
  $("dl-json").href = `/api/parties/${partie.id}/plan.json`;
  const fini = partie.etape === "fini";
  $("dl-md").classList.toggle("pret", fini);
  $("dl-json").classList.toggle("pret", fini);
  $("cout").textContent = x.cout(partie.usage, partie.modele);
}

/* ---------- Image cible : 3 fausses captures du jeu, le créateur choisit ---------- */

let dessinEnCours = false;

function blocImagesCibles(x) {
  const fichiers = partie.images_cibles ?? [];
  const choisie = partie.image_cible;
  let html = `<div class="images-cibles">`;
  if (choisie != null && fichiers[choisie]) html += `<p class="ic-choisie">${echapper(x.ic_choisie)}</p>`;
  else if (fichiers.some(Boolean)) html += `<p><small>${echapper(x.ic_aide)}</small></p>`;
  html += `<div class="ic-grille">`;
  fichiers.forEach((f, i) => {
    if (!f) return;
    html += `<button type="button" class="ic-image${i === choisie ? " choisie" : ""}" data-ic="${i}">` +
      `<img src="/api/parties/${partie.id}/images-cibles/${encodeURIComponent(f)}" alt="" loading="lazy">` +
      (partie.images_cibles_directions?.[i] ? `<span>${echapper(partie.images_cibles_directions[i])}</span>` : "") + `</button>`;
  });
  html += `</div>`;
  if (dessinEnCours) html += `<p><small>${echapper(x.ic_attente)}</small></p>`;
  else if (fichiers.length < 9) {
    html += `<button type="button" class="bouton-secondaire" id="ic-dessiner">${echapper(fichiers.length ? x.ic_encore : x.ic_bouton)}</button> <small>${echapper(x.ic_cout)}</small>`;
  }
  return html + `</div>`;
}

async function dessinerImagesCibles() {
  if (dessinEnCours || !partie) return;
  dessinEnCours = true;
  $("erreur").hidden = true;
  dessinerFiche();
  const id = partie.id;
  try {
    const p = await api(`parties/${id}/images-cibles`, { method: "POST" });
    if (partie?.id === id) partie = p;
  } catch (e) {
    montrerErreur("erreur", e.message);
  } finally {
    dessinEnCours = false;
    if (partie?.id === id) dessinerFiche();
  }
}

async function choisirImageCible(n) {
  if (!partie) return;
  const numero = partie.image_cible === n ? null : n;
  try {
    partie = await api(`parties/${partie.id}/image-cible`, { method: "POST", body: JSON.stringify({ numero }) });
    dessinerFiche();
  } catch (e) {
    montrerErreur("erreur", e.message);
  }
}

async function envoyer(texte) {
  texte = texte.trim();
  if (!texte || occupe || !partie) return;
  occupe = true;
  $("erreur").hidden = true;
  $("envoyer").disabled = true;
  // Montre tout de suite le message de l'ado, avant la réponse.
  partie.affichage.push({ de: "ado", texte });
  dessinerFil();
  $("texte").value = "";
  try {
    partie = await api(`parties/${partie.id}/message`, { method: "POST", body: JSON.stringify({ texte }) });
  } catch (e) {
    partie.affichage.pop();
    $("texte").value = texte;
    montrerErreur("erreur", e.message);
  } finally {
    occupe = false;
    $("envoyer").disabled = false;
    dessinerTout();
    $("texte").focus();
  }
}

function montrerErreur(id, message) {
  const p = $(id);
  p.textContent = message;
  p.hidden = false;
}


/* ---------- Construire : Navigx bâtit le jeu dans Unity ---------- */

let chantier = null;
let web = null;
let suivi = null;
let choixEtape = false;

function arreterSuivi() {
  clearTimeout(suivi);
  suivi = null;
}

function choisirMode(mode) {
  document.querySelectorAll(".mode").forEach((b) => b.classList.toggle("actif", b.dataset.mode === mode));
  $("vue-plan").hidden = mode !== "plan";
  $("vue-construction").hidden = mode !== "construction";
  if (mode === "construction") chargerChantier();
  else arreterSuivi();
}

async function chargerChantier() {
  if (!partie) return;
  arreterSuivi();
  const id = partie.id;
  try {
    const ch = await api(`parties/${id}/construction`);
    if (partie?.id !== id) return;
    chantier = ch;
    web = ch ? await api(`parties/${id}/construction/web`) : null;
  } catch (e) {
    montrerErreur("erreur-chantier", e.message);
  }
  dessinerChantier();
  // Pendant que Navigx construit ou que Unity fabrique la version web, on suit toutes les 2 secondes.
  const webOccupe = web?.etat === "demandee" || web?.etat === "en_cours";
  if ((chantier?.statut === "en_cours" || webOccupe) && !$("vue-construction").hidden) {
    suivi = setTimeout(chargerChantier, 2000);
  }
}

function dessinerChantier() {
  const x = t();
  const vide = !chantier || choixEtape;
  $("chantier-vide").hidden = !vide;
  $("chantier").hidden = vide;
  if (vide) {
    const liste = $("liste-etapes");
    liste.innerHTML = "";
    const etapes = [...(partie.fiche.plan ?? [])].sort((a, b) => a.numero - b.numero);
    if (!etapes.length) liste.innerHTML = `<p>${echapper(x.c_pas_de_plan)}</p>`;
    for (const e of etapes) {
      const b = document.createElement("button");
      b.type = "button";
      b.innerHTML = `<strong>${e.numero}. ${echapper(e.titre)}</strong><small>${echapper(e.objectif)}</small><small>→ ${echapper(x.c_construire)}</small>`;
      b.onclick = () => actionChantier("", { etape: e.numero }, b);
      liste.append(b);
    }
    return;
  }

  const ch = chantier;
  $("chantier-statut").textContent = x.c_statut[ch.statut] ?? ch.statut;
  $("chantier-depense").textContent = x.c_depense(ch.cout_usd - (ch.debut_demande_usd ?? 0), ch.plafond_usd - (ch.debut_demande_usd ?? 0), ch.cout_usd);
  const occupeCh = ch.statut === "en_cours";
  $("chantier-arreter").hidden = !occupeCh;
  $("chantier-continuer").hidden = ch.statut !== "plafond";
  $("chantier-revenir").hidden = occupeCh || !ch.racine;
  $("envoyer-chantier").disabled = occupeCh;
  $("texte-chantier").disabled = occupeCh;

  dessinerWeb(occupeCh);

  const fil = $("fil-chantier");
  const enBas = fil.scrollHeight - fil.scrollTop - fil.clientHeight < 80;
  fil.innerHTML = "";
  for (const l of ch.journal) {
    const div = document.createElement("div");
    if (l.type === "claude" || l.type === "fini") {
      div.className = l.type === "fini" ? "bulle navigx fini" : "bulle navigx";
      div.innerHTML = formater(l.texte);
    } else if (l.type === "image") {
      div.className = "bulle navigx";
      const img = document.createElement("img");
      img.src = l.texte;
      img.alt = "";
      img.className = "capture";
      div.append(img);
    } else if (l.type === "info" && l.texte.startsWith("Toi : ")) {
      div.className = "bulle ado";
      div.textContent = l.texte.slice(6);
    } else {
      div.className = l.type === "outil" ? "ligne-outil" : l.type === "erreur" ? "ligne-erreur" : "ligne-info";
      div.textContent = l.texte;
    }
    fil.append(div);
  }
  if (occupeCh) {
    const div = document.createElement("div");
    div.className = "bulle navigx reflechit";
    div.textContent = x.c_statut.en_cours.replace("…", "");
    fil.append(div);
  } else {
    const b = document.createElement("button");
    b.type = "button";
    b.className = "bouton-secondaire autre-etape";
    b.textContent = x.c_autre_etape;
    b.onclick = () => {
      choixEtape = true;
      dessinerChantier();
    };
    fil.append(b);
  }
  if (enBas) fil.scrollTop = fil.scrollHeight;
}

function dessinerWeb(occupeCh) {
  const x = t();
  const w = web ?? { etat: "aucune", jouable: false, message: "" };
  const occupeWeb = w.etat === "demandee" || w.etat === "en_cours";
  let texte = x.w_etat[w.etat] ?? "";
  if (w.etat === "erreur" && w.message) texte = `${texte} ${w.message}`;
  $("etat-web").textContent = texte;
  $("web-jouer").hidden = !w.jouable || occupeWeb;
  $("web-fabriquer").hidden = occupeCh || occupeWeb;
  $("web-fabriquer").textContent = w.jouable ? x.w_refaire : x.w_faire;
}

function ouvrirJeu() {
  if (!partie) return;
  $("cadre-jeu").src = `/api/parties/${partie.id}/construction/jeu/index.html?v=${Date.now()}`;
  $("ecran-jeu").hidden = false;
  $("cadre-jeu").focus();
}

function fermerJeu() {
  $("ecran-jeu").hidden = true;
  $("cadre-jeu").src = "about:blank"; // arrête le jeu et libère la mémoire
}

async function actionChantier(chemin, corps, bouton) {
  if (bouton) bouton.disabled = true;
  $("erreur-chantier").hidden = true;
  try {
    chantier = await api(`parties/${partie.id}/construction${chemin}`, { method: "POST", body: JSON.stringify(corps ?? {}) });
    choixEtape = false;
    return true;
  } catch (e) {
    montrerErreur("erreur-chantier", e.message);
    return false;
  } finally {
    if (bouton) bouton.disabled = false;
    chargerChantier();
  }
}

async function montrerSauvegardes() {
  const boite = $("liste-sauvegardes");
  if (!boite.hidden) {
    boite.hidden = true;
    return;
  }
  const x = t();
  try {
    const liste = await api(`parties/${partie.id}/construction/sauvegardes`);
    boite.innerHTML = `<p><small>${echapper(liste.length ? x.c_sauv_titre : x.c_sauv_vide)}</small></p>` +
      liste.map((s) => `<div class="sauvegarde"><span><strong>${echapper(new Date(s.quand).toLocaleString())}</strong> · ${echapper(s.message)}</span>` +
        `<button type="button" class="bouton-secondaire" data-sauvegarde="${s.id}">${echapper(x.c_sauv_bouton)}</button></div>`).join("");
    boite.hidden = false;
  } catch (e) {
    montrerErreur("erreur-chantier", e.message);
  }
}

/* ---------- Capture annotée : le créateur dessine sur une image pour montrer ce qui cloche ---------- */

let imageJointe = null;   // data:image/jpeg;base64,…
let imageAnnotee = null;  // l'image de départ (sans les traits)

function ouvrirAnnotation(source) {
  const img = new Image();
  img.onload = () => {
    imageAnnotee = img;
    const toile = $("annoter-toile");
    const echelle = Math.min(1, 1600 / img.naturalWidth);
    toile.width = Math.round(img.naturalWidth * echelle);
    toile.height = Math.round(img.naturalHeight * echelle);
    toile.getContext("2d").drawImage(img, 0, 0, toile.width, toile.height);
    $("annoter").hidden = false;
  };
  img.src = source;
}

function brancherAnnotation() {
  const toile = $("annoter-toile");
  const ctx = toile.getContext("2d");
  let dessine = false;
  const point = (e) => {
    const r = toile.getBoundingClientRect();
    return [(e.clientX - r.left) * (toile.width / r.width), (e.clientY - r.top) * (toile.height / r.height)];
  };
  toile.addEventListener("pointerdown", (e) => {
    dessine = true;
    toile.setPointerCapture(e.pointerId);
    ctx.strokeStyle = "#ff2d55";
    ctx.lineWidth = Math.max(4, toile.width / 220);
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    ctx.beginPath();
    ctx.moveTo(...point(e));
  });
  toile.addEventListener("pointermove", (e) => {
    if (!dessine) return;
    ctx.lineTo(...point(e));
    ctx.stroke();
  });
  toile.addEventListener("pointerup", () => (dessine = false));
  $("annoter-effacer").onclick = () => imageAnnotee && ctx.drawImage(imageAnnotee, 0, 0, toile.width, toile.height);
  $("annoter-annuler").onclick = () => ($("annoter").hidden = true);
  $("annoter-garder").onclick = () => {
    imageJointe = toile.toDataURL("image/jpeg", 0.85);
    $("jointe-img").src = imageJointe;
    $("jointe").hidden = false;
    $("annoter").hidden = true;
    $("texte-chantier").focus();
  };
  $("jointe-retirer").onclick = () => {
    imageJointe = null;
    $("jointe").hidden = true;
  };
  $("joindre-chantier").onclick = () => $("fichier-capture").click();
  $("fichier-capture").onchange = () => {
    const f = $("fichier-capture").files?.[0];
    if (f) ouvrirAnnotation(URL.createObjectURL(f));
    $("fichier-capture").value = "";
  };
  // Coller une capture d'écran (Ctrl+V) dans la boîte de message.
  $("texte-chantier").addEventListener("paste", (e) => {
    const item = [...(e.clipboardData?.items ?? [])].find((i) => i.type.startsWith("image/"));
    if (!item) return;
    e.preventDefault();
    ouvrirAnnotation(URL.createObjectURL(item.getAsFile()));
  });
  // Cliquer sur une capture de Navigx dans le fil : on peut dessiner dessus.
  $("fil-chantier").addEventListener("click", (e) => {
    const img = e.target.closest("img.capture");
    if (img) ouvrirAnnotation(img.src);
  });
}

async function envoyerChantier() {
  const texte = $("texte-chantier").value.trim();
  if (!texte || !partie) return;
  if (await actionChantier("/message", { texte, ...(imageJointe ? { image: imageJointe } : {}) }, $("envoyer-chantier"))) {
    $("texte-chantier").value = "";
    imageJointe = null;
    $("jointe").hidden = true;
  }
}

/* ---------- Branchements ---------- */

$("logo").onclick = afficherAccueil;
$("fiche-contenu").addEventListener("click", (e) => {
  const bouton = e.target.closest("button");
  if (!bouton) return;
  if (bouton.id === "ic-dessiner") dessinerImagesCibles();
  else if (bouton.dataset.ic != null) choisirImageCible(Number(bouton.dataset.ic));
});
$("nouveau").onclick = nouvellePartie;
$("saisie").onsubmit = (e) => {
  e.preventDefault();
  envoyer($("texte").value);
};
$("texte").addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.shiftKey) {
    e.preventDefault();
    envoyer($("texte").value);
  }
});
document.querySelectorAll(".mode").forEach((b) => {
  b.onclick = () => {
    choixEtape = false;
    choisirMode(b.dataset.mode);
  };
});
$("chantier-arreter").onclick = () => actionChantier("/arreter", null, $("chantier-arreter"));
$("chantier-revenir").onclick = montrerSauvegardes;
brancherAnnotation();
$("liste-sauvegardes").addEventListener("click", async (e) => {
  const b = e.target.closest("button[data-sauvegarde]");
  if (!b) return;
  if (await actionChantier("/revenir", { sauvegarde: b.dataset.sauvegarde }, b)) $("liste-sauvegardes").hidden = true;
});
$("chantier-continuer").onclick = () => actionChantier("/continuer", null, $("chantier-continuer"));
$("web-jouer").onclick = ouvrirJeu;
$("jeu-fermer").onclick = fermerJeu;
$("jeu-plein-ecran").onclick = () => $("cadre-jeu").requestFullscreen?.();
$("web-fabriquer").onclick = async () => {
  const b = $("web-fabriquer");
  b.disabled = true;
  $("erreur-chantier").hidden = true;
  try {
    web = await api(`parties/${partie.id}/construction/web`, { method: "POST", body: "{}" });
  } catch (e) {
    montrerErreur("erreur-chantier", e.message);
  } finally {
    b.disabled = false;
    chargerChantier();
  }
};
$("saisie-chantier").onsubmit = (e) => {
  e.preventDefault();
  envoyerChantier();
};
$("texte-chantier").addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.shiftKey) {
    e.preventDefault();
    envoyerChantier();
  }
});
document.querySelectorAll(".onglet").forEach((b) => {
  b.onclick = () => {
    $("atelier").dataset.vue = b.dataset.vue;
    document.querySelectorAll(".onglet").forEach((o) => o.classList.toggle("actif", o === b));
  };
});

const idDansAdresse = new URLSearchParams(location.search).get("partie");
if (idDansAdresse) ouvrirPartie(idDansAdresse).catch(afficherAccueil);
else afficherAccueil();
