# One independent TeX package per music font (decision A6): the unmodified
# upstream font, its SMuFL metadata and its licence, in a TDS tree.
{ lib, stdenvNoCC, fetchFromGitHub, pname, version, owner, repo, rev, hash, otf, metadata, docs }:

stdenvNoCC.mkDerivation {
  inherit pname version;
  src = fetchFromGitHub { inherit owner repo rev hash; };
  outputs = [ "out" "tex" "texdoc" ];
  passthru.tlDeps = [ ];
  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;
  installPhase = ''
    install -Dm644 -t $tex/fonts/opentype/public/${pname} ${otf}
    install -Dm644 -t $tex/tex/lualatex/${pname} ${metadata}
    install -Dm644 -t $texdoc/doc/fonts/${pname} ${lib.concatStringsSep " " docs}
    mkdir -p $out
  '';
  meta = {
    homepage = "https://github.com/${owner}/${repo}";
    license = lib.licenses.ofl;
  };
}
