# Image sources

Logos are extracted from the internal brand packs in `../../branding/`
(not in Git). Variants are "Reverse" (for dark backgrounds), SVG.

| File | Source pack | Original file |
|---|---|---|
| `redhat-logo.svg` | red-hat.zip | `Red Hat/Logo-Red_Hat-A-Reverse-RGB.svg` |
| `redhat-hat.svg` | red-hat.zip | `Red Hat/Logo-Red_Hat-Hat_icon-Red-RGB.svg` |
| `openshift-logo.svg` | product-logos.zip | `Product logos/Red Hat OpenShift/Logo-Red_Hat-OpenShift-A-Reverse-RGB.svg` |
| `faa-seal.svg` | supplied by Peter | FAA seal, as in demo 1 (see `demo1-fundamentals/images/SOURCES.md`). **Used on the title slide.** |

Not yet added: a HashiCorp Vault logo. Vault isn't in the Red Hat packs;
if a slide needs it, take the official one from HashiCorp's brand page and
record its URL here. For now the diagrams use the generic safe icon
(`#i-vault` in `common/deck/icons.svg`).

The diagrams are inline SVG in the deck, drawn with the shared icons in
`common/deck/icons.svg` - no image files.

Console and Vault UI screenshots for backup slides also go in this
directory, as lossless WebP (`demo5-<part>-<what>.webp`, converted from the
original PNG - see the "Demo scripts" section of the root CLAUDE.md). The
deck shows a placeholder until each file exists:

| File | Part | What |
|---|---|---|
| `demo5-old-guestbook-db.webp` | 1 | Secret guestbook-db, Reveal values |
| `demo5-old-page.webp` | 1 | dev's guestbook, logged in as guestbook_dev |
| `demo5-vault-engines.webp` | 2 | Vault UI, Secrets engines |
| `demo5-vault-kv-prod.webp` | 2 | Vault UI, prod/guestbook/config with versions |
| `demo5-connect-policies.webp` | 3 | Vault UI, Policies guestbook-* |
| `demo5-connect-secretstores.webp` | 3 | Console, SecretStores Valid |
| `demo5-env-externalsecret.webp` | 4 | Console, ExternalSecret guestbook-api synced |
| `demo5-env-denied.webp` | 4 | ExternalSecret peek-prod, 403 |
| `demo5-rotate-vault.webp` | 5 | Vault UI as user3, new version |
| `demo5-rotate-page.webp` | 5 | dev's page, file vs env var |
| `demo5-dynamic-page.webp` | 6 | prod's page, v-kubernetes-... user |
| `demo5-dynamic-leases.webp` | 6 | Vault UI, leases |
| `demo5-tls-certificate.webp` | 7 | Console, Certificate guestbook-tls |
| `demo5-tls-browser.webp` | 7 | Browser certificate viewer, Demo Vault CA |
