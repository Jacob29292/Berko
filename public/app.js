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
    essentiel: "essentiel", plus_tard: "plus tard", coupe: "coupé",
    semaines: (n) => `${n} semaine${n > 1 ? "s" : ""}`,
    total: (n) => `Total : ${n} semaine${n > 1 ? "s" : ""} sur environ 26 (6 mois à 10 h/semaine)`,
    tester: "Test",
    cout: (u, m) => `Coût IA de cette partie : ${u.cout_usd.toFixed(2)} $ US · ${u.tours} tours · ${m}`,
    erreur_reseau: "Navigx ne répond pas. La fenêtre noire de Navigx est-elle encore ouverte ?",
    pas_de_cle: "Il manque la clé API : ferme Navigx et relance Lancer-Navigx.bat pour l'entrer.",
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
    essentiel: "essential", plus_tard: "later", coupe: "cut",
    semaines: (n) => `${n} week${n > 1 ? "s" : ""}`,
    total: (n) => `Total: ${n} week${n > 1 ? "s" : ""} out of about 26 (6 months at 10 h/week)`,
    tester: "Test",
    cout: (u, m) => `AI cost of this game: US$${u.cout_usd.toFixed(2)} · ${u.tours} turns · ${m}`,
    erreur_reseau: "Navigx is not answering. Is Navigx's black window still open?",
    pas_de_cle: "The API key is missing: close Navigx and run Lancer-Navigx.bat again to enter it.",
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
    plan = etapes.map((e) => `<div class="etape-plan"><strong>${e.numero}. ${echapper(e.titre)} · ${echapper(x.semaines(e.semaines))}</strong>${echapper(e.objectif)}<small>${echapper(x.tester)} : ${echapper(e.comment_tester)}</small></div>`).join("");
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

/* ---------- Branchements ---------- */

$("logo").onclick = afficherAccueil;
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
document.querySelectorAll(".onglet").forEach((b) => {
  b.onclick = () => {
    $("atelier").dataset.vue = b.dataset.vue;
    document.querySelectorAll(".onglet").forEach((o) => o.classList.toggle("actif", o === b));
  };
});

const idDansAdresse = new URLSearchParams(location.search).get("partie");
if (idDansAdresse) ouvrirPartie(idDansAdresse).catch(afficherAccueil);
else afficherAccueil();
