# Dashboard Kaptain UI Standalone

The Kaptain dashboard as a standalone static site for users without backstage.


## Single Page App 

One page consisting of the contents of 
[dashboard-kaptain-ui-components](https://github.com/kube-kaptain/dashboard-kaptain-ui-components)
filling the entire window, and served by
[image-static-web-server](https://github.com/kube-kaptain/image-static-web-server).

The `HTTPRoute` in this project works in conjunction with two other `HTTPRoute`
manifests stored in the api project. This one claims / and the others being
more specific carve out `/api` and `/api/v1/ingest` of the same host name.


## Paths and Query Params

What is shown is kept in the address, so a view can be linked to:

```
/pipelines/<id>
/environments/<name>
?at=<time>&strategy=<id>&view=<mode>&sort=<key>&filter=<text>
```

There are no files/folders at /pipelines/ or /environments/ etc - the page is served and the javascript reads the path and uses it to display the correct view.


## Served Content

| Path          | Kept by a browser         | Why                                 |
|---------------|---------------------------|-------------------------------------|
| `/assets/...` | For good                  | Each file is named for its contents |
| Anything else | Asked for again each time | So a new release is seen at once    |

Every answer carries a content security policy: the page loads its own files
and nothing else. The fonts are served from here too.

The page, script and stylesheet are compressed when the site is built.

`/liveness`, `/readiness` and `/startup` are files, for the pod's probes.

The container runs as user 4242 on port 8080, with a read-only root.


## Configuration

| Token                                                                | Default                  | Description                               |
|----------------------------------------------------------------------|--------------------------|-------------------------------------------|
| `DashboardKaptainCommon/Hostname`                                    | No default, **required** | The host name the dashboard is at         |
| `DashboardKaptainCommon/GatewayNamespace`                            | No default, **required** | The namespace of the Gateway to attach to |
| `DashboardKaptainCommon/GatewayName`                                 | No default, **required** | That Gateway's name                       |
| `DashboardKaptainUiStandalone/TitlePrefix`                           | `Your`                   | What goes in front of "Kaptain Dashboard" |
| `DashboardKaptainUiStandalone/CpuRequest`                            | `5m`                     | CPU requested                             |
| `DashboardKaptainUiStandalone/Memory`                                | `20Mi`                   | Memory requested, and the limit           |
| `DashboardKaptainUiStandalone/EphemeralStorage`                      | `60Mi`                   | Scratch disk requested, and the limit     |
| `DashboardKaptainUiStandalone/EnvironmentDockerRegistryAndNamespace` | `ghcr.io/kube-kaptain`   | Where the image is pulled from            |

The three `DashboardKaptainCommon` tokens are shared with the api, whose
routes are on the same host name and Gateway.

`TitlePrefix` is in the page's title and the browser tab's: "Acme's"
gives "Acme's Kaptain Dashboard". Set it to nothing for the plain
title. It is served as a file, `/config/title-prefix`, from the ConfigMap.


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
