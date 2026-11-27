# Spirit OS: an atomic Fedora KDE gaming desktop with Windows app support.
# Two editions, same files:
#   AMD / Intel   BASE_IMAGE=ghcr.io/ublue-os/bazzite               (default)
#   NVIDIA        BASE_IMAGE=ghcr.io/ublue-os/bazzite-nvidia-open   (GTX 16, RTX)
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite
ARG BASE_TAG=stable

# Build context stage: these files are mounted during the build, not copied
# into the final image as-is.
FROM scratch AS ctx
COPY build_files /build_files
COPY system_files /system_files
COPY setup /setup
COPY Containerfile .containerignore /

# Changed KDE pieces, compiled against exactly the versions in the base.
FROM ${BASE_IMAGE}:${BASE_TAG} AS compiled
RUN --mount=type=bind,from=ctx,source=/,target=/ctx bash /ctx/build_files/compile.sh

FROM ${BASE_IMAGE}:${BASE_TAG}
# Where installed systems get updates, and the project's web page.
ARG IMAGE_REF=localhost/spirit-os
ARG PROJECT_URL=
# When the base was made: installed systems build again when Bazzite has a newer one.
ARG BASE_CREATED=
ARG BASE_IMAGE
ARG BASE_TAG

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=bind,from=compiled,source=/out,target=/compiled \
    --mount=type=cache,dst=/var/cache \
    --mount=type=tmpfs,dst=/tmp \
    IMAGE_REF="$IMAGE_REF" PROJECT_URL="$PROJECT_URL" BASE_IMAGE="$BASE_IMAGE" BASE_TAG="$BASE_TAG" \
    BASE_CREATED="$BASE_CREATED" bash /ctx/build_files/build.sh

RUN bootc container lint --fatal-warnings
