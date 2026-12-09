<img src="logo.png" alt="" width="96" align="right">

# RecettesMieuxFaites

Addon WoW Forever : range la liste des recettes de la fenêtre des métiers. Clic droit sur une
recette pour l'ignorer ou la ranger dans une catégorie à vous ; les recettes qui ne vous servent
plus descendent en bas, celles que vous craftez souvent remontent en haut.

## Fonctionnalités

- **Ignorer une recette** (clic droit) : elle passe dans une section « Ignorées » en bas de la
  liste, au titre grisé. Une case « Afficher les ignorées » dans le menu Filtre masque la section.
- **Catégories à vous** (clic droit > Ranger dans) : créez « Cuir tribal », « Commissions
  d'artisanat »… Elles s'affichent en haut, sous les Favoris. Clic droit sur une catégorie pour la
  renommer ; vers un nom qui existe déjà, les deux sont fusionnées.
- **Clic sur un composant** de la recette affichée : va à la recette du métier ouvert qui le
  fabrique, déplie sa catégorie et la fait défiler jusqu'à elle.
- **Catégories repliées** : elles restent repliées après un craft ou un point de compétence (le
  jeu les rouvrait).
- Une étoile devant « Favoris ».
- **Druide et chaman** : Créer et Tout créer quittent d'abord la forme animale ou de loup fantôme,
  au lieu de « Vous n'avez pas la bonne forme ».
- Interface en français. Les catégories et recettes ignorées sont communes à tous vos
  personnages.

## Installation

1. Copier le dossier `RecettesMieuxFaites` dans `<dossier du jeu>/_forever_/Interface/AddOns/`.
2. Relancer le jeu.

Pour développer depuis le dépôt sans copie, un lien suffit (macOS) :

```sh
ln -sfn ~/git/perso/wow-addons/recettes-mieux-faites/RecettesMieuxFaites "/Applications/World of Warcraft/_forever_/Interface/AddOns/RecettesMieuxFaites"
```

## Développement

Lua 5.1, comme le jeu.

```sh
luacheck .                                                                                  # 0 avertissement attendu
for f in RecettesMieuxFaites/*.lua; do luajit -b "$f" /dev/null || echo "SYNTAX $f"; done  # syntaxe Lua 5.1
```

## Licence

MIT, voir [LICENSE](LICENSE).
