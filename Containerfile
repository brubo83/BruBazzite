# Immagine base: passata dal workflow (una per variante)
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite:stable

# Contesto con gli script di build (non finisce nell'immagine finale)
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files

FROM ${BASE_IMAGE}

ARG VARIANT=intel
ARG IMAGE_NAME=brubazzite-intel

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    VARIANT="${VARIANT}" IMAGE_NAME="${IMAGE_NAME}" /ctx/build.sh

RUN bootc container lint
