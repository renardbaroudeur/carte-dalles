#!/bin/bash
# relief-ign.sh <dossier des carrés NASA .hgt.zip> <départements séparés par des virgules, ou « france »>
# Remplace le relief de la NASA par la BD ALTI 25 m de l'IGN (Licence Ouverte 2.0) partout où elle existe ; la NASA reste au-delà des frontières.
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); hgt=$(cd "$1" && pwd); voulus=$2; U=https://data.geopf.fr/telechargement/resource/BDALTI
T=$(mktemp -d -p "$(dirname "$hgt")"); cd "$T"; mkdir asc tif
for p in 1 2 3 4; do curl -sSfL --retry 5 --retry-all-errors "$U?page=$p&limit=50" -o page$p.xml || [ $p -gt 2 ]; done
# Une seule édition par département, la plus récente.
grep -oh '<title>BDALTIV2_2-0_25M_ASC_LAMB93-IGN[^<]*' page*.xml | sed 's/<title>//' | sort -u | awk -F_ '{d[$(NF-1)]=$0} END{for(k in d) print d[k]}' | sort > tous.txt
if [ "$voulus" = france ]; then cp tous.txt liste.txt; attendus=96; else attendus=0; : > liste.txt; for d in ${voulus//,/ }; do grep "_D0*${d}_" tous.txt >> liste.txt; attendus=$((attendus+1)); done; fi
[ "$(wc -l < liste.txt)" = "$attendus" ] || { echo "départements : $(wc -l < liste.txt) au lieu de $attendus"; exit 1; }

departement() {
  local n=$1 u=https://data.geopf.fr/telechargement f
  curl -sSfL --retry 5 --retry-all-errors "$u/resource/BDALTI/$n" -o "$n.xml" && curl -sSfL --retry 5 --retry-all-errors "$u/download/BDALTI/$n/$n.7z" -o "$n.7z" || return 255
  echo "$(grep -o '<content>[0-9a-f]\{32\}' "$n.xml" | head -1 | cut -c10-)  $n.7z" | md5sum -c --quiet || return 255
  mkdir "asc/$n" && 7z x -y -bso0 -bsp0 -o"asc/$n" "$n.7z" && rm "$n.7z" || return 255
  find "asc/$n" -name '*.asc' > "$n.txt"; [ -s "$n.txt" ] || return 255
  gdalbuildvrt -q -a_srs EPSG:2154 -input_file_list "$n.txt" "$n.vrt" && gdal_translate -q -ot Float32 -co TILED=YES -co COMPRESS=DEFLATE "$n.vrt" "tif/$n.tif" && rm -r "asc/$n" || return 255
}
export -f departement
xargs -P 4 -I{} bash -c 'departement {}' < liste.txt
echo "départements : $(ls tif | wc -l)"
gdalbuildvrt -q france.vrt tif/*.tif

carre() { # le carré de la NASA, réécrit là où l'IGN a une altitude
  local z=$1 t; t=$(basename "$z" .SRTMGL1.hgt.zip); mkdir "$t"
  unzip -qo "$z" -d "$t" && gdal_translate -q "$t/$t.hgt" "$t/$t.tif" || return 255
  gdalwarp -q -r cubicspline -wm 256 "$2" "$t/$t.tif" || return 255
  gdal_translate -q -of SRTMHGT "$t/$t.tif" "$t/neuf.hgt" 2>/dev/null || { mkdir "$t/n"; gdal_translate -q -of SRTMHGT "$t/$t.tif" "$t/n/$t.hgt" && mv "$t/n/$t.hgt" "$t/neuf.hgt" || return 255; }
  cmp -s "$t/neuf.hgt" "$t/$t.hgt" && echo "NASA seule : $t"
  [ "$(stat -c %s "$t/neuf.hgt")" = 25934402 ] || return 255
  mv "$t/neuf.hgt" "$t/$t.hgt" && rm "$z" && (cd "$t" && zip -q "$z" "$t.hgt") && rm -r "$t"
}
export -f carre
ls "$hgt"/*.zip | xargs -P 4 -I{} bash -c 'carre {} "$PWD/france.vrt"'
cd "$hgt"; rm -r "$T"; echo "carrés réécrits : $(ls | wc -l)"
