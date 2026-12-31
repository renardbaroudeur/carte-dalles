#!/bin/bash
# points-extraire.sh <carte.osm.pbf> <dossier de sortie>
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d)
trap 'rm -r "$T"' EXIT
date=$(osmium fileinfo -g header.option.osmosis_replication_timestamp "$1")
# Tri large par osmium ; points.py applique ensuite les conditions exactes de Boussole.
sed 's|^|nwr/|' "$R/points.txt" > "$T/tri.txt"
osmium tags-filter "$1" -e "$T/tri.txt" -o "$T/tri.osm.pbf"
osmium export "$T/tri.osm.pbf" -f geojsonseq -x print_record_separator=false --add-unique-id=type_id -o "$T/tri.geojsonseq"
python3 -I "$R/points.py" "$T/tri.geojsonseq" "$R/points.txt" "$2" "$date"
