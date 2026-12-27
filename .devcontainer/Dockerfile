# Development image for hosts without Nix. It mirrors flake.nix: the same TeX
# packages, and the same revisions of the music fonts. Update both together.
FROM docker.io/texlive/texlive:latest-small@sha256:928a50af54860e9b1d16e60baaff96d3ad8249bccdf8af1bbf3bf86b5472649e

# A dated snapshot, so that the image keeps building after TeX Live moves on.
ARG TLNET=https://texlive.info/tlnet-archive/2026/12/20/tlnet

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git just poppler-utils \
 && rm -rf /var/lib/apt/lists/*

RUN tlmgr --repository "$TLNET" install \
      collection-latexrecommended ctablestack ebgaramond fontaxes gregoriotex \
      kvoptions luacolor luamplib luaotfload luatexbase memoir mweights xkeyval xstring

COPY install-fonts.sh /tmp/install-fonts.sh
RUN sh /tmp/install-fonts.sh && rm /tmp/install-fonts.sh

RUN id -u 1000 >/dev/null 2>&1 || useradd --create-home --uid 1000 --shell /bin/bash dev

# The justfile runs the tools directly when this is set, instead of using Nix.
ENV UTQUEANT_SHELL=devcontainer
