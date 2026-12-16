# Dashboard Kaptain UI Standalone

The Kaptain dashboard as a standalone static site.


## What It Is

One page that shows
[dashboard-kaptain-ui-components](https://github.com/kube-kaptain/dashboard-kaptain-ui-components)
filling the window, served by
[image-static-web-server](https://github.com/kube-kaptain/image-static-web-server).
It comes with a Deployment and a Service.

It expects the api at `/api` on its own origin. Whatever routes requests to
this site routes that path to
[dashboard-kaptain-api](https://github.com/kube-kaptain/dashboard-kaptain-api).
[dashboard-kaptain-product](https://github.com/kube-kaptain/dashboard-kaptain-product)
does that with an HTTPRoute.


## Addresses

What is shown is kept in the address, so a view can be linked to:

```
/pipelines/<id>
/environments/<name>
?at=<time>&strategy=<id>&view=<mode>&sort=<key>&filter=<text>
```

A path that is no file is answered with the page, which then reads it.


## What the Server Sends

| Path          | Kept by a browser                | Why                                           |
|---------------|----------------------------------|-----------------------------------------------|
| `/assets/...` | For good                         | Each file is named for its contents           |
| Anything else | Asked for again each time        | So a new release is seen at once              |

Every answer carries a content security policy: the page loads its own files
and nothing else. The fonts are served from here too.

The page, script and stylesheet are compressed when the site is built.

`/liveness`, `/readiness` and `/startup` are files, for the pod's probes.

The container runs as user 4242 on port 8080, with a read-only root.


## Dependencies and Their Age

The build is done by
[layerset-node-pnpm-build](https://github.com/kube-kaptain/layerset-node-pnpm-build):
pnpm, in a pinned image, natively, before the image build.

- **Nothing younger than two weeks is used.** The builder image sets pnpm's
  minimum release age, and pnpm checks the lockfile against the registry
  before it installs anything from it.
- **No install scripts are run.**
- **`kaptain-out/node-pnpm-update-lock.bash` writes the lockfile.** Run it
  by hand when `package.json` changes. A build puts it there.

The components are not in the lockfile. The build takes them from their
image, named in `KaptainPM.yaml`.


## Layout

```
src/
  package/
    src/                 # The page: main.tsx, address.ts, site.css, index.html
    public/              # Served as they are: favicon and the probes' files
    build.mjs
  docker/
    Dockerfile
    sws.toml             # Response headers
.github/bin/
  test-docker-image.bash # Hook: start the image and ask it for everything above
```
