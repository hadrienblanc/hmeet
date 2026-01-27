# CLAUDE.md — hmeet

## Projet

App de visioconférence avec transcription.

## Stack

- Rails 8 (backend + pages)
- LiveKit self-hosted (SFU)
- OpenAI Whisper API (transcription)
- Solid Queue (jobs)

## Guides

| Fichier | Contenu |
|---------|---------|
| `PLANNING.md` | Roadmap et phases de développement |
| `ui.md` | Système de design (couleurs, typo, composants) |
| `screen.md` | Écrans métier et flows utilisateur |

## Règles UI

- Lire `ui.md` avant tout travail sur l'interface
- Lire `screen.md` pour comprendre les écrans à implémenter
- Minimaliste : pas d'ombre, pas de couleurs vives
- Boutons blancs → gris foncé au hover
- Mode sombre uniquement pendant la visio
