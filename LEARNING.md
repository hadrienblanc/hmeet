# LEARNING — Notes et commandes utiles

## LiveKit CLI

Installer :
```bash
brew install livekit-cli
```

### Lister les rooms actives
```bash
lk room list --url http://localhost:7880 --api-key devkey --api-secret secret
```

### Ajouter un bot de test (vidéo démo)
```bash
lk room join --url ws://localhost:7880 \
  --api-key devkey --api-secret secret \
  --room <CODE_ROOM> \
  --identity "test-bot" \
  --publish-demo
```

### Retirer un participant
```bash
lk room participants remove \
  --url http://localhost:7880 \
  --api-key devkey --api-secret secret \
  -r <CODE_ROOM> -i <IDENTITY>
```

### Lister les participants d'une room
```bash
lk room participants list \
  --url http://localhost:7880 \
  --api-key devkey --api-secret secret \
  -r <CODE_ROOM>
```

---

## Docker

### Lancer LiveKit local
```bash
docker compose up -d
```

### Arrêter LiveKit
```bash
docker compose down
```

---

## Rails

### Lancer l'app
```bash
bin/dev
```

### Récupérer le code d'une room
```bash
rails runner 'puts Room.last.code'
```

---

## Tests manuels visio

1. Lancer LiveKit : `docker compose up -d`
2. Lancer Rails : `bin/dev`
3. Créer une room via l'UI
4. Ajouter des bots de test avec `lk room join --publish-demo`
5. Vérifier le nombre de participants avec `lk room list`
