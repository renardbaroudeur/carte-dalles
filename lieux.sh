#!/bin/bash
# lieux.sh <nom> <chemins geofabrik, séparés par des virgules> <dalles, séparées par des virgules> : parkings, grandes routes et lieux dans <nom>/lieux
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); nom=$1 geo=$2 dalles=$3
mkdir "$nom"; cd "$nom"; mkdir lieux
prend() { curl -sSfL --retry 5 --retry-all-errors -o "$1" "$2"; }
n=0
for g in ${geo//,/ }; do n=$((n+1))
  prend "carte$n.osm.pbf" "https://download.geofabrik.de/$g-latest.osm.pbf"
  prend carte.md5 "https://download.geofabrik.de/$g-latest.osm.pbf.md5"
  echo "$(cut -d' ' -f1 carte.md5)  carte$n.osm.pbf" | md5sum -c
done
if [ $n -gt 1 ]; then osmium merge carte[0-9]*.osm.pbf -o carte.osm.pbf; else mv carte1.osm.pbf carte.osm.pbf; fi
bash "$R/lieux-extraire.sh" carte.osm.pbf "$dalles" lieux
( cd lieux; sha256sum *.zip > "SHA256SUMS-lieux-$nom"; ls -l )
