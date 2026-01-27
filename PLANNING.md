# PLANNING — App Visio (Rails + LiveKit + Whisper)

## Stack

| Composant | Choix |
|-----------|-------|
| Backend | Rails 8 |
| SFU | LiveKit (self-hosted) |
| Transcription | OpenAI Whisper API |
| Jobs | Solid Queue |
| Storage | Active Storage |
| TURN | coturn |

---

## Phase 1 — Fondations (Rails + LiveKit local) ✅

- [x] **1.1** Setup projet Rails 8
  - Auth (Devise ou custom)
  - Modèles : `User`, `Room`, `Participant`

- [x] **1.2** LiveKit en local (Docker)
  - Lancer le serveur LiveKit
  - Gem `livekit-server-sdk` pour générer les tokens

- [x] **1.3** Première visio 1-to-1
  - Page Rails avec JS LiveKit client
  - Rejoindre une room, voir sa propre caméra
  - Voir l'autre participant

---

## Phase 2 — Visio groupe fonctionnelle ✅

- [x] **2.1** UI grille vidéo
  - Afficher N participants
  - Mute/unmute micro + indicateur niveau audio
  - Camera on/off

- [x] **2.2** Screen share
  - Bouton partage d'écran
  - Affichage en tuile 2x2 dans la grille

- [x] **2.3** Gestion des rooms
  - Créer/rejoindre une room via Rails
  - Liste des participants en temps réel (sidebar)

---

## Phase 3 — Transcription (post-call)

- [ ] **3.1** Egress audio
  - Configurer LiveKit Egress (service séparé)
  - Enregistrer l'audio de la room → fichier

- [ ] **3.2** Pipeline Whisper
  - Job Rails (Solid Queue) : envoyer audio à OpenAI Whisper
  - Stocker le transcript en DB

- [ ] **3.3** Affichage transcript
  - Page pour voir le transcript d'une session passée

---

## Phase 4 — Production

- [ ] **4.1** TURN server (coturn)
  - Nécessaire pour les réseaux restrictifs
  - Config LiveKit pour utiliser TURN

- [ ] **4.2** Déploiement
  - Rails : Kamal / VPS
  - LiveKit : Docker sur VPS
  - Redis (si multi-node)

- [ ] **4.3** Storage
  - Active Storage pour les enregistrements
  - S3-compatible ou local

---

## Phase 5 — Nice to have

- [ ] **5.1** Speaker attribution (audio par participant)
- [ ] **5.2** Sous-titres live (streaming Whisper)
- [ ] **5.3** Résumé IA de la réunion

---

## Ressources

- LiveKit GitHub : https://github.com/livekit/livekit
- LiveKit Ruby SDK : https://github.com/livekit/server-sdk-ruby
- LiveKit JS Client : https://github.com/livekit/client-sdk-js
- LiveKit Egress : https://github.com/livekit/egress
- OpenAI Whisper API : https://platform.openai.com/docs/guides/speech-to-text
