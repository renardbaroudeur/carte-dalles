# carte-dalles

Dalles de calcul d'itinéraires (`.rd5`, format BRouter) pour la France, Corse comprise, et la recette qui les fabrique.
Elles servent à l'application Android gratuite Carte. Les fichiers sont dans les [versions publiées](../../releases).

Les fichiers `.lieux.zip` contiennent les parkings, les grandes routes et les lieux à voir des mêmes zones, extraits d'OpenStreetMap (`lieux.sh`).

Les fichiers `points_*.gz` contiennent les points d'intérêt de l'application Boussole, par case d'un demi-degré, extraits d'OpenStreetMap (`points-extraire.sh`). `points.index` donne leur taille et leur empreinte.

## Sources et licences

- Chemins et routes : © les contributeurs d'[OpenStreetMap](https://www.openstreetmap.org/copyright), extraits par [Geofabrik](https://download.geofabrik.de/).
- Relief : BD ALTI® 25 m de l'IGN (Licence Ouverte 2.0) en France ; ailleurs, NASA SRTM 1 seconde d'arc (SRTMGL1), domaine public, copie de l'ESA.
- Outil et profils : [BRouter](https://github.com/abrensch/brouter) 1.7.11, licence MIT (`profils/LICENCE-BROUTER`).

Les dalles et les fichiers `.lieux.zip` et `points_*.gz` sont des bases dérivées d'OpenStreetMap, sous licence [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

## Limites

Hors de France, les dalles sont vides ou incomplètes : un trajet ne peut pas passer par une région ou un pays voisin.
Fournies sans garantie. Ne vous y fiez pas pour votre sécurité.
