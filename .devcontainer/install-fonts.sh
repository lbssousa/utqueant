#!/bin/sh
# Installs Bravura and Leland as two independent TeX packages, from the same
# revisions as flake.nix.
set -eu
tree=$(kpsewhich -var-value TEXMFLOCAL)

fetch() { # url, sha256, destination
  mkdir -p "$(dirname "$3")"
  curl -fsSL --retry 3 -o "$3" "$1"
  echo "$2  $3" | sha256sum -c -
}

bravura=https://raw.githubusercontent.com/steinbergmedia/bravura/37b194378b710cc40e406ab6c4b07608bb9548ae/redist
fetch $bravura/otf/Bravura.otf cdf0f893ee1fdb64b7f6713d71ee0dcfc349c0ac01429a8e451b01a9e79f5f3b "$tree/fonts/opentype/public/bravura/Bravura.otf"
fetch $bravura/Bravura.json 489fb4d734fc0b72a3cc601b50ebdf0bf8c57802ab9893e52ce030b86bf2ce11 "$tree/tex/lualatex/bravura/Bravura.json"
fetch $bravura/OFL.txt c24929be7028026a65ee8894da1e3c36d2a4ccce0548d9ba8ba64509f46319ee "$tree/doc/fonts/bravura/OFL.txt"

leland=https://raw.githubusercontent.com/MuseScoreFonts/Leland/d91cf5d21045e2c294541676ad386b7ffb4ac881
fetch $leland/Leland.otf 293788a40584b1908e3a0f219833f6a13e9a1aaf671e08fd26ad18fad2631b35 "$tree/fonts/opentype/public/leland/Leland.otf"
fetch $leland/leland_metadata.json 41a3dcd41aac3e0512aaceacec6147a4fcb8bae6002bbab6c1055987c5f84f79 "$tree/tex/lualatex/leland/leland_metadata.json"
fetch $leland/LICENSE.txt 5267f6c8e8bac5b78ac024be1bc6e325eb3621485647902fb684cc41e22ffc11 "$tree/doc/fonts/leland/LICENSE.txt"

mktexlsr "$tree"
