#!/bin/bash
# Gera assets/textures/detail_*.png com materiais LIMPOS do TextureCraft (texturecraft-cli) e o ffmpeg.
# Sao cinzas de media 205: scripts/surface.gd multiplica pela cor do modelo, entao a paleta nao muda.
# O jogo NAO precisa deste script.
set -e
out="$(cd "$(dirname "$0")/.." && pwd)/assets/textures"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
texturecraft-cli new builtin:plane "$t/plane.tcraft" --resolution 512 >/dev/null
detail() { # nome, material, contraste
	texturecraft-cli run "$t/plane.tcraft" layer.add.fill '{}' -o "$t/$1.a.tcraft" >/dev/null
	texturecraft-cli run "$t/$1.a.tcraft" layer.fill.material "{\"material\":\"$2\"}" -o "$t/$1.tcraft" >/dev/null
	texturecraft-cli export "$t/$1.tcraft" "$t/$1" --format png --size 512 >/dev/null
	local src="$t/$1/plane_Plane_baseColor.png"
	local avg=$(ffmpeg -hide_banner -i "$src" -vf format=gray,signalstats,metadata=print -f null - 2>&1 | grep -oP 'YAVG=\K[0-9.]+')
	ffmpeg -v error -y -i "$src" -vf "format=gray,scale=256:256:flags=area,lut=y='clip((val-$avg)*$3+205,0,255)'" -frames:v 1 "$out/detail_$1.png"
	echo "detail_$1.png  ($2)"
}
detail cloth fabric 1.8
detail sheet linen 2
detail wood wood_maple 6
