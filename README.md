# **SportsDataverse Data API**

The public contract of the SportsDataverse Data API: its OpenAPI spec, and one tagged release for every API version.

<!-- badges: start -->
[![API release](https://img.shields.io/github/v/release/sportsdataverse/sdv-data-api?label=API&style=for-the-badge)](https://github.com/sportsdataverse/sdv-data-api/releases)
[![ci](https://img.shields.io/github/actions/workflow/status/sportsdataverse/sdv-data-api/ci.yml?branch=main&label=ci&style=for-the-badge)](https://github.com/sportsdataverse/sdv-data-api/actions/workflows/ci.yml)
<!-- badges: end -->

## **What is here**

| | |
| --- | --- |
| `openapi/sdv-data-api.openapi.json` | The spec of the newest released API version ([OpenAPI 3.1](https://spec.openapis.org/oas/v3.1.0)). The file arrives with the first release. |
| [Releases](https://github.com/sportsdataverse/sdv-data-api/releases) | One per API version, tagged `api-vX.Y.Z`, with that version's spec and a summary of what changed since the one before. |

The API is served at `https://data.sportsdataverse.org`. Every endpoint except `GET /health` needs an API key, sent as `Authorization: Bearer <key>`. The spec's own description covers filtering, paging, tiers and rate-limit headers.

## **Versions**

API versions follow [semantic versioning](https://semver.org/), read strictly:

- **Major** (`2.0.0`): a path, parameter or response field was removed or changed, an operation id or tag was renamed, or a parameter or request body field became required.
- **Minor or patch**: additions, deprecation marks and description changes only.

Each release's notes summarize what changed since the release before.

## **Using the spec**

Any OpenAPI 3.1 tool can read it. To fetch the spec of one version, or of the newest release:

```sh
gh release download api-vX.Y.Z --repo sportsdataverse/sdv-data-api --pattern sdv-data-api.openapi.json
curl -LO https://github.com/sportsdataverse/sdv-data-api/releases/latest/download/sdv-data-api.openapi.json
```

## **How this repo is updated**

The spec is generated from the API's code, so it is not edited here. When an API version is released, its spec is pushed to a branch named `spec-sync/api-vX.Y.Z`, and the [release workflow](.github/workflows/release.yml) merges it to `main`, tags it and publishes the release. `main` holds the spec of the newest release.

## **The SportsDataverse**

The Data API serves the SportsDataverse datasets that these packages load.

| Package | Sport / Scope |
| --- | --- |
| [**sportsdataverse-py**](https://py.sportsdataverse.org/) | Python |
| [**sportsdataverse-R**](https://r.sportsdataverse.org/) | The R packages: hoopR, wehoop, cfbfastR, baseballr, fastRhockey and more |
| [**sportsdataverse.js**](https://js.sportsdataverse.org/) | Node.js |

See the full ecosystem at [sportsdataverse.org](https://sportsdataverse.org/).

## **Follow the SportsDataverse on X and star this repo**

[![X Follow](https://img.shields.io/badge/%40SportsDataverse-000000?logo=x&style=for-the-badge)](https://x.com/SportsDataverse)

[![GitHub stars](https://img.shields.io/github/stars/sportsdataverse/sdv-data-api.svg?color=eee&logo=github&style=for-the-badge&label=Star%20sdv-data-api&maxAge=2592000)](https://github.com/sportsdataverse/sdv-data-api)

## **Our Authors**

-   [Saiem Gilani](https://x.com/saiemgilani)
<a href="https://x.com/saiemgilani" target="blank"><img src="https://img.shields.io/badge/%40saiemgilani-000000?logo=x&style=for-the-badge" alt="@saiemgilani" /></a>
<a href="https://github.com/saiemgilani" target="blank"><img src="https://img.shields.io/github/followers/saiemgilani?color=eee&logo=Github&style=for-the-badge" alt="@saiemgilani" /></a>
