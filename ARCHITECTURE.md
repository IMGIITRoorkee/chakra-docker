# Chakra Architecture

A design overview of Chakra, the component content management system behind iitr.ac.in.
The illustrated version is published at https://imgiitroorkee.github.io/chakra-docker/ (sources in [`architecture/`](architecture/)).
To run the stack locally, see the [README](README.md).

## Components

| Component | Repo | Role |
|---|---|---|
| Editor | `chakra-frontend` (Next.js) | Folder tree, visual component composer, preview, page management |
| Backend | `chakra-backend` (Django) | REST API, auth and permissions, files, save, preview and publish. Gunicorn (HTTP), Daphne (WebSocket) and a Celery worker under supervisord |
| Transpiler | `chakra-core` (Scala behind Flask) | Turns XML component trees into static HTML using `components.json` |
| Component library | `chakra-library` | CSS, JS and shared header and footer HTML loaded by published pages |
| PostgreSQL | - | Folders, pages, draft and published file records, users, permissions |
| RabbitMQ + Celery | - | Background jobs: short-URL config, e-mail, search index updates, Hindi conversion |
| memcached | - | Django cache |
| LibreTranslate | - | English to Hindi machine translation for "Convert to Hindi" (`translate` service) |
| Elasticsearch | - | Search index of published pages (not in the local Compose stack) |

## From editor to published HTML

1. **Compose** - an editor arranges UI-kit components in the Next.js editor.
2. **Save** - the backend converts the component tree to XML and writes `<page>.xml.draft` beside the published `<page>.xml` under `XML/`.
3. **Preview** - the transpiler renders the draft in memory. Image links are rewritten to absolute preview URLs on the editor host, and the backend copies the page's images to a short-lived preview area.
4. **Publish** - the draft becomes the published XML. The transpiler writes the HTML into the matching folder under `HTML/` with relative `./assets/...` image paths, the page's images are copied next to it, and the search index is updated. Menus and headers come from the nearest folder that defines one.
5. **Deliver** - only the published trees and the generated web-server configuration are copied to a separate static web server, which serves iitr.ac.in and its subdomains. Drafts, XML sources and the database stay inside the CMS.

When an admin approves a subdomain or short URL, the backend's ConfMan app renders the web-server configuration for it, and it is delivered the same way.

## Preview vs publish

| | Preview | Publish |
|---|---|---|
| Transpiler output | HTML string returned to the backend | HTML file written under `HTML/` |
| Image links | Absolute preview URLs | Relative `./assets/...` |
| Source | Draft XML | Published XML |
