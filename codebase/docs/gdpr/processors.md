# Processors and sub-processors

> Draft for DPO review. Not legal advice.

P0-9: "**Hosting**: EU region only. No US-region processors for personal data.
This includes analytics, email delivery, and error tracking — **the boring ones
are where this usually goes wrong**."

That sentence drove several architectural decisions, listed at the bottom.

## Processors that will touch personal data

| Processor | Purpose | Location | AVV signed? |
|---|---|---|---|
| `[HOSTING PROVIDER]` — Hetzner, Scaleway or OVH | Application and database hosting | Germany or France | ☐ **Required before launch** |
| Scaleway Transactional Email | Sign-in links, introduction relay, digest, privacy notifications | France | ☐ **Required before launch** |
| Google Ireland Ltd (Workspace OIDC) | Authenticating `@code.berlin` sign-ins | EU (existing university relationship) | ☐ Confirm the university's existing agreement covers this use |

**Nothing is configured yet.** The mailer refuses to send until
`SCALEWAY_TEM_USERNAME` and `SCALEWAY_TEM_PASSWORD` are set, and raises an
error naming them rather than silently discarding mail.

## Deliberate non-processors

Each of these is a service the application would normally use, and each was
designed out rather than procured. This is the "boring ones" list.

| Not used | What it would have been for | What we do instead |
|---|---|---|
| Google Analytics, Plausible, Amplitude, or any analytics product | §7's success metrics | First-party `events` table in the same Postgres database |
| Any error-tracking SaaS | Exception reporting | Rails logs on our own host. If this changes, an EU-hosted option and an AVV are needed first |
| Google Fonts or any font CDN | Typography | System font stack; any licensed face is vendored into the repository |
| A CDN | Asset delivery | Assets served by the application, compressed by Thruster |
| MapLibre, Mapbox or any tile server | The alumni map (P1-4) | A bundled TopoJSON basemap rendered locally with `d3-geo`. A tile server would send every viewer's IP address to a third party on every pan and zoom |
| Google Maps Geocoding, Nominatim, or similar | Turning a typed city into coordinates | A curated 266-row CSV committed to the repository. A geocoder would put a member's stated location through an external processor on every profile save |
| Algolia, Elasticsearch, Meilisearch | Search | Postgres full-text search and `pg_trgm` in the same database |
| Redis, Sidekiq Pro, or a hosted queue | Background jobs | Solid Queue, in Postgres |
| Cloudflare Turnstile / reCAPTCHA | Abuse prevention | Rate limits counted in our own database |

## Verification before launch

- [ ] AVV (Auftragsverarbeitungsvertrag) signed with the hosting provider
- [ ] AVV signed with Scaleway for transactional email
- [ ] Confirm the university's Google Workspace agreement covers OIDC sign-in
- [ ] Confirm the database, object storage and backups are all in an EU region
- [ ] Confirm no sub-processor of the hosting provider sits outside the EU/EEA
- [ ] Re-run `bin/rails assets:precompile` and confirm no external host appears
      in the built output
- [ ] Load the application with devtools open and confirm zero requests to a
      third-party origin
