#!/bin/bash
# fabriquer.sh <nom> <chemins geofabrik, séparés par des virgules> <lat min> <lat max> <lon min> <lon max> : dalles dans <nom>/segments
# IGN : départements dont le relief vient de la BD ALTI, ou « france » ; vide, relief de la NASA seul.
# MEM (défaut 12G) : mémoire de Java ; DENSE (défaut true) : tables larges.
set -euo pipefail
R=$(cd "$(dirname "$0")" && pwd); P=$R/profils; nom=$1 geo=$2 a0=$3 a1=$4 o0=$5 o1=$6; MEM=${MEM:-12G} DENSE=${DENSE:-true}
mkdir "$nom"; cd "$nom"; mkdir hgt bef nodetiles waytiles nodes55 waytiles55 unodes55 segments outil
prend() { curl -sSfL --retry 5 --retry-all-errors -o "$1" "$2"; }

prend outil.zip https://github.com/abrensch/brouter/releases/download/v1.7.11/brouter-1.7.11.zip
echo "d90c0849020d93bec4e0c194f5904b65b768db7a1af72cac3390d9cde7b2693e  outil.zip" | sha256sum -c
unzip -qo outil.zip -d outil; rm outil.zip
B=$PWD/outil/brouter-1.7.11; CP="$B/brouter-1.7.11-all.jar:$B/lib/*"
lance() { echo "== $1 $(date -u +%H:%M:%S)"; local c=$1; shift; java -Xmx$MEM -DuseDenseMaps=$DENSE -Ddeletetmpfiles=true -DskipEncodingCheck=true -cp "$CP" btools.mapcreator.$c "$@" >"$c.log" 2>&1 || { tail -30 "$c.log"; exit 1; }; df -h . | tail -1; }

# Relief : un carré absent (404) est de la mer ; toute autre erreur arrête tout.
relief() {
  local lat=$1 lon=$2 t c
  t=$(printf 'N%02d%s%03d' "$lat" "$([ "$lon" -lt 0 ] && echo W || echo E)" "${lon#-}")
  c=$(curl -sSL --retry 5 --retry-all-errors -o "hgt/$t.zip" -w '%{http_code}' "https://step.esa.int/auxdata/dem/SRTMGL1/$t.SRTMGL1.hgt.zip") || return 255
  case $c in 200) unzip -tq "hgt/$t.zip" >/dev/null;; 404) rm "hgt/$t.zip"; echo "mer $t";; *) echo "échec $t $c"; return 255;; esac
}
export -f relief
for ((a=a0;a<a1;a++)); do for ((o=o0;o<o1;o++)); do echo "$a $o"; done; done | xargs -P 4 -L 1 bash -c 'relief "$@"' _
echo "carrés de relief : $(ls hgt | wc -l)"
[ -z "${IGN:-}" ] || bash "$R/relief-ign.sh" hgt "$IGN"
for ((a=(a0/5)*5;a<a1;a+=5)); do for ((o=((o0+180)/5)*5-180;o<o1;o+=5)); do
  lance ElevationRasterTileConverter "$(printf 'srtm_%02d_%02d' $(((o+180)/5+1)) $(((60-a)/5)))" hgt bef 1; done; done
rm -r hgt; ls -l bef

n=0
for g in ${geo//,/ }; do n=$((n+1))
  prend "carte$n.osm.pbf" "https://download.geofabrik.de/$g-latest.osm.pbf"
  prend carte.md5 "https://download.geofabrik.de/$g-latest.osm.pbf.md5"
  echo "$(cut -d' ' -f1 carte.md5)  carte$n.osm.pbf" | md5sum -c
done
# Plusieurs régions : réunies sans doublon, pour que les chemins se rejoignent à leur limite.
if [ $n -gt 1 ]; then osmium merge carte[0-9]*.osm.pbf -o carte.osm.pbf; rm carte[0-9]*.osm.pbf; else mv carte1.osm.pbf carte.osm.pbf; fi
ls -l carte.osm.pbf

lance OsmFastCutter "$P/lookups.dat" nodetiles waytiles nodes55 waytiles55 bordernids.dat relations.dat restrictions.dat "$P/all.brf" "$P/trekking.brf" "$P/softaccess.brf" carte.osm.pbf
rm carte.osm.pbf
[ -n "$(ls restrictions55)" ] || { echo "interdictions de tourner absentes"; exit 1; }
lance PosUnifier nodes55 unodes55 bordernids.dat bordernodes.dat bef
lance WayLinker unodes55 waytiles55 bordernodes.dat restrictions.dat "$P/lookups.dat" "$P/all.brf" segments rd5
echo "== fin $(date -u +%H:%M:%S)"
ls segments/*.rd5 >/dev/null
( cd segments; sha256sum *.rd5 > "SHA256SUMS-$nom"; ls -l )
