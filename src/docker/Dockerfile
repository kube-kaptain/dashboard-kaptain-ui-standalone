# SPDX-License-Identifier: MIT
# Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
#
# The site is built before this, by the preDockerPrepare hook, which puts it
# in the build context. Here it is only copied onto the server.
FROM ghcr.io/kube-kaptain/image/image-static-web-server:2.44.3.1@sha256:e1c887be267648a766f5a987ed05cec20ede86e49a2c63a5c3acb16a3776467a

COPY site/ /public/
COPY sws.toml /sws.toml

ENV SERVER_PORT=8080
# A path that is no file is a view inside the page, such as /pipelines/shop,
# so it is answered with the page.
ENV SERVER_FALLBACK_PAGE=/public/index.html
# The page, script and stylesheet are compressed when the site is built, and
# handed out as they are.
ENV SERVER_COMPRESSION_STATIC=true
ENV SERVER_COMPRESSION=false
# How long a browser may keep each file is set in sws.toml, not by the
# server's own rules, which would let it keep the page itself.
ENV SERVER_CACHE_CONTROL_HEADERS=false
ENV SERVER_DISABLE_SYMLINKS=false
ENV SERVER_LOG_LEVEL=warn

# A number, not a name: a pod's runAsNonRoot needs a numeric user that is
# not 0.
USER 4242:4242
EXPOSE 8080
