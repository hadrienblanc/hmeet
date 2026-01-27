# UI — Système de Design

> "Moins mais mieux" — Interface épurée où chaque élément a une fonction claire.
> Inspiration : GitHub, Linear, Vercel.

---

## Couleurs

### Base (mode clair — hors visio)

| Usage | Valeur |
|-------|--------|
| Fond principal | `#FFFFFF` |
| Texte principal | `gray-900` |
| Texte secondaire | `gray-500` / `gray-600` |
| Bordures | `gray-200` (subtiles) / `gray-300` (inputs) |
| Hover | `gray-50` (très léger) |
| Erreurs | `red-50` bg, `red-400` border-left |
| Succès | `green-50` bg, `green-400` border-left |

### Mode sombre (pendant la visio)

| Usage | Valeur |
|-------|--------|
| Fond | `gray-900` / `#0a0a0a` |
| Texte | `white` / `gray-100` |
| Bordures | `gray-700` |
| Hover | `gray-800` |

---

## Typographie

| Élément | Classes |
|---------|---------|
| Logo/Brand | `text-base font-semibold` |
| Titres pages | `text-2xl font-semibold text-gray-900` |
| Sous-titres | `text-sm text-gray-500` |
| Navigation | `text-sm text-gray-600` |
| Labels | `text-sm font-medium text-gray-700` |
| Body | `text-sm text-gray-900` |
| Navigation active | `text-gray-900 font-medium` (pas de couleur) |

---

## Boutons

### Primaire
```
bg-white text-gray-900 border border-gray-300
hover:bg-gray-100
text-sm px-4 py-2 rounded-md
```

### Secondaire
```
bg-transparent text-gray-600 border border-gray-200
hover:bg-gray-50 hover:text-gray-900
text-sm px-4 py-2 rounded-md
```

### Danger (quitter appel, supprimer)
```
bg-white text-red-600 border border-gray-300
hover:bg-red-50
text-sm px-4 py-2 rounded-md
```

### Bouton icône (contrôles visio)
```
bg-gray-800 text-white
hover:bg-gray-700
p-3 rounded-full
```

**Règles :**
- Pas d'ombre sur les boutons
- Pas de couleur (zéro bleu, zéro couleur vive)
- Hover = fond gris foncé, jamais de transformation/scale

---

## Inputs

```
border border-gray-300 rounded-md
text-sm px-3 py-2
focus:ring-1 focus:ring-gray-400 focus:border-gray-400
```

- Pas de focus bleu
- Pas d'ombre

---

## Composants

### Container
```
max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8
```

### Card
```
bg-white border border-gray-200 rounded-lg p-6
```
- Pas de shadow

### Toast / Notification
```
fixed top-4 right-4
bg-white border border-gray-200 rounded-lg px-4 py-3
text-sm text-gray-900
```
- Apparaît 3s puis disparaît
- Pas d'icône colorée

### Sidebar
```
w-80 bg-white border-l border-gray-200
```

---

## Espacement

| Usage | Valeur |
|-------|--------|
| Entre sections | `mb-8` |
| Entre cards | `mb-6` |
| Dans cards | `space-y-4` |
| Padding cards | `p-6` |
| Petits éléments | `space-x-2` / `space-y-2` |

---

## À éviter

- Couleurs vives multiples
- Ombres (même `shadow-sm`)
- Bordures épaisses ou colorées
- Animations/transitions
- Backgrounds colorés
- Icônes + texte dans actions secondaires
- Dégradés
- Border-radius > `rounded-lg`

---

## Principes

1. **Hiérarchie** : Blanc → gris clair → gris foncé (pas de couleur)
2. **Densité** : Maximiser contenu, minimiser décoration
3. **Cohérence** : Mêmes valeurs partout
4. **Accessibilité** : Contraste suffisant, zones cliquables généreuses
5. **Responsive** : Breakpoints `sm/md/lg`
