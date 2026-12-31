#!/bin/bash
# lieux-extraire.sh <carte.osm.pbf> <dalles> <dossier de sortie>
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d)
trap 'rm -r "$T"' EXIT
date=$(osmium fileinfo -g header.option.osmosis_replication_timestamp "$1" || true)
# Tri large par osmium ; lieux.py applique ensuite les conditions exactes de Carte.
osmium tags-filter "$1" -o "$T/tri.osm.pbf" nwr/amenity=parking,monastery,shelter,drinking_water w/highway=motorway,trunk,primary,motorway_link,trunk_link,primary_link \
  nwr/natural=water,spring,gorge,beach,cape,peak,volcano,saddle,rock,stone,cliff,arch,cave_entrance n/natural=tree nwr/waterway=waterfall n/mountain_pass=yes \
  nwr/historic nwr/building=chapel nwr/man_made=watermill,windmill nwr/wetland=bog,fen nwr/leisure=nature_reserve n/leisure=picnic_table nwr/tourism=viewpoint,alpine_hut,wilderness_hut,picnic_site \
  n/place=city,town,village,hamlet,locality,suburb,isolated_dwelling
osmium export "$T/tri.osm.pbf" -f geojsonseq -x print_record_separator=false --add-unique-id=type_id -o "$T/tri.geojsonseq"
python3 -I "$R/lieux.py" "$T/tri.geojsonseq" "$R/lieux.txt" "$2" "$3" "$date"
