# SCREEN — Écrans & Flows

> Description des écrans métier et de leur contenu.

---

## 1. Dashboard (page d'accueil)

**URL :** `/`

**Layout :** Centré, minimaliste

**Contenu :**
- Logo en haut
- Bouton principal : "Nouvelle réunion" → crée une room instantanément
- Input : "Rejoindre avec un code" + bouton "Rejoindre"
- Lien discret : "Voir l'historique"

**Comportement :**
- "Nouvelle réunion" = room créée, redirigé vers le lobby
- Pas de liste de rooms visible par défaut

---

## 2. Lobby (avant de rejoindre)

**URL :** `/rooms/:id/lobby`

**Layout :** Centré, fond clair

**Contenu :**
- Preview vidéo de sa propre caméra (grand)
- Nom de la room (si défini)
- Input : Ton nom (pré-rempli si connecté)
- Boutons : Activer/désactiver micro, Activer/désactiver caméra
- Indicateur : "Micro OK" / "Caméra OK"
- Bouton principal : "Rejoindre"

**Comportement :**
- Permissions caméra/micro demandées ici
- Preview en temps réel
- "Rejoindre" → entre dans la room

---

## 3. Room (visio en cours)

**URL :** `/rooms/:id`

**Layout :** Plein écran, fond sombre (`gray-900`)

### Zone principale : Grille vidéo
- Auto-grid qui s'adapte au nombre de participants
- 1 participant : plein écran
- 2 : côte à côte
- 3-4 : grille 2x2
- 5-9 : grille 3x3
- etc.

### Tuile participant
- Vidéo en fond
- Nom en bas à gauche (toujours visible, `text-sm text-white`)
- Indicateur micro mute (icône en bas à droite si mute)
- Bordure subtile si la personne parle (`border-2 border-white`)

### Barre de contrôles (fixe en bas, centrée)
```
[Micro] [Caméra] [Partage écran] [Chat] [Participants] [Quitter]
```
- Boutons ronds, icônes blanches sur fond `gray-800`
- Micro/Caméra : toggle on/off (barré si off)
- Quitter : fond `red-600`

### Sidebar Chat (à droite, toggle)
- Header : "Chat" + bouton fermer
- Liste messages : nom + message + heure
- Input en bas : "Envoyer un message"

### Sidebar Participants (à droite, toggle)
- Header : "Participants (N)" + bouton fermer
- Liste : Avatar initiales + Nom + indicateurs micro/caméra

### Screen share actif
- L'écran partagé prend la zone principale
- Participants en miniatures en bas (bande horizontale)
- Badge "Partage en cours" sur le participant qui partage

### Toasts
- Position : haut droite
- Messages : "X a rejoint", "X a quitté", "X partage son écran"
- Durée : 3s

---

## 4. Post-call (après l'appel)

**URL :** `/rooms/:id/summary`

**Layout :** Container centré, fond clair

**Contenu :**
- Titre : "Réunion terminée"
- Métadonnées :
  - Durée : "45 min"
  - Participants : liste des noms
  - Date/heure
- Section Transcript :
  - Header : "Transcription"
  - Texte complet avec timestamps
  - Si en cours : "Transcription en cours..." avec spinner
- Actions :
  - "Copier le transcript"
  - "Télécharger (.txt)"
  - "Retour à l'accueil"

---

## 5. Historique

**URL :** `/history`

**Layout :** Container, liste

**Contenu :**
- Titre : "Historique des réunions"
- Liste :
  - Date/heure
  - Durée
  - Nombre de participants
  - Lien vers summary (si transcript dispo)
- État vide : "Aucune réunion pour l'instant"

---

## 6. Auth (si besoin)

**URL :** `/login`, `/signup`

**Layout :** Centré, minimaliste

**Contenu :**
- Logo
- Formulaire simple (email + password)
- Bouton principal
- Lien secondaire (switch login/signup)

---

## Navigation globale

**Hors visio :**
- Header minimal : Logo (gauche) + Avatar/Menu (droite)
- Pas de nav complexe

**En visio :**
- Pas de header, plein écran
- Seule la barre de contrôles en bas

---

## Responsive

| Breakpoint | Adaptation |
|------------|------------|
| Mobile | Grille 1 colonne, contrôles compacts, sidebar en overlay |
| Tablet | Grille 2 colonnes |
| Desktop | Grille auto, sidebars latérales |

---

## États

### Room vide (tu es seul)
- Ta vidéo en plein écran
- Message : "En attente d'autres participants..."
- Lien de partage visible

### Caméra off
- Fond `gray-800`
- Initiales au centre (grand)

### Erreur connexion
- Message centré : "Impossible de se connecter"
- Bouton : "Réessayer"

### Transcript en cours
- Spinner + "Transcription en cours..."
- Progress si possible
